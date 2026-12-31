"""Build the offline Psalm selections from the same narrated KJV masters as the Worker."""
import argparse
import json
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
AUDIO = ROOT / "BibleApp/BibleApp/Resources/audio"
SELECTIONS = [
    (90, 14, 17, "Before work", "The work of my hands", "purpose",
     "Lord, help me give my full attention to one task today. Let my work be a kindness to someone else."),
    (143, 8, 10, "Before work", "Show me the way", "guidance",
     "God, when I open my calendar, show me where to leave room for someone who needs me."),
    (121, 5, 8, "For my family", "Coming home safely", "love",
     "Father, I entrust each person on my mind to you. Stay close to those I cannot reach today."),
    (133, 1, 3, "For my family", "Under one roof", "love",
     "Lord, give me the patience to put my phone down and hear the whole story when we sit together."),
    (141, 1, 3, "A hard conversation", "Guard my words", "guidance",
     "God, you know the words I have rehearsed. Help me pause long enough to hear the other person."),
    (19, 12, 14, "A hard conversation", "An honest apology", "forgiveness",
     "Lord, help me name what I did without making excuses. Show me one way to repair the harm."),
    (4, 6, 8, "When sleep won’t come", "I lie down in peace", "peace",
     "Lord, the house is quiet and my thoughts are still moving. I leave tomorrow in your hands."),
    (3, 3, 6, "When sleep won’t come", "Through the night", "strength",
     "Father, when I wake in the dark, remind me that you are here. Help me rest again."),
]


def build(masters):
    with (ROOT / "data/source/KJV.json").open() as source:
        psalms = json.load(source)["books"][18]
    assert psalms["name"] == "Psalms"
    starts = json.loads((ROOT / "workers/kjv-audio/verse-starts.json").read_text())
    catalog = []
    for chapter, first, last, collection, title, topic, prayer in SELECTIONS:
        master = masters / f"Psalms-{chapter:03}.mp3"
        verses = psalms["chapters"][chapter - 1]["verses"]
        times = [n / 1000 for n in starts[f"PSA.{chapter}"]]
        assert len(times) == len(verses)
        start = times[first - 1] - 0.18
        end = times[last] - 0.08 if last < len(times) else float(subprocess.check_output(
            ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", master]))
        length = round(end - start, 3)
        name = f"psalm-{chapter}"
        path = AUDIO / (name + ".m4a")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", str(start), "-i", master, "-t", str(length),
                        "-af", f"afade=t=in:d=0.04,afade=t=out:st={length - 0.06}:d=0.06",
                        "-map_metadata", "-1", "-ac", "1", "-c:a", "aac", "-b:a", "64k", path], check=True)
        length = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries",
                                               "format=duration", "-of", "csv=p=0", path]))
        lines = []
        for index in range(first - 1, last):
            text = verses[index]["text"]
            if index == 0:
                text = text.partition(". ")[2]
            lines.append(dict(text=text, start=round(times[index] - start, 3),
                              end=round(times[index + 1] - start, 3) if index + 1 < last else length))
        catalog.append(dict(episode=dict(id=name, title=title, subtitle=f"Psalm {chapter}:{first}–{last}",
                                         file=path.name, durationSeconds=length),
                            topic=topic, collection=collection, prayer=prayer,
                            verseID=f"PSA.{chapter}.{first}", lines=lines))
        print(name, length, lines[0]["text"][:35])
    (AUDIO / "prayer-psalms.json").write_text(json.dumps(catalog, indent=2, ensure_ascii=False) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("masters", type=Path, help="KJV 19-Psalms folder")
    build(parser.parse_args().masters)
