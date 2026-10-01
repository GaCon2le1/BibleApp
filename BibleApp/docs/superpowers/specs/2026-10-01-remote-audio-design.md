# Remote audio on Cloudflare R2 — design

Date: 2026-10-01. Builds on [2026-09-29-audio-listen-design.md](2026-09-29-audio-listen-design.md).

## Goal

Keep the app small as the episode count grows. Episodes, their transcripts and
the episode list live on Cloudflare R2. The app streams them, and lets the
user download an episode to listen offline.

## Decisions

- Both `episodes.json` and the transcripts are on R2, so adding an episode is
  an upload with no app release.
- Streaming plus a per-episode **Download** button (offline listening).
- The user has a Cloudflare account but no domain. Development uses the bucket's
  `r2.dev` URL; a custom domain is attached before release. The base URL is one
  constant, so switching changes nothing else.
- Downloads use a plain `URLSession` (not `AVAssetDownloadURLSession`, which
  targets HLS).

## R2 layout

```
episodes.json
<id>.m4a
<id>.transcript.json
```

`episodes.json` keeps its current shape. `file` and `transcript` become paths
relative to the base URL, so a domain change needs no JSON edit. Audio is AAC
`.m4a`, 48–64 kbps mono for speech (about 10–12 MB per 25 minutes).

## Components

- **`AudioConfig`** (app): `baseURL` constant and the Caches directory used for
  downloads and the cached catalog.
- **`EpisodeLibrary`** (changed): loads `episodes.json` from R2, caches the last
  good copy in Caches, and falls back to that copy, then to the bundled
  `episodes.json`, so the Listen tab is never empty. `ListenView` shows the
  cached list immediately and refreshes in the background.
- **`EpisodeStore`** (new): resolves what to play for an episode: the
  downloaded local file if present, else `baseURL/<file>`. Also loads and
  caches the transcript.
- **`DownloadManager`** (new, `@Observable`): downloads an episode's audio (and
  transcript) with progress, supports cancel and delete, and uses a background
  `URLSession` so downloads continue when the app is left. State per episode:
  not downloaded, downloading(progress), downloaded.
- **`AudioPlayer`** (small change): asks `EpisodeStore` for the URL instead of
  the bundle, and exposes `isBuffering` for the UI. Now Playing, the lyrics
  Live Activity and resume positions are unchanged.
- **`ListenView`** (changed): per-row Download / progress ring / downloaded
  badge (long press or swipe to delete), and a spinner while buffering.
- **`BibleFeedKit`**: `Episode` doc comments updated to say "relative path";
  pure logic (URL resolution, catalog fallback choice) lives here so it is
  unit-testable.

## Data flow

Open Listen → show cached catalog → fetch `episodes.json` in the background →
update list. Tap play → `EpisodeStore` picks local or remote URL →
`AVPlayer` plays → transcript loads in the background and karaoke starts when
it arrives; audio never waits for it.

## Errors

- Offline on open: cached catalog. An episode that is not downloaded says it
  needs a connection.
- Network drops mid-play: existing "Couldn't play this episode" alert; the saved
  position is kept.
- Failed or cancelled download: partial file removed, never marked downloaded.
- Missing transcript: plays without karaoke (current behaviour).
- Invalid `episodes.json` from the server: ignore it, keep the cached one.

## Testing

Unit tests (BibleFeedKit): URL resolution (local vs remote), catalog fallback
order, relative-path joining. App tests: `DownloadManager` lifecycle
(complete, cancel, failure) against a stub session. Manual on the Simulator:
stream, download, then play with the network off.

## Out of scope

- Upload tooling beyond a short setup note in `docs/`: creating the bucket and
  uploading with `wrangler`.
- Resumable downloads across app launches beyond what the background session
  gives for free.
- Removing the bundled `test.m4a` / `test.mp3` (they stay as the first-run
  fallback until real episodes are on R2; the user decides when).
