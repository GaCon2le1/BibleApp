#!/usr/bin/env python3
"""Make an episode's karaoke transcript from the script it was read from.

Whisper (tools/transcribe_audio.py) mishears words and loops on phrases, and
when a phrase is repeated in the script (a verse read twice and then phrase by
phrase) it can pin a line to the wrong reading. When the episode came from a
script (tools/synthesize_episode.py) there is a better way:

1. The script's paragraphs are separated by the longest silences in the audio
   (the gap after each paragraph, plus any <break> pauses), so the audio's
   speech chunks line up one-to-one with the script's paragraphs. That fixes
   where every paragraph starts and ends.
2. Inside a paragraph, whisper's word times place each sentence.

The text shown is the script's own, never whisper's. If the number of speech
chunks differs from the number of paragraphs, it warns and matches the whole
episode at once instead, which is less exact.

Usage: tools/align_transcript.py BibleApp/docs/audio-scripts/hope-en.txt \\
           BibleApp/docs/audio-scripts/audio/hope-en.m4a
Writes hope-en.transcript.json next to the audio.
"""
import argparse, difflib, json, pathlib, re, shutil, subprocess, sys, tempfile

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from synthesize_episode import parse_script
from transcribe_audio import DEFAULT_MODEL, MAX_CHARS, SENTENCE_END, _wrap
from build_episode_catalog import audio_duration

WORD = re.compile(r"[a-z']+")
# Used to back up from the first matched word to the start of its line.
SECONDS_PER_WORD = 0.38
# Silences shorter than this are never a paragraph boundary.
MIN_SILENCE = 1.0
SILENCE_DB = "-45dB"


def words(text):
    return WORD.findall(text.lower().replace("’", "'").replace("-", " "))


def split_pieces(paragraph, max_chars=MAX_CHARS):
    """A paragraph as display lines: sentences, wrapped to max_chars."""
    return [piece
            for sentence in SENTENCE_END.split(paragraph)
            for piece in _wrap(sentence.strip(), max_chars)]


def script_pieces(text, max_chars=MAX_CHARS):
    """The whole script as display lines."""
    return [piece
            for kind, value in parse_script(text) if kind == "speak"
            for piece in split_pieces(value, max_chars)]


def align_script(script_text, whisper_lines, max_chars=MAX_CHARS, bounds=None):
    """Script lines timed from whisper's lines ({"start", "end", "text"}).
    bounds=(low, high) limits where lines may fall; by default 0 to the end
    of the last whisper line."""
    pieces = script_pieces(script_text, max_chars)
    if not pieces:
        return []
    script_words, first = [], []
    for piece in pieces:
        first.append(len(script_words))
        script_words += words(piece)

    heard, heard_at = [], []
    for line in whisper_lines:
        spoken = words(line["text"])
        span = line["end"] - line["start"]
        for index, word in enumerate(spoken):
            heard.append(word)
            heard_at.append(line["start"] + span * index / len(spoken))

    at = {}  # script word index -> time, for words whisper also heard
    matcher = difflib.SequenceMatcher(None, script_words, heard, autojunk=False)
    for block in matcher.get_matching_blocks():
        for offset in range(block.size):
            at[block.a + offset] = heard_at[block.b + offset]

    starts = []
    for number, begin in enumerate(first):
        stop = first[number + 1] if number + 1 < len(first) else len(script_words)
        found = next((index for index in range(begin, stop) if index in at), None)
        starts.append(None if found is None else at[found] - (found - begin) * SECONDS_PER_WORD)

    low, high = bounds if bounds else (0.0, whisper_lines[-1]["end"] if whisper_lines else 0.0)
    starts = _fill_gaps(starts, low, high)
    previous = low
    for number, start in enumerate(starts):
        starts[number] = previous = min(max(start, previous), max(high, low))
    return [{"start": round(start, 2),
             "end": round(starts[number + 1] if number + 1 < len(starts) else max(high, start), 2),
             "text": piece}
            for number, (start, piece) in enumerate(zip(starts, pieces))]


def _fill_gaps(starts, low, high):
    """Spreads lines whisper never heard evenly between their timed neighbours."""
    starts = list(starts)
    number = 0
    while number < len(starts):
        if starts[number] is not None:
            number += 1
            continue
        end = number
        while end < len(starts) and starts[end] is None:
            end += 1
        before = starts[number - 1] if number > 0 else low
        after = starts[end] if end < len(starts) else high
        # A matched predecessor already occupies the first slot.
        occupied = int(number > 0)
        for step, index in enumerate(range(number, end), start=occupied):
            starts[index] = before + (after - before) * step / (end - number + occupied)
        number = end
    return starts


def chunks_from_silences(silences, duration):
    """Speech chunks (start, end): what lies between the silences."""
    chunks, cursor = [], 0.0
    for begin, end in silences:
        if begin - cursor > 0.2:
            chunks.append((cursor, begin))
        cursor = max(cursor, end)
    if duration - cursor > 0.2:
        chunks.append((cursor, duration))
    return chunks


def paragraph_chunks(silences, duration, count):
    """The `count` speech chunks of an episode with `count` paragraphs: the
    count-1 longest silences inside the audio are the paragraph boundaries
    (the TTS pauses inside a paragraph are always shorter)."""
    inside = [s for s in silences if s[0] > 0.1 and s[1] < duration - 0.1]
    boundaries = sorted(sorted(inside, key=lambda s: s[1] - s[0], reverse=True)[:count - 1])
    return chunks_from_silences(boundaries, duration)


def align_episode(script_text, chunks, heard_words, max_chars=MAX_CHARS):
    """Timed script lines for a whole episode (see the module docstring)."""
    paragraphs = [value for kind, value in parse_script(script_text) if kind == "speak"]
    if len(chunks) != len(paragraphs):
        print(f"warning: {len(chunks)} speech chunks for {len(paragraphs)} paragraphs; "
              "matching the whole episode at once", file=sys.stderr)
        return align_script(script_text, heard_words, max_chars)
    lines = []
    for paragraph, (begin, end) in zip(paragraphs, chunks):
        inside = [w for w in heard_words if begin - 0.3 <= w["start"] < end + 0.3]
        timed = align_script(paragraph, inside, max_chars, bounds=(begin, end))
        if timed:
            timed[0]["start"] = round(begin, 2)  # speech starts where the chunk does
            timed[-1]["end"] = round(end, 2)
        lines += timed
    return lines


def detect_silences(audio):
    """([(start, end)], duration) from ffmpeg's silencedetect."""
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", str(audio), "-af",
                          f"silencedetect=noise={SILENCE_DB}:d={MIN_SILENCE}", "-f", "null", "-"],
                         capture_output=True, text=True, check=True).stderr
    clock = re.search(r"Duration: (\d+):(\d+):([\d.]+)", out)
    duration = int(clock.group(1)) * 3600 + int(clock.group(2)) * 60 + float(clock.group(3))
    silences, begin = [], None
    for line in out.splitlines():
        if "silence_start:" in line:
            begin = float(line.split("silence_start:")[1])
        elif "silence_end:" in line and begin is not None:
            silences.append((begin, float(line.split("silence_end:")[1].split("|")[0])))
            begin = None
    if begin is not None:
        silences.append((begin, duration))
    return silences, duration


def whisper_words(audio, model, language):
    """Every word whisper hears, with its time: [{"start", "end", "text"}]."""
    for tool in ("ffmpeg", "whisper-cli"):
        if shutil.which(tool) is None:
            sys.exit(f"{tool} not found; install it with brew (ffmpeg, whisper-cpp)")
    with tempfile.TemporaryDirectory() as tmp:
        wav = pathlib.Path(tmp) / "audio.wav"
        out = pathlib.Path(tmp) / "whisper"
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", str(audio),
                        "-ar", "16000", "-ac", "1", str(wav)], check=True)
        subprocess.run(["whisper-cli", "-m", str(model), "-f", str(wav), "-l", language,
                        "-oj", "-of", str(out), "-ml", "1", "-sow", "-np"],
                       check=True, capture_output=True)
        data = json.loads(out.with_suffix(".json").read_text(encoding="utf-8"))
    return [{"start": item["offsets"]["from"] / 1000, "end": item["offsets"]["to"] / 1000,
             "text": item["text"].strip()}
            for item in data["transcription"] if item["text"].strip()]


def validate_export(lines, duration):
    """Keep the same end bound as episodes.json and stop on ambiguous cuts."""
    if not lines:
        raise ValueError("No captions to export")
    if 0 < lines[-1]["end"] - duration <= 0.1:
        lines[-1]["end"] = duration
    previous = 0.0
    for i, line in enumerate(lines, 1):
        if not previous <= line["start"] < line["end"] <= duration:
            raise ValueError(f"Check speech alignment for caption {i}: {line['text']}")
        previous = line["end"]


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("script", type=pathlib.Path)
    parser.add_argument("audio", type=pathlib.Path)
    parser.add_argument("--model", type=pathlib.Path, default=DEFAULT_MODEL)
    parser.add_argument("--language", default="en")
    args = parser.parse_args()

    target = args.audio.with_name(args.audio.stem + ".transcript.json")
    if target.exists() and "prayer" in json.loads(target.read_text(encoding="utf-8")):
        # Fresh alignment contains only lines. Keep the reviewed cuts in the live file.
        target = target.with_suffix(".candidate.json")
    script_text = args.script.read_text(encoding="utf-8")
    paragraphs = sum(1 for kind, _ in parse_script(script_text) if kind == "speak")
    silences, duration = detect_silences(args.audio)
    lines = align_episode(script_text, paragraph_chunks(silences, duration, paragraphs),
                          whisper_words(args.audio, args.model, args.language))
    validate_export(lines, round(audio_duration(args.audio), 3))
    target.write_text(json.dumps({"lines": lines}, ensure_ascii=False, indent=2) + "\n",
                      encoding="utf-8")
    print(f"Wrote {len(lines)} lines to {target}")


if __name__ == "__main__":
    main()
