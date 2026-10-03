# Psalms audio — design

Date: 2026-10-03. Builds on [2026-09-29-audio-listen-design.md](2026-09-29-audio-listen-design.md)
and [2026-10-01-remote-audio-design.md](2026-10-01-remote-audio-design.md).

## Goal

Add Bible-text audio to the Listen tab, starting small: the 150 chapters of
Psalms, read aloud in two translations (BSB and KJV). The guided reflections
stay the main way in; Psalms is a second section for people who want the text
itself.

## Decisions

- **Scope:** Psalms only, chosen because chapters are short (about 1-3 minutes,
  Psalm 119 about 20), the book suits listening for peace, and it keeps the
  first batch to roughly 6 hours of audio per translation.
- **Translations:** BSB and KJV, both read. The one played follows the user's
  `preferredTranslation`; if that translation has no audio for a chapter (for
  example CPDV), BSB plays.
- **Voice:** the same as the reflections — Supertonic voice M2, `en`, speed 0.85.
- **Where:** a "Psalms" section in the Listen tab. No button on verse cards and
  no chapter reader in this batch (the app has no chapter screen yet).
- **Catalog:** a separate `psalms.json`, not 300 more entries in `episodes.json`.
- **No change to `Episode`.** The player, downloads, progress and transcripts all
  key on `episode.id` and `episode.file`. A catalog entry is turned into an
  ordinary `Episode` for the chosen translation before it reaches the player.
- **Audio is remote only.** Nothing is bundled; about 350 MB lives on R2.

## 1. Producing the audio

New tool `tools/build_psalms.py`, run on the user's machine.

- Reads the full text from `data/source/BSB.json` and `KJV.json` (not the feed
  shards, which hold only curated verses). Psalms is the book named "Psalms",
  150 chapters in both files.
- For each chapter and translation, writes a script in the format
  `synthesize_episode.py` already reads: a first paragraph "Psalm N", then one
  verse per line, a `<break time="0.6s" />` line between verses, no verse
  numbers spoken.
- Verse 1 of many psalms starts with the superscription ("A Psalm of David, …");
  it is part of the verse text and is read as is.
- KJV Psalm 119 carries Hebrew letter headings inside the verse text
  (`א ALEPH. Blessed are…`). The tool strips a leading Hebrew letter plus its
  name so the voice does not stumble; a test pins this.
- Hands each script to `synthesize_episode.py`, then `transcribe_audio.py`
  (both unchanged, called as they are today with the Supertonic venv's Python).
- Resumable: a chapter whose `.m4a` already exists is skipped, so it can be run
  in batches (say 20 chapters a night) and stopped at any time.
- Output is flat, named for the episode id: `psalm-023-bsb.m4a`,
  `psalm-023-bsb.transcript.json`, and the same for `kjv`. Flat because the
  download code writes `downloadsDirectory/<file>` with no subfolders.
- Finishes by writing `psalms.json` from the files actually on disk (durations
  from `afinfo`, as `build_episode_catalog.py` does), so the catalog always
  matches what can be uploaded.

Expected: about 40.5k words (BSB) and 43.8k (KJV); at 0.85 speed and with pauses,
roughly 5.5 and 6 hours. Synthesis runs near real time on CPU, so about 12
hours in total.

## 2. Catalog and how the app uses it

`psalms.json`:

```json
{ "chapters": [
  { "chapter": 23,
    "translations": {
      "bsb": { "durationSeconds": 95.2, "hasTranscript": true },
      "kjv": { "durationSeconds": 101.7, "hasTranscript": true } } }
] }
```

`PsalmCatalog` (new, in `BibleFeedKit` next to `Episode`, so it is unit-testable):

- `decode(_ data: Data)` reads the JSON; a chapter entry that is malformed is
  dropped, the rest kept.
- `episodes(for translation:)` returns `[Episode]` sorted by chapter number. For
  each chapter it uses the chosen translation, else BSB, else omits the chapter.
  The episode is `id: "psalm-023-bsb"`, `title: "Psalm 23"`,
  `subtitle: "Psalms · BSB"`, `file: "psalm-023-bsb.m4a"`, `transcript:
  "psalm-023-bsb.transcript.json"` when present.
- The id and file contain the translation, so listening progress and downloads
  for BSB and KJV are independent. Switching translation starts that chapter
  again, which is intended.

`EpisodeLibrary` loads `psalms.json` the same way it loads `episodes.json`
(cached copy, else bundled, then refresh from R2; a failed, broken or empty
answer keeps the current list) and exposes the catalog. R2 holds `psalms.json`
at the top level next to `episodes.json`.

## 3. Listen tab

- A two-segment picker at the top: **Reflections** (today's list) and **Psalms**
  (150 chapters). Psalms rows reuse `EpisodeRow` and `DownloadButton`, so they
  get progress, "Played" and download for free. No new screens, no jump-to-chapter
  field.
- The picker, and the Psalms segment, appear only when `AudioConfig.baseURL` is
  set and the catalog has loaded at least one chapter. Today `baseURL` is `nil`,
  so users see no change until the R2 bucket exists.
- Finishing a chapter stops playback; auto-advancing to the next chapter needs a
  queue in `AudioPlayer` and is left for later.

## 4. Errors and testing

Errors: missing preferred translation falls back to BSB; missing both omits the
chapter; a broken or empty catalog keeps the previous one; chapters already
downloaded play offline.

Tests:

- `PsalmCatalog` (Swift): ids and file names, BSB fallback, malformed entries
  dropped, sort by chapter, subtitle names the translation used.
- `build_psalms.py` (Python, like the other `tools/test_*.py`): verse order and
  count (Psalm 117 has 2 verses, Psalm 119 has 176), the break line between
  verses, no verse numbers, the Hebrew-letter heading stripped from KJV Psalm
  119, resume skipping an existing file, and `psalms.json` listing only chapters
  whose audio exists.
- Manual, in the Simulator: serve a few chapters from a local server, play,
  download, switch translation.

## Known problems this work runs into

- `tools/bible_source.py` still reads `BibleApp/BibleApp/Resources/bible_books.json`,
  but the file now lives in `Resources/json/` (the earlier reorganisation). Its
  loaders raise `SourceDataError` until the path is fixed; `tools/build_feed.py`
  has the same stale path. This work fixes `bible_source.py`, which it needs, and
  notes `build_feed.py`.
- Credits: Supertonic (OpenRAIL-M, attribution required) is already a
  to-do before release. Add the BSB source line to the same credits screen. KJV
  is public domain in the US. The BSB's public-domain status should be
  re-checked by the user before release.
- R2: nothing here ships until the bucket exists (`AudioConfig.baseURL`).

## Out of scope

Other books, auto-advance, a chapter reader, a "listen" button on verse cards,
Vietnamese audio, CPDV audio.
