"""Rebuild KJV verse starts on an Apple Silicon Mac, one chapter at a time.

Use the supplied chapter MP3s and KJV text. Coarse CTC anchors split long
chapters into overlapping Whisper windows. Whisper aligns the supplied text
with decoder cross-attention and dynamic time warping (20 ms frames). Snap
to the nearest speech onset and flag disagreements for listening review.

See README.md for model files and usage. No credentials or uploads required.
"""

import argparse
import json
import re
from pathlib import Path

import mlx.core as mx
import numpy as np
import soundfile as sf
import soxr
import torch
import torchaudio
from mlx_whisper.audio import log_mel_spectrogram
from mlx_whisper.load_models import load_model
from mlx_whisper.tokenizer import get_tokenizer
from numba import njit

ROOT = Path(__file__).resolve().parents[2]
bundle = torchaudio.pipelines.WAV2VEC2_ASR_BASE_960H
labels = bundle.get_labels()


@torch.inference_mode()
def recognize(ctc, a):
    """Predict one CTC label per 20 ms, keeping 600 ms context at both ends."""
    n = len(a) // 320
    frames = 720
    padded = np.pad(a, (320 * 30, 320 * (frames + 31)))
    result = []
    for i in range(0, n, frames):
        window = padded[i * 320 : (i + frames + 60) * 320 + 80]
        logits, _ = ctc(torch.from_numpy(window)[None])
        result.append(logits[0].argmax(-1)[30 : 30 + min(n - i, frames)].cpu().numpy())
    return np.concatenate(result)


@njit(cache=False)
def match(a, b, gaps):
    # Global edit alignment. Reward matching a verse break with a word
    # boundary after a breath. Preserve the ordering of repeated phrases.
    n = len(a)
    m = len(b)
    path = np.zeros((n + 1, m + 1), np.uint8)
    prev = np.arange(m + 1, dtype=np.int32) * 4
    row = prev.copy()
    for i in range(1, n + 1):
        v = a[i - 1] == 126
        row[0] = i * 4
        for j in range(1, m + 1):
            if v:
                cost = (0 if b[j - 1] == 32 else 7) + max(0, 25 - gaps[j - 1])
            else:
                cost = 0 if a[i - 1] == b[j - 1] else 5
            diag = prev[j - 1] + cost
            up = prev[j] + (36 if v else 4)
            left = row[j - 1] + 4
            best = min(diag, up, left)
            row[j] = best
            path[i, j] = 0 if best == diag else 1 if best == up else 2
        prev, row = row, prev
    out = np.zeros(n, dtype=np.int32)
    while n > 0 and m > 0:
        d = path[n, m]
        if d != 2:
            out[n - 1] = m
            n -= 1
        if d != 1:
            m -= 1
    return out


def anchors(key, verses, frames):
    idx = np.where(
        (frames != 0) & (frames != labels.index("'")) & (np.roll(frames, 1) != frames)
    )[0]
    gaps = np.diff(idx, append=idx[-1])
    # This recording announces the chapter, then leaves a one-second pause.
    cut = np.argmax(gaps[: np.searchsorted(idx, 250)]) + 1
    if gaps[cut - 1] < 41 or idx[cut] > 235:
        print("INTRO", key, idx[cut] * 20, gaps[cut - 1] * 20)
    heard = "".join(labels[k] for k in frames[idx]).replace("|", " ")
    ref = "~".join(
        " ".join(re.findall("[A-Z]+", v.upper().replace("’", "").replace("'", "")))
        for v in verses
    )
    encoded = lambda s: np.frombuffer(s.encode("ascii"), np.uint8)
    path = match(encoded(ref), encoded(heard[cut:]), gaps[cut:])
    splits = [cut] + [cut + int(path[k]) for k, c in enumerate(ref) if c == "~"]
    for i, j in enumerate(splits):
        if j >= len(idx) or (i > 0 and j <= splits[i - 1]):
            raise ValueError((key, i + 1, j))
        if i > 0 and (gaps[j - 1] < 19 or heard[j - 1] != " " or gaps[j - 1] > 45):
            print(
                "CHECK",
                key,
                i + 1,
                idx[j] * 20,
                gaps[j - 1] * 20,
                heard[j - 17 : j] + ">" + heard[j : j + 24],
                verses[i][:25],
            )
    return [int(idx[j] * 20) for j in splits]


@njit(cache=False)
def dtw(a):
    n, t = a.shape
    d = np.zeros((n + 1, t + 1), np.float32)
    d[1:, 0] = -1e8
    d[0, 1:] = -1e8
    for i in range(1, n + 1):
        for j in range(1, t + 1):
            d[i, j] = max(d[i - 1, j - 1], d[i, j - 1], d[i - 1, j]) + a[i - 1, j - 1]
    out = np.zeros(n, np.int32)
    while n > 0 and t > 0:
        out[n - 1] = t - 1
        best = max(d[n - 1, t - 1], d[n, t - 1], d[n - 1, t])
        if best == d[n - 1, t - 1]:
            n -= 1
            t -= 1
        elif best == d[n, t - 1]:
            t -= 1
        else:
            n -= 1
    return out


def whisper(model, heads, tok, mel, ids):
    frames = len(mel) // 2
    mel = mx.pad(mel, [(0, 3000 - len(mel)), (0, 0)], constant_values=mel.min()).astype(
        mx.float16
    )
    tokens = [*tok.sot_sequence, tok.no_timestamps, *ids, tok.eot]
    _, qk = model.forward_with_cross_qk(mel[None], mx.array([tokens]))
    weights = mx.stack([qk[l][0, h, :, :frames] for l, h in heads])
    weights = mx.softmax(weights, axis=-1, precise=True).astype(mx.float32)
    weights = (weights - weights.mean(axis=1, keepdims=True)) * mx.rsqrt(
        mx.var(weights, axis=1, keepdims=True) + 1e-12
    )
    matrix = np.array(weights.mean(axis=0)[len(tok.sot_sequence) : -1])
    smooth = (matrix + np.roll(matrix, 1, axis=1) + np.roll(matrix, -1, axis=1)) / 3
    return dtw(smooth) * 20


def timestamps(model, heads, tok, title, key, a, verses, rough):
    mel = log_mel_spectrogram(a)
    mx.eval(mel)
    dur = len(mel) * 10
    verses = [re.sub("^[^a-zA-Z]+[A-Z]+[.] ", "", v).replace("’", "'") for v in verses]
    starts = rough + [dur]
    title += " chapter " + key.split(".")[1] + "."
    times = []
    i = 0
    # Keep the target verses inside each 30 s window, with up to 6.5 s
    # of spoken context on either side for first/last word alignment.
    while i < len(verses):
        j = i + 1
        while j < len(verses) and starts[j] - starts[i] < 16500:
            j += 1
        begin = 0 if i == 0 else max(starts[i] - 6500, starts[i - 1] - 200)
        end = min(starts[j - 1] + 6500, starts[j] - 200 if j < len(verses) else dur)
        begin = begin // 20 * 20
        if i == 0:
            prefix = title
        else:
            words = verses[i - 1].split()
            n = max(
                1, round(len(words) * (starts[i] - begin) / (starts[i] - starts[i - 1]))
            )
            prefix = " ".join(words[-n:])
        ids = tok.encode(" " + prefix)
        boundaries = []
        for k in range(i, j):
            boundaries.append(len(ids))
            words = verses[k].split()
            n = max(
                1, round(len(words) * (end - starts[k]) / (starts[k + 1] - starts[k]))
            )
            ids += tok.encode(" " + " ".join(words[:n]))
        t = whisper(model, heads, tok, mel[begin // 10 : end // 10], ids)
        times.extend(int(t[k]) + begin for k in boundaries)
        i = j
    return times


def refine(key, lines, pcm, s, rough, whisper):
    # Measure the waveform around each Whisper boundary. Prefer the onset
    # following a sustained breath, rather than a timestamp inside the pause.
    block = s // 200
    peaks = np.max(np.abs(pcm[: len(pcm) // block * block].reshape(-1, block)), axis=1)
    active = peaks > 0.008
    energy = np.convolve(active.astype("int32"), np.ones(5, dtype="int32"), "same") >= 2
    starts = np.where(np.diff(energy.astype(int)) == 1)[0] + 1
    ends = np.where(np.diff(energy.astype(int)) == -1)[0] + 1
    if not energy[0]:
        starts = starts[1:]
    gaps = (starts[: len(ends)] - ends[: len(starts)]) * 5
    strong = starts[: len(gaps)][gaps >= 125] * 5
    result = []
    for i, (anchor, t) in enumerate(zip(rough, whisper)):
        # Whisper can land late on the first word after long silence.
        target = t - 40
        onset = int(strong[np.argmin(abs(strong - target))])
        if abs(onset - anchor) > 175:
            alternate = int(strong[np.argmin(abs(strong - anchor))])
            if abs(alternate - anchor) > 175:
                print("REVIEW", key, i + 1, anchor, t, onset, alternate, lines[i][:30])
                onset = anchor
            else:
                onset = alternate
        if abs(t - anchor) > 750:
            print("DISAGREE", key, i + 1, anchor, t, onset, lines[i][:30])
        assert 0 < onset < len(pcm) * 1000 / s
        assert not result or onset > result[-1]
        result.append(onset)
    assert len(result) == len(lines)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "audio", type=Path, help="kjv/ directory containing 01-Genesis, ..."
    )
    parser.add_argument("model", type=Path, help="Local Whisper Tiny English directory")
    parser.add_argument("output", type=Path, help="Destination JSON file")
    parser.add_argument("--only", help="Single chapter, e.g. PSA.23")
    args = parser.parse_args()
    mx.set_cache_limit(384 * 1024**2)
    mx.set_memory_limit(2200 * 1024**2)
    torch.set_num_threads(4)
    ctc = bundle.get_model().eval()
    model = load_model(str(args.model), mx.float16)
    heads = json.loads((args.model / "generation_config.json").read_text())[
        "alignment_heads"
    ]
    tok = get_tokenizer(False)
    catalog = json.loads(
        (ROOT / "BibleApp/BibleApp/Resources/json/bible_books.json").read_text()
    )
    books = [b for b in catalog["books"] if b["canon"] == "protestant"]
    source = json.loads((ROOT / "data/source/KJV.json").read_text())["books"]
    result = {}
    for n, (book, text) in enumerate(zip(books, source, strict=True), 1):
        slug = book["name"].replace(" ", "")
        for c, chapter in enumerate(text["chapters"], 1):
            key = f"{book['id']}.{c}"
            if args.only and key != args.only:
                continue
            file = args.audio / f"{n:02}-{slug}" / f"{slug}-{c:03}.mp3"
            pcm, s = sf.read(file, dtype="float32")
            if pcm.ndim != 1 or chapter["chapter"] != c:
                raise ValueError(key)
            a = soxr.resample(pcm, s, 16000)
            verses = [v["text"] for v in chapter["verses"]]
            rough = anchors(key, verses, recognize(ctc, a))
            times = timestamps(model, heads, tok, book["name"], key, a, verses, rough)
            result[key] = refine(key, verses, pcm, s, rough, times)
    if not result or (not args.only and sum(map(len, result.values())) != 31102):
        raise ValueError("Incomplete KJV dataset")
    rows = [
        json.dumps(k) + ":" + json.dumps(v, separators=(",", ":"))
        for k, v in result.items()
    ]
    args.output.write_text("{\n  " + ",\n  ".join(rows) + "\n}\n")


if __name__ == "__main__":
    main()
