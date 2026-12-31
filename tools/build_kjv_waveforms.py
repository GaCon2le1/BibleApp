"""Precompute the KJV player artwork from the same mono MP3s served by R2.

Run with Python 3, numpy and soundfile: python3 tools/build_kjv_waveforms.py /path/to/kjv
Each base64 value contains 80 overview bars, then one level per 200 ms.
"""
import argparse
import base64
import json
from pathlib import Path

import numpy as np
import soundfile as sf

RESOURCES = Path(__file__).resolve().parents[1] / "BibleApp/BibleApp/Resources/json"


def levels(path):
    pcm, rate = sf.read(path, dtype="float32")
    if pcm.ndim != 1 or len(pcm) < 80 or rate % 5:
        raise ValueError(f"Expected mono recording at a multiple of 5 Hz: {path}")
    energy = np.square(pcm)

    def rms(offsets):
        counts = np.diff(offsets, append=len(pcm))
        return np.sqrt(np.add.reduceat(energy, offsets) / counts)

    overview = rms(np.arange(80) * len(pcm) // 80)
    envelope = rms(np.arange(0, len(pcm), rate // 5))
    # Let quiet speech register, without allowing isolated peaks to dominate.
    def normalize(values):
        high = max(float(np.percentile(values, 98)), 1e-6)
        return np.rint(255 * np.clip(values / high, 0, 1)).astype(np.uint8)

    return base64.b64encode(normalize(overview).tobytes() + normalize(envelope).tobytes()).decode()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("kjv", type=Path)
    args = parser.parse_args()
    books = json.loads((RESOURCES / "bible_books.json").read_text())["books"]
    result = {}
    for n, book in enumerate((b for b in books if b["canon"] == "protestant"), 1):
        name = book["name"].replace(" ", "")
        for chapter in range(1, book["chapters"] + 1):
            path = args.kjv / f"{n:02}-{name}" / f"{name}-{chapter:03}.mp3"
            result[f"kjv.{book['id']}.{chapter}"] = levels(path)
        print(book["id"], len(result), flush=True)
    if len(result) != 1189:
        raise ValueError("Incomplete KJV catalog")
    (RESOURCES / "kjv_waveforms.json").write_text(json.dumps(result, indent=2) + "\n")


if __name__ == "__main__":
    main()
