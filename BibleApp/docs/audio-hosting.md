# Hosting audio on Cloudflare R2

The app streams episodes from a public R2 bucket. Layout:

```
episodes.json
<id>.m4a
<id>.transcript.json
```

File names are flat and are used as-is by the app. Never reuse a name for
different content (the app caches transcripts by name): publish a new name.

## One-time setup

1. In the Cloudflare dashboard open R2 and create a bucket, e.g. `bible-audio`.
2. Bucket → Settings → Public Development URL → Enable. Copy the
   `https://pub-….r2.dev` URL. (`r2.dev` is rate limited: before release attach
   a custom domain under Settings → Custom Domains and use that URL instead.)
3. Put the URL in `AudioConfig.baseURL` (`BibleApp/Audio/AudioConfig.swift`).

## Preparing an episode

Episodes are made from a script in `docs/audio-scripts/` (see
`guided-reflection.md` for the format). Run these from the Xcode project dir:

```bash
# 1. Speech: voice M2, English, mono AAC 64 kbps (about 2.5 MB per 6 minutes)
~/Desktop/Supertonic/py/.venv/bin/python ../tools/synthesize_episode.py \
    docs/audio-scripts/hope-en.txt -o docs/audio-scripts/audio/hope-en.m4a --gap 1.2

# 2. Karaoke transcript, using the script's own text and whisper only for timing
../tools/align_transcript.py docs/audio-scripts/hope-en.txt docs/audio-scripts/audio/hope-en.m4a

# 3. episodes.json for everything in audio/ (order and titles: episodes-meta.json)
../tools/build_episode_catalog.py docs/audio-scripts/episodes-meta.json docs/audio-scripts/audio
```

For audio that did not come from a script, encode it with
`afconvert -f m4af -d aac -b 64000 -c 1 input.mp3 my-episode.m4a` and use
`../tools/transcribe_audio.py my-episode.m4a` for the transcript (whisper's
own text, so read it through and fix it by hand).

The `episodes.json` entries look like:

```json
{
  "id": "hope-en",
  "title": "Hope",
  "subtitle": "Romans 15:13",
  "file": "hope-en.m4a",
  "durationSeconds": 408.177,
  "transcript": "hope-en.transcript.json"
}
```

## Uploading

```bash
npx wrangler login
cd docs/audio-scripts/audio
for f in *.m4a; do npx wrangler r2 object put bible-audio/$f --file $f --content-type audio/mp4 --remote; done
for f in *.transcript.json; do npx wrangler r2 object put bible-audio/$f --file $f --content-type application/json --remote; done
npx wrangler r2 object put bible-audio/episodes.json --file episodes.json --content-type application/json --remote
```

Upload `episodes.json` last, so the app never lists an episode that is not
there yet. Check: `curl -I <base URL>/episodes.json` returns `200`.

The app shows a new episode the next time the Listen tab opens (or on
pull-to-refresh). Removing an episode from `episodes.json` removes it from the
list; delete its files from the bucket afterwards.
