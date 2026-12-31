#!/usr/bin/env python3
"""Turn a script into an episode: Supertonic speech plus the pauses, as .m4a.

The script is plain text. Blank lines separate paragraphs, each read as one
unit with a short gap after it. A line holding only `<break time="3s" />`
adds that much silence on top of the gap (a break tag inside a line is
dropped, not read aloud).

It needs numpy, soundfile and onnxruntime, which the Supertonic checkout's
virtualenv has, so run it with that Python:

    ~/Desktop/Supertonic/py/.venv/bin/python tools/synthesize_episode.py \\
        BibleApp/docs/audio-scripts/forgiveness-en.txt

(from the repo root; from the Xcode project dir use ../tools/ and drop the
BibleApp/ prefix)

The result is encoded for the app (mono AAC, 64 kbps) next to the script. Then
run tools/transcribe_audio.py on it for the karaoke transcript.
"""
import argparse, pathlib, re, subprocess, sys, tempfile, time

DEFAULT_SUPERTONIC = pathlib.Path.home() / "Desktop" / "Supertonic"
BREAK_LINE = re.compile(r'^\s*<break\s+time="(\d+(?:\.\d+)?)s"\s*/>\s*$')
BREAK_INLINE = re.compile(r'\s*<break\s+time="[\d.]+s"\s*/>\s*')


def parse_script(text):
    """Script text -> [("speak", paragraph) | ("pause", seconds)], in order."""
    items, paragraph = [], []

    def flush():
        if paragraph:
            items.append(("speak", " ".join(paragraph)))
            paragraph.clear()

    for raw in text.splitlines():
        line = raw.strip()
        pause = BREAK_LINE.match(line)
        if pause:
            flush()
            items.append(("pause", float(pause.group(1))))
        elif line:
            paragraph.append(BREAK_INLINE.sub(" ", line).strip())
        else:
            flush()
    flush()
    return items


def synthesize(items, args):
    import numpy as np
    import soundfile as sf
    sys.path.insert(0, str(args.supertonic / "py"))
    from helper import load_text_to_speech, load_voice_style

    voice = args.supertonic / "assets" / "voice_styles" / f"{args.voice}.json"
    if not voice.exists():
        sys.exit(f"Voice not found: {voice}")
    print("Loading the model...", flush=True)
    tts = load_text_to_speech(str(args.supertonic / "assets" / "onnx"))
    style = load_voice_style([str(voice)], verbose=False)

    rate = tts.sample_rate
    silence = lambda seconds: np.zeros(int(rate * seconds), dtype=np.float32)
    parts = []
    spoken = [item for item in items if item[0] == "speak"]
    done = 0
    for kind, value in items:
        if kind == "pause":
            parts.append(silence(value))
            continue
        done += 1
        started = time.time()
        wav, duration = tts(text=value, lang=args.lang, style=style,
                            total_step=args.steps, speed=args.speed)
        parts.append(wav[0, :int(rate * duration[0])].astype(np.float32))
        parts.append(silence(args.gap))
        print(f"[{done}/{len(spoken)}] {duration[0]:.1f}s audio in {time.time() - started:.1f}s: "
              f"{value[:50]}", flush=True)
    return np.concatenate(parts), rate, sf


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("script", type=pathlib.Path)
    parser.add_argument("-o", "--out", type=pathlib.Path,
                        help="output .m4a (default: beside the script)")
    parser.add_argument("-v", "--voice", default="M2")
    parser.add_argument("-l", "--lang", default="en")
    parser.add_argument("--speed", type=float, default=0.85)
    parser.add_argument("--steps", type=int, default=32, help="denoising steps")
    parser.add_argument("--gap", type=float, default=0.9,
                        help="seconds of silence after each paragraph")
    parser.add_argument("--supertonic", type=pathlib.Path, default=DEFAULT_SUPERTONIC,
                        help="Supertonic checkout")
    args = parser.parse_args()

    items = parse_script(args.script.read_text(encoding="utf-8"))
    if not any(kind == "speak" for kind, _ in items):
        sys.exit("The script has nothing to say.")
    out = args.out or args.script.with_suffix(".m4a")

    audio, rate, sf = synthesize(items, args)
    with tempfile.TemporaryDirectory() as tmp:
        wav = pathlib.Path(tmp) / "episode.wav"
        sf.write(wav, audio, rate)
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", "-c", "1",
                        str(wav), str(out)], check=True)
    print(f"Wrote {out} ({len(audio) / rate:.0f}s, {out.stat().st_size / 1e6:.1f} MB)")


if __name__ == "__main__":
    main()
