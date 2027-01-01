#!/usr/bin/env python3
"""Read-only Ribbon 1.0 audit. Supply the original upload and Whisper directories for full coverage."""
import argparse
import base64
import csv
import hashlib
import html
import json
import math
import subprocess
import sys
import tempfile
from datetime import date, timedelta
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import bible_source
import validate_feed

ROOT = Path(__file__).resolve().parents[1]
DATA = bible_source.BOOKS.parent
AUDIO = DATA.parent / "audio"
WORKER = ROOT / "workers/kjv-audio"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def recording_paths(upload, books):
    paths = {p.name: p for p in AUDIO.iterdir() if p.suffix in (".m4a", ".caf")}
    if upload:
        for b in books:
            if b["canon"] != "protestant":
                continue
            name = b["name"].replace(" ", "")
            folder = upload / "kjv" / f"{b['order']:02}-{name}"
            for c in range(1, b["chapters"] + 1):
                paths[f"{b['id']}.{c}"] = folder / f"{name}-{c:03}.mp3"
    return paths


def decode(item):
    key, path = item
    if not path.is_file():
        return key, "missing file"
    # Count decoded samples. Container metadata alone misses truncated recordings.
    result = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-xerror", "-i", str(path),
                             "-map", "0:a:0", "-ac", "1", "-ar", "8000", "-f", "s16le", "-"],
                            capture_output=True)
    if result.returncode or not result.stdout or result.stderr:
        return key, result.stderr.decode(errors="replace")[:240] or "decode failed"
    if result.stdout.count(0) == len(result.stdout):
        return key, "silent file"
    return key, len(result.stdout) / 16000


def measure(paths):
    durations = {}
    with ThreadPoolExecutor(max_workers=4) as pool:
        for i, (key, value) in enumerate(pool.map(decode, paths.items()), 1):
            durations[key] = value
            if i % 200 == 0 or i == len(paths):
                print(f"Decoded {i}/{len(paths)} files", flush=True)
    return durations


def check_keys(label, expected, actual, errors):
    for description, keys in (("missing", set(expected) - set(actual)), ("extra", set(actual) - set(expected))):
        if keys:
            errors.append(f"{label}: {len(keys)} {description} · {', '.join(sorted(keys)[:8])}")


def check_sequence(label, numbers, errors):
    if not numbers or numbers != list(range(1, len(numbers) + 1)):
        duplicates = [str(n) for n, count in Counter(numbers).items() if count > 1]
        errors.append(f"{label}: empty, missing or unordered numbers" +
                      (" · duplicates " + ", ".join(duplicates) if duplicates else ""))


def editions(books, errors):
    result, indexes = {}, {}
    for edition, expected in (("KJV", (66, 1189, 31102)), ("BSB", (66, 1189, 31102)),
                              ("CPDV", (73, 1334, 35817))):
        source = read(ROOT / f"data/source/{edition}.json")["books"]
        by_name = {bible_source.normalize_book_name(b["name"]): b for b in source}
        if len(by_name) != len(source):
            errors.append(f"{edition}: duplicate book")
        selected = [b for b in books if edition == "CPDV" or b["canon"] == "protestant"]
        counts, blanks = {}, []
        for book in selected:
            code = book["id"]
            raw = by_name.get(book["name"])
            if not raw:
                errors.append(f"{edition}: missing {code}")
                continue
            chapters = raw["chapters"]
            check_sequence(f"{edition} {code}", [c["chapter"] for c in chapters], errors)
            if edition != "CPDV" and len(chapters) != book["chapters"]:
                errors.append(f"{edition} {code}: chapter count")
            for c in chapters:
                key = f"{code}.{c['chapter']}"
                verses = c["verses"]
                check_sequence(f"{edition} {key}", [v["verse"] for v in verses], errors)
                counts[key] = len(verses)
                blanks.extend(f"{key}.{v['verse']}" for v in verses if not v["text"].strip())
        stats = (len({k.split(".")[0] for k in counts}), len(counts), sum(counts.values()))
        if stats != expected or (edition == "KJV" and blanks):
            errors.append(f"{edition}: {stats}, {len(blanks)} empty")
        indexes[edition] = counts
        result[edition] = dict(books=stats[0], chapters=stats[1], positions=stats[2], empty=blanks,
                               excluded=sorted(set(by_name) - {b["name"] for b in selected}))
    if indexes["BSB"] != indexes["KJV"]:
        errors.append("BSB chapter sizes differ from KJV. Review numbering.")
    return result, indexes["KJV"]


def feed(errors):
    index_path = DATA / "feed_index.json"
    errors.extend(validate_feed.validate_split_feed(index_path, DATA))
    entries = read(index_path)["verses"]
    ids = {item["id"] for item in entries}
    mapping = read(ROOT / "data/curation/cpdv_verse_map.json")
    check_keys("CPDV map", ids, mapping, errors)
    candidates = read(DATA / "daily_candidates.json")
    if len(set(candidates)) != len(candidates) or set(candidates) - ids:
        errors.append("Today: invalid or duplicate candidates")
    prayers = read(DATA / "daily_prayers.json")["prayers"]
    check_keys("Prayers", validate_feed.TOPICS | {"general"}, prayers, errors)
    texts = []
    for topic, group in prayers.items():
        for period in ("morning", "evening"):
            lines = group.get(period, [])
            if not lines or any(not t.strip() for t in lines):
                errors.append(f"Empty prayer: {topic} {period}")
            texts.extend(t.strip() for t in lines)
    if len(texts) != len(set(texts)):
        errors.append("Duplicate daily prayer")
    return dict(verses=len(ids), candidates=len(candidates), prayers=len(texts), moods=len(prayers)-1,
                mapped=len(mapping), renumbered=sum(
                    k != f"{k.split('.')[0]}.{v['chapter']}.{v['verse']}" for k, v in mapping.items()))


def waveform(value, length):
    try:
        decoded = base64.b64decode(value, validate=True)
    except (ValueError, TypeError):
        return False
    return any(decoded[:80]) and (len(decoded) > 80 if length is None else len(decoded) == length)


def check_lines(key, lines, duration, errors, findings):
    previous = 0
    if not lines:
        errors.append(f"{key}: no captions")
    for i, line in enumerate(lines, 1):
        start, end = line["start"], line["end"]
        issue = None
        if not (previous <= start <= end and start < duration and line["text"].strip()):
            issue = "invalid"
        elif start == end:
            issue = "zero"
        elif end > duration:
            issue = "tail" if i == len(lines) and end - duration <= .1 else "overrun"
        if issue:
            if issue != "tail":
                errors.append(f"{key}#{i}: {issue}")
            findings.append(dict(id=f"{key}#{i}", kind=issue, start=start, end=end,
                                 duration=duration, text=line["text"]))
        previous = end


def bundled(seconds, errors):
    episodes = read(AUDIO / "episodes.json")["episodes"]
    psalms = read(AUDIO / "prayer-psalms.json")
    check_keys("Episodes", {t + "-en" for t in validate_feed.TOPICS}, [e["id"] for e in episodes], errors)
    check_keys("Ambience", {f"ambience-{t}.caf" for t in ("rain", "fire", "ocean", "forest")},
               [k for k in seconds if k.endswith(".caf")], errors)
    check_keys("Transcript", [e["transcript"] for e in episodes],
               [p.name for p in AUDIO.glob("*.transcript.json")], errors)
    all_episodes = episodes + [p["episode"] for p in psalms]
    ids = [e["id"] for e in all_episodes]
    if len(set(ids)) != len(ids) or len(psalms) != 8:
        errors.append("Prayer catalog: duplicate ID or missing psalm")
    check_keys("M4A", [e["file"] for e in all_episodes], [k for k in seconds if k.endswith(".m4a")], errors)
    shapes = read(DATA / "listening_waveforms.json")
    check_keys("Prayer waveform", ids + ["short." + e["id"] for e in episodes], shapes, errors)
    for key, value in shapes.items():
        if not waveform(value, 80):
            errors.append(f"{key}: invalid waveform")
    lines = 0
    findings = []
    for e in all_episodes:
        duration = e["durationSeconds"]
        if e["file"] != e["id"] + ".m4a" or abs(duration - seconds.get(e["file"], 0)) > .1:
            errors.append(f"{e['id']}: file or duration mismatch")
        if e.get("transcript"):
            if e["transcript"] != e["id"] + ".transcript.json":
                errors.append(f"{e['id']}: wrong transcript")
                continue
            captions = read(AUDIO / e["transcript"])["lines"]
        else:
            captions = next(p["lines"] for p in psalms if p["episode"] == e)
        check_lines(e["id"], captions, duration, errors, findings)
        lines += len(captions)
    return dict(episodes=len(episodes), psalms=len(psalms), captions=lines, waveforms=len(shapes),
                ambience=sum(k.endswith(".caf") for k in seconds), findings=findings)


def valid_starts(values, count, duration):
    return (len(values) == count and count > 0 and all(type(n) is int for n in values)
            and values[0] >= 0 and all(a < b for a, b in zip(values, values[1:]))
            and (duration is None or values[-1] < duration * 1000))


def reviewed_onset(entry, review, recording):
    """A review is valid only for the same verse, both timings and the same audio."""
    if (not review or not recording or not recording.is_file()
            or entry["id"] != review["verse"]
            or entry["deployed"] != int(review["deployedMs"])
            or entry["whisper"] != int(review["whisperMs"])):
        return None
    if hashlib.sha256(recording.read_bytes()).hexdigest() != review["recordingSHA256"]:
        return None
    return int(review["speechOnsetMs"])


def timings(counts, seconds, whisper, errors, recordings=None):
    starts = read(WORKER / "verse-starts.json")
    shapes = read(DATA / "kjv_waveforms.json")
    check_keys("Timelines", counts, starts, errors)
    check_keys("KJV waveform", ["kjv." + k for k in counts], shapes, errors)
    if whisper:
        check_keys("Whisper", counts, [p.stem for p in whisper.glob("*.json")], errors)
    with (ROOT / "data/curation/kjv_timing_review.csv").open(newline="") as f:
        reviewed = {row["verse"]: row for row in csv.DictReader(f)}
    review, deltas, rows = [], [], []
    for key, count in counts.items():
        duration = seconds.get(key)
        values = starts.get(key, [])
        if not valid_starts(values, count, duration):
            errors.append(f"{key}: invalid deployed timestamps")
            continue
        if not waveform(shapes.get("kjv." + key), 80 + math.ceil(duration * 5) if duration else None):
            errors.append(f"{key}: waveform length")
        rows.append([key, count, duration, values[0], values[-1]])
        if whisper and (whisper / (key + ".json")).exists():
            raw = read(whisper / (key + ".json"))
            if not valid_starts(raw, count, duration):
                errors.append(f"{key}: invalid Whisper timestamps")
                continue
            for i, (a, b) in enumerate(zip(raw, values), 1):
                deltas.append(abs(b-a))
                if abs(b-a) > 500:
                    entry = dict(id=f"{key}.{i}", whisper=a, deployed=b, delta=b-a)
                    entry["reviewedOnsetMs"] = reviewed_onset(
                        entry, reviewed.get(entry["id"]), (recordings or {}).get(key))
                    review.append(entry)
    review.sort(key=lambda r: -abs(r["delta"]))
    return dict(chapters=len(rows), starts=sum(r[1] for r in rows), decoded=sum(r[2] is not None for r in rows),
                seconds=sum(r[2] or 0 for r in rows), compared=len(deltas), review=review,
                pending=sum(r["reviewedOnsetMs"] is None for r in review),
                medianMs=sorted(deltas)[len(deltas)//2] if deltas else None), rows


def runtime(seconds):
    sources = ROOT / "packages/BibleFeedKit/Sources/BibleFeedKit"
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        swift = ["swiftc", "-swift-version", "6", "-module-cache-path", work / "cache"]
        subprocess.run(swift + ["-module-name", "BibleFeedKit", "-whole-module-optimization",
                       "-emit-library", "-static", "-emit-module", "-emit-module-path",
                       work / "BibleFeedKit.swiftmodule", *sorted(sources.glob("*.swift")),
                       "-o", work / "libBibleFeedKit.a"], check=True)
        subprocess.run(swift + ["-I", work, "-L", work, "-lBibleFeedKit",
                       ROOT / "tools/audit_ribbon_runtime.swift", ROOT / "BibleApp/BibleApp/State/RibbonMood.swift",
                       "-o", work / "runtime"], check=True)
        (work / "seconds.json").write_text(json.dumps(seconds))
        return json.loads(subprocess.check_output([work / "runtime", work / "seconds"], cwd=ROOT))


def verify_origin(origin, upload):
    cmd = [sys.executable, WORKER / "verify.py", origin, "--all-head", "--all-timings", "--audio"]
    if upload:
        cmd += ["--compare", upload]
    return subprocess.check_output(cmd, text=True)


def audit(durations, books, whisper, live=None, recordings=None):
    errors = [f"{k}: {v}" for k, v in durations.items() if isinstance(v, str)]
    seconds = {k: v for k, v in durations.items() if not isinstance(v, str)}
    translations, counts = editions(books, errors)
    daily = feed(errors)
    prayers = bundled(seconds, errors)
    chapter_audio, chapters = timings(counts, seconds, whisper, errors, recordings)
    swift = runtime(seconds)
    errors.extend(swift.pop("errors"))
    schedules = swift.pop("schedules")
    daily["profiles"] = {k: len(set(v)) for k, v in sorted(schedules.items())}
    report = dict(date=date.today().isoformat(), editions=translations, today=daily, prayers=prayers,
                  audio=chapter_audio, runtime=swift, cloudflare=live, errors=errors)
    return report, chapters, schedules


def write_csv(path, header, rows):
    with path.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(header)
        writer.writerows(rows)


def save(output, report, chapters, schedules):
    output.mkdir(exist_ok=True, parents=True)
    (output / "audit.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    write_csv(output / "chapters.csv", ["chapter", "verses", "decodedSeconds", "firstMs", "lastMs"], chapters)
    profiles = sorted(schedules)
    write_csv(output / "today.csv", ["date", *profiles],
              [[date(2027, 1, 1) + timedelta(days=i), *(schedules[p][i] if i < len(schedules[p]) else ""
                                                      for p in profiles)] for i in range(365)])
    write_csv(output / "review.csv", ["verse", "whisperMs", "deployedMs", "deltaMs", "reviewedOnsetMs"],
              [[r["id"], r["whisper"], r["deployed"], r["delta"], r["reviewedOnsetMs"]]
               for r in report["audio"]["review"]])
    write_csv(output / "captions.csv", ["caption", "kind", "start", "end", "duration", "skipped", "text"],
              [[r["id"], r["kind"], r["start"], r["end"], r["duration"],
                r["id"] in report["runtime"]["skippedCaptions"], r["text"]] for r in report["prayers"]["findings"]])
    (output / "index.html").write_text(render(report), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--recordings", type=Path, help="Upload directory containing kjv/")
    parser.add_argument("--whisper", type=Path, help="Directory containing GEN.1.json etc. (milliseconds)")
    parser.add_argument("--origin", help="Optional HTTPS origin for read-only Worker validation")
    args = parser.parse_args()
    if args.recordings and not (args.recordings / "kjv").is_dir():
        parser.error("--recordings must contain kjv/")
    if args.whisper and not args.whisper.is_dir():
        parser.error("--whisper must be a directory")
    books = read(bible_source.BOOKS)["books"]
    paths = recording_paths(args.recordings, books)
    durations = measure(paths)
    live = None
    if args.origin:
        live = dict(origin=args.origin.rstrip("/"), compared=bool(args.recordings),
                    log=verify_origin(args.origin, args.recordings))
    report, chapters, schedules = audit(durations, books, args.whisper, live, paths)
    save(args.output, report, chapters, schedules)
    print(f"{args.output / 'index.html'} · {len(report['errors'])} error(s)")
    return int(bool(report["errors"]))


def render(report):
    esc = html.escape
    audio, prayer, today = (report[k] for k in ("audio", "prayers", "today"))
    swift = report["runtime"]
    cloud = report["cloudflare"]
    skipped = set(swift["skippedCaptions"])
    items = prayer["findings"]
    tail = [i for i in items if i["kind"] == "tail"]
    evidence = "Chưa chạy kiểm tra Cloudflare"
    if cloud:
        evidence = "Đã đối chiếu API Cloudflare" + (" và ETag MP3 gốc" if cloud["compared"] else "")
    errors = "".join(f"<li>{esc(e)}</li>" for e in report["errors"])
    editions = ""
    for name, entry in report["editions"].items():
        editions += f"""<tr><th>{esc(name)}</th><td>{entry['books']}</td><td>{entry['chapters']}</td>
        <td>{entry['positions']}</td><td>{len(entry['empty'])}</td></tr>"""
    blanks = "".join(f"<p>{name} · {esc(', '.join(v['empty']))}</p>"
                     for name, v in report["editions"].items() if v["empty"])

    def listen(url, start):
        # The document has no external dependencies. Only a user click loads audio.
        return f'<button data-src="{esc(url)}" data-start="{max(start, 0):.3f}">Nghe</button>'

    captions = ""
    for item in items:
        if item["kind"] == "tail":
            continue
        name = item["id"].split("#")[0]
        path = AUDIO / (name + ".m4a")
        button = listen(path.as_uri(), item["start"] - 8)
        status = "Bị bỏ qua" if item["id"] in skipped else item["kind"]
        captions += f"""<tr><th>{esc(item['id'])}</th><td>{esc(item['text'])}</td>
        <td>{item['start']:.2f} s<br>{esc(status)}</td><td>{button}</td></tr>"""
    endings = "".join(f"<li>{esc(t['id'])} · +{round(1000 * (t['end'] - t['duration']))} ms</li>" for t in tail)
    review = ""
    text = bible_source.load_source_by_index(ROOT / "data/source/KJV.json") if audio["review"] else {}
    for r in audio["review"]:
        book, chapter, verse = r["id"].split(".")
        url = f"/v1/kjv/{book}/{chapter}.mp3"
        button = listen(cloud["origin"] + url, r["deployed"]/1000 - 3) if cloud else ""
        quote = text.get((book, int(chapter), int(verse)), "")
        status = "Cần nghe" if r["reviewedOnsetMs"] is None else "Đã đối chiếu"
        review += f"""<tr><th>{esc(r['id'])}</th><td>{esc(quote)}</td>
        <td>{r['whisper']/1000:.3f} → {r['deployed']/1000:.3f} s<br><b>{r['delta']:+} ms</b> · {status}</td>
        <td>{button}</td></tr>"""
    profiles = today["profiles"]
    return f"""<!doctype html><html lang="vi"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Ribbon · Kiểm tra dữ liệu</title>
<style>
*{{box-sizing:border-box}}body{{margin:auto;max-width:1020px;padding:36px 5% 125px;background:#faf8f2;color:#20382d;
font:16px/1.55 system-ui;font-variant-numeric:tabular-nums}}h1,h2{{font-family:Georgia,serif;line-height:1.2}}
h1{{font-size:clamp(32px,6vw,54px);margin:10px 0}}h2{{font-size:28px;margin:32px 0 12px}}
header,footer{{background:#194336;color:#fcf6e7;border-radius:20px;padding:24px}}
small{{letter-spacing:.1em}}summary,button{{cursor:pointer}}button{{border:0;border-radius:40px;background:#e3eddf;
color:#184536;padding:10px 14px;font:inherit}}button:hover,button.active{{background:#194336;color:white}}
a{{color:#245c47}}nav{{display:flex;gap:18px;flex-wrap:wrap;margin:16px 0}}section{{overflow:auto}}
table{{border-collapse:collapse;width:100%;font-size:14px}}td,th{{text-align:left;padding:12px 8px;border-bottom:1px solid #dbded4}}
th,td:nth-child(3){{white-space:nowrap}}details{{background:#f0ede3;padding:14px;border-radius:12px;margin:12px 0;overflow-wrap:anywhere}}
footer{{position:fixed;bottom:10px;width:min(90%,918px);display:flex;align-items:center;gap:12px;padding:10px 16px}}
audio{{width:100%;height:42px}}footer span{{font-size:13px}}pre{{white-space:pre-wrap}}[hidden]{{display:none}}
@media(max-width:620px){{td,th{{padding:9px 4px;font-size:12px}}td:nth-child(3){{white-space:normal}}button{{padding:7px}}}}
</style><body>
<header><small>RIBBON 1.0　 /　 P4.2　 /　 {report['date']}</small><h1>Kiểm tra dữ liệu</h1>
{len(report['errors'])} lỗi · {len(skipped)} dòng bị bỏ qua · {audio['pending'] if audio['compared'] else '—'} mốc KJV cần nghe lại</header>
<nav><a href="#prayer">Cầu nguyện</a><a href="#kjv">KJV</a><a href="#today">Today</a>
<a href="#library">Bản dịch</a><a href="audit.json">JSON</a></nav>
<details><summary>Chi tiết lỗi kiểm tra tự động ({len(report['errors'])})</summary><ol>{errors}</ol></details>
<h2 id="prayer">Phụ đề cầu nguyện</h2>
<p>{prayer['episodes']} bài theo tâm trạng · {prayer['psalms']} bài Thánh Vịnh · {prayer['ambience']} âm nền ·
{prayer['captions']} dòng phụ đề. Swift đã mở được {swift['recordings']} bài có lời.</p>
<p>Với hai dòng cùng mốc bắt đầu, bộ phát chọn dòng sau. Nút Nghe mở file trên Mac từ 8 giây trước mốc để rà lại câu.</p>
<section><table><thead><tr><th>Bài và dòng</th><th>Nội dung</th><th>Mốc</th><th></th></tr></thead><tbody>{captions}</tbody></table></section>
<details><summary>{len(tail)} dòng cuối vượt thời lượng khai báo tối đa 100 ms</summary>
<p>Có thể giới hạn điểm kết thúc theo thời lượng trong episodes.json sau khi duyệt.</p><ul>{endings}</ul></details>
<a href="captions.csv">Tải bảng phụ đề cần kiểm tra</a>
<h2 id="kjv">Âm thanh KJV</h2>
<p>{audio['decoded']}/{audio['chapters']} chương được giải mã · {audio['seconds']/3600:.2f} giờ.
Swift kiểm tra {swift['highlights']} mốc tô sáng và {swift['intervals']} khoảng phát theo thời lượng thực.</p>
<details><summary>{esc(evidence)}</summary><pre>{esc(cloud['log']) if cloud else '—'}</pre></details>
<p>Đã so sánh {audio['compared']} mốc với Whisper. Độ lệch tuyệt đối trung vị {audio['medianMs'] if audio['compared'] else '—'} ms.
Bảng xếp theo chênh lệch trên 500 ms. Dấu cộng nghĩa là app tô sáng muộn hơn Whisper.
Đã đối chiếu {len(audio['review']) - audio['pending']} mốc với bản ghi gốc.
Khi có kết quả Cloudflare, nút Nghe phát từ 3 giây trước mốc trên API.</p>
<details><summary>Nghe đối chiếu {len(audio['review'])} mốc</summary><section><table>
<thead><tr><th>Câu</th><th>KJV</th><th>Whisper → API</th><th></th></tr></thead><tbody>{review}</tbody></table></section></details>
<nav><a href="chapters.csv">Toàn bộ chương</a><a href="review.csv">Kết quả đối chiếu</a></nav>
<h2 id="today">Today · 2027</h2>
<p>{today['verses']} câu trong feed · {today['candidates']} ứng viên. {sum(n == 365 for n in profiles.values())}/{len(profiles)}
cấu hình có đủ 365 câu riêng biệt theo giờ Việt Nam. Đã thử mặc định, từng chủ đề riêng và tất cả chủ đề.</p>
<p>{today['prayers']} lời cầu nguyện cho {today['moods']} nhóm tâm trạng và nhóm chung.
Swift kiểm tra {swift['prayerSelections']} lựa chọn sáng và tối khi chưa có lịch sử nghe.</p>
<a href="today.csv">Xem từng ngày theo cấu hình</a>
<h2 id="library">Các bản dịch trong app</h2>
<section><table><tr><th>Bản</th><th>Sách</th><th>Chương</th><th>Vị trí câu</th><th>Trống</th></tr>{editions}</table></section>
<p>Đối chiếu {today['mapped']} địa chỉ CPDV của feed, trong đó {today['renumbered']} địa chỉ có số chương hoặc câu khác KJV.
Chỉ tính các sách trong danh mục của app. Trình đọc bỏ qua vị trí trống. Cần đối chiếu bản dịch trước khi sửa.</p>
<details><summary>Địa chỉ trống theo cách đánh số riêng của từng bản</summary>{blanks}</details>
<footer hidden><span></span><audio controls preload="none"></audio></footer>
<script>
const player=document.querySelector('audio'), bar=document.querySelector('footer'), label=bar.querySelector('span')
document.querySelectorAll('button').forEach(btn=>btn.onclick=()=>{{
  document.querySelectorAll('.active').forEach(b=>b.classList.remove('active'))
  btn.classList.add('active')
  bar.hidden=false
  label.textContent=btn.closest('tr').cells[0].textContent
  player.src=btn.dataset.src+'#t='+btn.dataset.start
  player.play().catch(err=>{{if(err.name!=='AbortError') label.textContent='Hãy kiểm tra đường dẫn hoặc kết nối mạng'}})
}})
</script></body></html>"""


if __name__ == "__main__":
    sys.exit(main())
