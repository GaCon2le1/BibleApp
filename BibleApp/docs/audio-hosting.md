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

Speech needs little bandwidth. Encode to mono AAC at 64 kbps (about 11 MB per
25 minutes):

```bash
afconvert -f m4af -d aac -b 64000 -c 1 input.mp3 my-episode.m4a
afinfo my-episode.m4a | grep -E "estimated duration|Data format"
```

Optional karaoke transcript, written beside the audio as
`my-episode.transcript.json` (check the text by hand before shipping):

```bash
../tools/transcribe_audio.py my-episode.m4a
```

Add the episode to `episodes.json` (`durationSeconds` from `afinfo`):

```json
{
  "episodes": [
    {
      "id": "my-episode",
      "title": "Title",
      "subtitle": "Subtitle",
      "file": "my-episode.m4a",
      "durationSeconds": 1469.1,
      "transcript": "my-episode.transcript.json"
    }
  ]
}
```

## Uploading

```bash
npx wrangler login
npx wrangler r2 object put bible-audio/my-episode.m4a --file my-episode.m4a --content-type audio/mp4 --remote
npx wrangler r2 object put bible-audio/my-episode.transcript.json --file my-episode.transcript.json --content-type application/json --remote
npx wrangler r2 object put bible-audio/episodes.json --file episodes.json --content-type application/json --remote
```

Upload `episodes.json` last, so the app never lists an episode that is not
there yet. Check: `curl -I <base URL>/episodes.json` returns `200`.

The app shows a new episode the next time the Listen tab opens (or on
pull-to-refresh). Removing an episode from `episodes.json` removes it from the
list; delete its files from the bucket afterwards.
