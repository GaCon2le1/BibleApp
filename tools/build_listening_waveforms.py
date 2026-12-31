"""Build 80 RMS bars per bundled spoken recording and short prayer. Requires ffmpeg."""
import array
import base64
import json
from pathlib import Path
import subprocess

resources = Path(__file__).resolve().parents[1] / "BibleApp/BibleApp/Resources"
audio = resources / "audio"


def bars(samples):
    levels = []
    for i in range(80):
        part = samples[len(samples)*i//80:len(samples)*(i+1)//80]
        levels.append((sum(x*x for x in part)/len(part))**0.5)
    return base64.b64encode(bytes(round(255*v/max(levels)) for v in levels)).decode()


if __name__ == "__main__":
    result = {}
    for file in sorted(audio.glob("*.m4a")):
        samples = array.array("h")
        samples.frombytes(subprocess.check_output(["ffmpeg", "-loglevel", "error", "-i", file,
                                                   "-ac", "1", "-ar", "4000", "-f", "s16le", "-"]))
        result[file.stem] = bars(samples)
        timing = file.with_suffix(".transcript.json")
        if timing.exists():
            prayer = json.loads(timing.read_text())["prayer"]
            result["short." + file.stem] = bars(samples[int(prayer["start"]*4000):int(prayer["end"]*4000)])
    (resources / "json/listening_waveforms.json").write_text(json.dumps(result, indent=2) + "\n")
