#!/usr/bin/env python3
"""Build episodes.json from the finished episode audio.

Reads the episode list (id, title, subtitle, in listening order) from a meta
file and, for each <id>.m4a found in the audio folder, adds an entry with its
duration (from `afinfo`) and its <id>.transcript.json if that exists. Episodes
with no audio yet are left out, so the file always matches what can be
uploaded. Writes episodes.json into the audio folder.

Usage: tools/build_episode_catalog.py BibleApp/docs/audio-scripts/episodes-meta.json \\
           BibleApp/docs/audio-scripts/audio
"""
import json, pathlib, re, subprocess, sys


def build_catalog(meta, durations, transcripts):
    """meta: [{"id", "title", "subtitle"}] in order; durations: {id: seconds}
    for episodes whose audio exists; transcripts: ids that have a transcript."""
    episodes = []
    for item in meta:
        episode_id = item["id"]
        if episode_id not in durations:
            continue
        episode = {"id": episode_id, "title": item["title"], "subtitle": item["subtitle"],
                   "file": f"{episode_id}.m4a",
                   "durationSeconds": round(durations[episode_id], 3)}
        if episode_id in transcripts:
            episode["transcript"] = f"{episode_id}.transcript.json"
        episodes.append(episode)
    return {"episodes": episodes}


def audio_duration(path):
    out = subprocess.run(["afinfo", str(path)], capture_output=True, text=True, check=True).stdout
    return float(re.search(r"estimated duration: ([\d.]+) sec", out).group(1))


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    meta = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
    folder = pathlib.Path(sys.argv[2])
    durations = {m["id"]: audio_duration(folder / f"{m['id']}.m4a")
                 for m in meta if (folder / f"{m['id']}.m4a").exists()}
    transcripts = {m["id"] for m in meta if (folder / f"{m['id']}.transcript.json").exists()}
    catalog = build_catalog(meta, durations, transcripts)
    out = folder / "episodes.json"
    out.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for episode in catalog["episodes"]:
        print(f"{episode['id']:14} {episode['durationSeconds'] / 60:5.1f} min"
              f"{'' if 'transcript' in episode else '  (no transcript)'}")
    print(f"Wrote {out} with {len(catalog['episodes'])} of {len(meta)} episodes")


if __name__ == "__main__":
    main()
