# Remote Audio on Cloudflare R2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Episodes, transcripts and the episode list live on Cloudflare R2; the app streams them and lets the user download episodes for offline listening.

**Architecture:** Pure source/catalog logic goes in `BibleFeedKit` (unit-tested). The app gets `AudioConfig` (base URL, directories), `EpisodeStore` (resolves audio/transcript: download → bundled → server), a remote-aware `EpisodeLibrary`, and `DownloadManager` (background `URLSession`). `AudioPlayer` asks `EpisodeStore` for the URL and loads the transcript asynchronously.

**Tech Stack:** SwiftUI, AVFoundation, URLSession, SwiftPM (`BibleFeedKit`, Swift Testing), Cloudflare R2 + wrangler.

Spec: [../specs/2026-10-01-remote-audio-design.md](../specs/2026-10-01-remote-audio-design.md)

## Global Constraints

- Paths below are relative to the Xcode project dir `BibleApp/` (repo root is one level up). The package is `../packages/BibleFeedKit`.
- `BibleApp/` (the app source dir) is a file-system-synchronized Xcode group: new files there join the app target automatically.
- Project default actor isolation is `MainActor` (`SWIFT_DEFAULT_ACTOR_ISOLATION`). Mark pure/background-safe types and URLSession delegate methods `nonisolated`. Existing code reaches the player from non-main callbacks with `Task { @MainActor in AudioPlayer.shared… }`; follow that pattern.
- There is **no app test target**. Logic worth unit-testing goes in `BibleFeedKit`; app-side code is verified by building and by the manual checks in each task.
- Episode `file` / `transcript` values are flat file names (no subdirectories), used as the server path, the bundled file name and the downloaded file name.
- Until the bucket exists, `AudioConfig.baseURL` is `nil` and the app must behave exactly as today (bundled episodes only).
- Use `/usr/bin/git` for git commands. Package tests: `cd ../packages/BibleFeedKit && swift test`. App build: `xcodebuild -project BibleApp.xcodeproj -scheme BibleApp -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build`.
- Deviations from the spec: (1) downloads go in Application Support (excluded from backup), not Caches, because iOS may purge Caches and a user-requested download should not vanish; the catalog and transcript caches stay in Caches. (2) `DownloadManager` has no unit tests (no app test target); it is verified manually in Task 3.

---

### Task 1: Episode source and catalog fallback (BibleFeedKit)

**Files:**
- Create: `../packages/BibleFeedKit/Sources/BibleFeedKit/EpisodeSource.swift`
- Modify: `../packages/BibleFeedKit/Sources/BibleFeedKit/Episode.swift`
- Test: `../packages/BibleFeedKit/Tests/BibleFeedKitTests/EpisodeSourceTests.swift`

**Interfaces:**
- Produces:
  - `enum EpisodeSource: Equatable, Sendable { case local(URL), remote(URL) }` with `var url: URL`, `var isRemote: Bool`, and `static func resolve(path: String, base: URL?, downloaded: URL?, bundled: URL?) -> EpisodeSource?` (precedence: downloaded, bundled, then `base` + `path`; nil if none apply).
  - `EpisodeCatalog.firstValid(_ candidates: [Data?]) -> [Episode]` — the first candidate that decodes to a non-empty list, else `[]`.

- [ ] **Step 1: Write the failing tests**

Create `../packages/BibleFeedKit/Tests/BibleFeedKitTests/EpisodeSourceTests.swift`:

```swift
import Testing
import Foundation
@testable import BibleFeedKit

private let base = URL(string: "https://pub-abc.r2.dev")!
private let downloaded = URL(fileURLWithPath: "/downloads/a.m4a")
private let bundled = URL(fileURLWithPath: "/bundle/a.m4a")

@Test func downloadedCopyWinsOverEverything() {
    let source = EpisodeSource.resolve(path: "a.m4a", base: base, downloaded: downloaded, bundled: bundled)
    #expect(source == .local(downloaded))
}

@Test func bundledCopyWinsOverServer() {
    let source = EpisodeSource.resolve(path: "a.m4a", base: base, downloaded: nil, bundled: bundled)
    #expect(source == .local(bundled))
}

@Test func fallsBackToServer() {
    let source = EpisodeSource.resolve(path: "a.m4a", base: base, downloaded: nil, bundled: nil)
    #expect(source == .remote(URL(string: "https://pub-abc.r2.dev/a.m4a")!))
}

@Test func serverURLJoinsWithOrWithoutTrailingSlash() {
    let withSlash = URL(string: "https://pub-abc.r2.dev/")!
    #expect(EpisodeSource.resolve(path: "a.m4a", base: withSlash, downloaded: nil, bundled: nil)?.url.absoluteString
            == "https://pub-abc.r2.dev/a.m4a")
}

@Test func nothingAvailableIsNil() {
    #expect(EpisodeSource.resolve(path: "a.m4a", base: nil, downloaded: nil, bundled: nil) == nil)
}

@Test func onlyServerSourcesAreRemote() {
    #expect(EpisodeSource.remote(base).isRemote)
    #expect(!EpisodeSource.local(bundled).isRemote)
}

private let good = Data(#"{"episodes": [{"id": "a", "title": "A", "subtitle": "S", "file": "a.m4a", "durationSeconds": 10}]}"#.utf8)
private let empty = Data(#"{"episodes": []}"#.utf8)
private let broken = Data("not json".utf8)

@Test func firstValidSkipsMissingBrokenAndEmptyCandidates() {
    #expect(EpisodeCatalog.firstValid([nil, broken, empty, good]).map(\.id) == ["a"])
}

@Test func firstValidPrefersTheEarlierCandidate() {
    let other = Data(#"{"episodes": [{"id": "b", "title": "B", "subtitle": "S", "file": "b.m4a", "durationSeconds": 10}]}"#.utf8)
    #expect(EpisodeCatalog.firstValid([other, good]).map(\.id) == ["b"])
}

@Test func firstValidIsEmptyWhenNothingUsable() {
    #expect(EpisodeCatalog.firstValid([nil, broken, empty]).isEmpty)
    #expect(EpisodeCatalog.firstValid([]).isEmpty)
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `cd ../packages/BibleFeedKit && swift test --filter EpisodeSourceTests 2>&1 | tail -15`
Expected: build FAIL — `cannot find 'EpisodeSource' in scope` / `type 'EpisodeCatalog' has no member 'firstValid'`.

- [ ] **Step 3: Implement**

Create `../packages/BibleFeedKit/Sources/BibleFeedKit/EpisodeSource.swift`:

```swift
import Foundation

/// Where an episode's audio or transcript is read from.
public enum EpisodeSource: Equatable, Sendable {
    /// A file on this device: a download, or one bundled with the app.
    case local(URL)
    /// A file to stream or fetch from the server.
    case remote(URL)

    public var url: URL {
        switch self {
        case .local(let url), .remote(let url): url
        }
    }

    public var isRemote: Bool {
        if case .remote = self { true } else { false }
    }

    /// Picks where to read `path` from: a download first, then a copy
    /// bundled in the app, then `base` + `path` on the server. Nil if none
    /// of them applies.
    public static func resolve(path: String, base: URL?, downloaded: URL?, bundled: URL?) -> EpisodeSource? {
        if let downloaded { return .local(downloaded) }
        if let bundled { return .local(bundled) }
        guard let base else { return nil }
        return .remote(base.appending(path: path))
    }
}

extension EpisodeCatalog {
    /// The first of `candidates` that decodes to at least one episode, so a
    /// missing, broken or empty list falls through to the next. Empty if none
    /// is usable.
    public static func firstValid(_ candidates: [Data?]) -> [Episode] {
        for case let data? in candidates {
            if let episodes = try? decode(data), !episodes.isEmpty {
                return episodes
            }
        }
        return []
    }
}
```

In `../packages/BibleFeedKit/Sources/BibleFeedKit/Episode.swift`, replace the doc comments:

```swift
/// One listenable audio episode, streamed from the server or bundled with the app.
```
```swift
    /// Audio file name including its extension, e.g. "test.m4a". Flat: it is
    /// the path under the server's base URL and the name of the bundled or
    /// downloaded copy.
    public let file: String
```
```swift
    /// File name of the karaoke transcript, if the episode has one. Same rules
    /// as `file`.
    public let transcript: String?
```
(Replace the existing comments on the struct, `file` and `transcript`; keep the properties and `init` unchanged.)

- [ ] **Step 4: Run the tests to verify they pass**

Run: `cd ../packages/BibleFeedKit && swift test 2>&1 | tail -8`
Expected: all tests PASS, including the 9 new ones.

- [ ] **Step 5: Commit**

```bash
/usr/bin/git add ../packages/BibleFeedKit
/usr/bin/git commit -m "Add the episode source resolver and catalog fallback

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Remote-aware library, store and player

After this task the app still plays the bundled test episode (base URL is nil), but all lookups go through the new code and the transcript loads asynchronously.

**Files:**
- Create: `BibleApp/Audio/AudioConfig.swift`
- Create: `BibleApp/Audio/EpisodeStore.swift`
- Modify (rewrite): `BibleApp/Audio/EpisodeLibrary.swift`
- Modify: `BibleApp/Audio/AudioPlayer.swift`
- Modify: `BibleApp/Views/ListenView.swift`

**Interfaces:**
- Consumes: `EpisodeSource.resolve(path:base:downloaded:bundled:)`, `EpisodeSource.isRemote`, `EpisodeCatalog.firstValid(_:)` (Task 1).
- Produces:
  - `AudioConfig.baseURL: URL?`, `AudioConfig.downloadsDirectory: URL`, `AudioConfig.cacheDirectory: URL`.
  - `EpisodeStore.audioSource(for: Episode, bundle: Bundle = .main) -> EpisodeSource?`
  - `EpisodeStore.downloadedURL(for: Episode) -> URL?`
  - `EpisodeStore.transcript(for: Episode, bundle: Bundle = .main) async -> Transcript?`
  - `EpisodeStore.fetch(_ url: URL) async -> Data?` (nil unless HTTP 200)
  - `EpisodeLibrary.shared` (`@Observable`): `episodes: [Episode]`, `refresh() async`.

- [ ] **Step 1: Create `AudioConfig`**

`BibleApp/Audio/AudioConfig.swift`:

```swift
import Foundation

/// Where remote audio lives and where this device keeps it.
nonisolated enum AudioConfig {
    /// The R2 bucket's public URL, e.g. `https://pub-xxxx.r2.dev`. Nil until
    /// the bucket exists (docs/audio-hosting.md); the app then plays only the
    /// episodes bundled with it.
    static let baseURL: URL? = nil

    /// Episodes the user downloaded. Kept out of backups, and unlike Caches
    /// iOS never purges it.
    static var downloadsDirectory: URL {
        directory(.applicationSupportDirectory, "Episodes", excludeFromBackup: true)
    }

    /// Copies that can be fetched again (the episode list, transcripts); iOS
    /// may purge it.
    static var cacheDirectory: URL {
        directory(.cachesDirectory, "Audio", excludeFromBackup: false)
    }

    private static func directory(_ base: FileManager.SearchPathDirectory, _ name: String,
                                  excludeFromBackup: Bool) -> URL {
        let manager = FileManager.default
        var url = manager.urls(for: base, in: .userDomainMask)[0]
            .appending(path: name, directoryHint: .isDirectory)
        try? manager.createDirectory(at: url, withIntermediateDirectories: true)
        if excludeFromBackup {
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? url.setResourceValues(values)
        }
        return url
    }
}
```

- [ ] **Step 2: Create `EpisodeStore`**

`BibleApp/Audio/EpisodeStore.swift`:

```swift
import Foundation
import BibleFeedKit

/// Finds the audio and transcript for an episode: a download, a copy bundled
/// in the app, or the server.
enum EpisodeStore {
    static func audioSource(for episode: Episode, bundle: Bundle = .main) -> EpisodeSource? {
        EpisodeSource.resolve(path: episode.file,
                              base: AudioConfig.baseURL,
                              downloaded: downloadedURL(for: episode),
                              bundled: bundledURL(for: episode.file, in: bundle))
    }

    /// The downloaded audio file, if the user downloaded this episode.
    static func downloadedURL(for episode: Episode) -> URL? {
        existing(AudioConfig.downloadsDirectory.appending(path: episode.file))
    }

    /// The episode's karaoke transcript, if it has one and it can be read.
    /// A transcript fetched from the server is kept in the cache, so the next
    /// play (and any offline play) needs no network.
    static func transcript(for episode: Episode, bundle: Bundle = .main) async -> Transcript? {
        guard let path = episode.transcript else { return nil }
        let cached = AudioConfig.cacheDirectory.appending(path: path)
        let source = EpisodeSource.resolve(path: path,
                                           base: AudioConfig.baseURL,
                                           downloaded: existing(cached),
                                           bundled: bundledURL(for: path, in: bundle))
        switch source {
        case .local(let url):
            return try? Transcript.decode(Data(contentsOf: url))
        case .remote(let url):
            guard let data = await fetch(url),
                  let transcript = try? Transcript.decode(data) else { return nil }
            try? data.write(to: cached, options: .atomic)
            return transcript
        case nil:
            return nil
        }
    }

    /// The body at `url`, or nil unless the server answered 200. Always asks
    /// the server, so a fresh episode list is never hidden by the URL cache.
    static func fetch(_ url: URL) async -> Data? {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    private static func bundledURL(for file: String, in bundle: Bundle) -> URL? {
        bundle.url(forResource: (file as NSString).deletingPathExtension,
                   withExtension: (file as NSString).pathExtension)
    }

    private static func existing(_ url: URL) -> URL? {
        FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
```

- [ ] **Step 3: Rewrite `EpisodeLibrary`**

Replace the whole of `BibleApp/Audio/EpisodeLibrary.swift`:

```swift
import Foundation
import BibleFeedKit

/// The episode list. It shows what is on hand at once — the last list fetched
/// from the server, else the bundled one — then `refresh()` replaces it with
/// the server's.
@Observable
final class EpisodeLibrary {
    static let shared = EpisodeLibrary()

    private(set) var episodes: [Episode]

    private static var cacheURL: URL {
        AudioConfig.cacheDirectory.appending(path: "episodes.json")
    }

    init(bundle: Bundle = .main) {
        let cached = try? Data(contentsOf: Self.cacheURL)
        let bundled = bundle.url(forResource: "episodes", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
        episodes = EpisodeCatalog.firstValid([cached, bundled])
    }

    /// Fetches the list from the server and keeps it. A failed, broken or
    /// empty answer leaves the current list alone.
    func refresh() async {
        guard let base = AudioConfig.baseURL,
              let data = await EpisodeStore.fetch(base.appending(path: "episodes.json")) else { return }
        let fetched = EpisodeCatalog.firstValid([data])
        guard !fetched.isEmpty else { return }
        try? data.write(to: Self.cacheURL, options: .atomic)
        episodes = fetched
    }
}
```

- [ ] **Step 4: Update `AudioPlayer`**

In `BibleApp/Audio/AudioPlayer.swift`:

(a) Add stored properties. After `private(set) var hasTranscript = false` add nothing; after the line `@ObservationIgnored private var transcript: Transcript?` add:

```swift
    @ObservationIgnored private var transcriptTask: Task<Void, Never>?
    @ObservationIgnored private var isStreaming = false
```

(b) In `play(_:)` replace

```swift
        guard let url = EpisodeLibrary.fileURL(for: episode) else {
            alertMessage = "Couldn't play this episode."
            return
        }
        saveProgress()
        let item = AVPlayerItem(url: url)
```
with
```swift
        guard let source = EpisodeStore.audioSource(for: episode) else {
            alertMessage = "Couldn't play this episode."
            return
        }
        saveProgress()
        isStreaming = source.isRemote
        let item = AVPlayerItem(url: source.url)
```

(c) In `play(_:)` replace
```swift
        transcript = EpisodeLibrary.transcript(for: episode)
        hasTranscript = transcript != nil
```
with
```swift
        transcript = nil
        hasTranscript = false
```
and replace
```swift
        currentLine = transcript?.line(at: start)?.text
        if start > 0 {
            player.seek(to: CMTime(seconds: start, preferredTimescale: 600))
        }
        if transcript == nil {
            lyrics.end()
        }
        resume()
```
with
```swift
        currentLine = nil
        if start > 0 {
            player.seek(to: CMTime(seconds: start, preferredTimescale: 600))
        }
        lyrics.end()
        loadTranscript(for: episode)
        resume()
```

(d) Add this method in the `// MARK: - Playback events` section, before `tick(_:)`:

```swift
    /// Loads the transcript without holding up the audio, then starts the
    /// karaoke if the same episode is still loaded.
    private func loadTranscript(for episode: Episode) {
        transcriptTask?.cancel()
        transcriptTask = Task { [weak self] in
            let loaded = await EpisodeStore.transcript(for: episode)
            guard let self, !Task.isCancelled, current?.id == episode.id, let loaded else { return }
            transcript = loaded
            hasTranscript = true
            currentLine = loaded.line(at: elapsed)?.text
            if isPlaying {
                startOrUpdateLyrics()
            }
        }
    }
```

(e) In `fail()` replace `alertMessage = "Couldn't play this episode."` with
```swift
        alertMessage = isStreaming
            ? "Couldn't play this episode. Check your internet connection."
            : "Couldn't play this episode."
```

- [ ] **Step 5: Update `ListenView`**

In `BibleApp/Views/ListenView.swift` replace
```swift
    private let episodes = EpisodeLibrary.bundled.episodes
    private let audio = AudioPlayer.shared
```
with
```swift
    private let library = EpisodeLibrary.shared
    private let audio = AudioPlayer.shared
```
and add below `private let progress = PlaybackProgressStore()`:
```swift
    private var episodes: [Episode] { library.episodes }
```
Then change the end of `body`:
```swift
            .navigationTitle("Listen")
        }
    }
```
to
```swift
            .navigationTitle("Listen")
            .refreshable { await library.refresh() }
        }
        .task { await library.refresh() }
    }
```
Also change the doc comment `/// The Listen tab: bundled episodes and how far each has been heard.` to `/// The Listen tab: the episodes and how far each has been heard.`

- [ ] **Step 6: Build**

Run the app build command from Global Constraints. Expected: `BUILD SUCCEEDED`. If Swift 6 isolation errors appear in the new files, fix them with `nonisolated` on the offending declaration, not by weakening the logic.

- [ ] **Step 7: Manual check on the Simulator**

Build, install and launch on the booted iPhone 17 Pro (`mcp__Claude_Code_iOS_Simulator__control` `launch`; taps need `duration: 0.15`). Expected: Listen tab lists "Test Episode"; tapping it plays; the karaoke line appears in the player within a moment. This proves the bundled path and async transcript still work with `baseURL == nil`.

- [ ] **Step 8: Commit**

```bash
/usr/bin/git add BibleApp/Audio BibleApp/Views/ListenView.swift
/usr/bin/git commit -m "Resolve episode audio and transcripts through a store that can stream

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Downloads for offline listening

**Files:**
- Create: `BibleApp/Audio/DownloadManager.swift`
- Modify: `BibleApp/Views/ListenView.swift`

**Interfaces:**
- Consumes: `AudioConfig.baseURL`, `AudioConfig.downloadsDirectory`, `EpisodeStore.transcript(for:)`, `EpisodeStore.audioSource(for:)` (play picks up downloaded files automatically).
- Produces: `DownloadManager.shared` (`@Observable`) with `downloaded: Set<String>` and `progress: [String: Double]` (both keyed by `Episode.file`), `alertMessage: String?`, `download(_:)`, `cancel(_:)`, `delete(_:)`.

- [ ] **Step 1: Create `DownloadManager`**

`BibleApp/Audio/DownloadManager.swift`:

```swift
import Foundation
import BibleFeedKit

/// Downloads episodes for offline listening. A download is the audio file in
/// `AudioConfig.downloadsDirectory`, named as in the catalog, and an episode
/// is downloaded exactly when that file exists. Everything is keyed by
/// `Episode.file`.
///
/// It uses a background session, so a download goes on when the app is left.
/// A download that finishes while the app is not running is saved the next
/// time the app starts.
@Observable
final class DownloadManager: NSObject {
    static let shared = DownloadManager()

    /// Fraction done (0...1) of each running download.
    private(set) var progress: [String: Double] = [:]
    /// Files in the downloads directory.
    private(set) var downloaded: Set<String>
    var alertMessage: String?

    @ObservationIgnored private var session: URLSession!

    private override init() {
        let names = (try? FileManager.default.contentsOfDirectory(
            atPath: AudioConfig.downloadsDirectory.path)) ?? []
        downloaded = Set(names)
        super.init()
        let configuration = URLSessionConfiguration.background(withIdentifier: "com.trailbyte.bible.downloads")
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        // Show the downloads that were running when the app last quit.
        session.getAllTasks { tasks in
            let files = tasks.compactMap(\.taskDescription)
            Task { @MainActor in
                for file in files where DownloadManager.shared.progress[file] == nil {
                    DownloadManager.shared.progress[file] = 0
                }
            }
        }
    }

    func download(_ episode: Episode) {
        guard let base = AudioConfig.baseURL,
              progress[episode.file] == nil,
              !downloaded.contains(episode.file) else { return }
        let task = session.downloadTask(with: base.appending(path: episode.file))
        task.taskDescription = episode.file
        progress[episode.file] = 0
        task.resume()
        // Fetch the karaoke transcript now so it works offline too.
        Task { _ = await EpisodeStore.transcript(for: episode) }
    }

    func cancel(_ episode: Episode) {
        let file = episode.file
        progress[file] = nil
        session.getAllTasks { tasks in
            tasks.filter { $0.taskDescription == file }.forEach { $0.cancel() }
        }
    }

    func delete(_ episode: Episode) {
        try? FileManager.default.removeItem(at: AudioConfig.downloadsDirectory.appending(path: episode.file))
        downloaded.remove(episode.file)
    }

    private func finish(_ file: String, saved: Bool, reportFailure: Bool = true) {
        progress[file] = nil
        if saved {
            downloaded.insert(file)
        } else if reportFailure {
            alertMessage = "Couldn't download this episode."
        }
    }
}

extension DownloadManager: URLSessionDownloadDelegate {
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didFinishDownloadingTo location: URL) {
        guard let file = downloadTask.taskDescription else { return }
        // The temporary file is deleted when this method returns, so it is
        // moved here, not on the main actor.
        var saved = false
        if (downloadTask.response as? HTTPURLResponse)?.statusCode == 200 {
            let destination = AudioConfig.downloadsDirectory.appending(path: file)
            try? FileManager.default.removeItem(at: destination)
            saved = (try? FileManager.default.moveItem(at: location, to: destination)) != nil
        }
        Task { @MainActor in DownloadManager.shared.finish(file, saved: saved) }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                                totalBytesExpectedToWrite: Int64) {
        guard let file = downloadTask.taskDescription, totalBytesExpectedToWrite > 0 else { return }
        let fraction = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        Task { @MainActor in
            // Not after a cancel or finish, which cleared the entry.
            if DownloadManager.shared.progress[file] != nil {
                DownloadManager.shared.progress[file] = fraction
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
                                didCompleteWithError error: (any Error)?) {
        guard let error, let file = task.taskDescription else { return }
        let cancelled = (error as? URLError)?.code == .cancelled
        Task { @MainActor in
            DownloadManager.shared.finish(file, saved: false, reportFailure: !cancelled)
        }
    }
}
```

- [ ] **Step 2: Add the download control to `ListenView`**

In `BibleApp/Views/ListenView.swift`:

(a) Add below `private let progress = PlaybackProgressStore()`:
```swift
    private let downloads = DownloadManager.shared
```

(b) Replace the `List(episodes) { episode in … }` block
```swift
                    List(episodes) { episode in
                        Button {
                            audio.play(episode)
                            onOpenPlayer()
                        } label: {
                            EpisodeRow(episode: episode,
                                       position: position(of: episode),
                                       isCurrent: audio.current?.id == episode.id)
                        }
                        .buttonStyle(.plain)
                    }
```
with
```swift
                    List(episodes) { episode in
                        HStack(spacing: 4) {
                            Button {
                                audio.play(episode)
                                onOpenPlayer()
                            } label: {
                                EpisodeRow(episode: episode,
                                           position: position(of: episode),
                                           isCurrent: audio.current?.id == episode.id)
                            }
                            .buttonStyle(.plain)
                            DownloadButton(episode: episode)
                        }
                    }
```

(c) Add an alert to the `NavigationStack`, directly after `.refreshable { await library.refresh() }`:
```swift
            .alert("Download", isPresented: Binding(get: { downloads.alertMessage != nil },
                                                    set: { if !$0 { downloads.alertMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(downloads.alertMessage ?? "")
            }
```

(d) Append at the end of the file:
```swift
/// Download, progress ring or "downloaded" mark for one episode. Hidden while
/// there is no server to download from.
private struct DownloadButton: View {
    let episode: Episode
    private let downloads = DownloadManager.shared
    @State private var confirmingRemoval = false

    var body: some View {
        if AudioConfig.baseURL != nil {
            control
                .buttonStyle(.plain)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
    }

    @ViewBuilder
    private var control: some View {
        if downloads.downloaded.contains(episode.file) {
            Button { confirmingRemoval = true } label: {
                Image(systemName: "arrow.down.circle.fill")
            }
            .accessibilityLabel("Downloaded. Remove download")
            .confirmationDialog("Remove this download?", isPresented: $confirmingRemoval,
                                titleVisibility: .visible) {
                Button("Remove Download", role: .destructive) { downloads.delete(episode) }
            }
        } else if let fraction = downloads.progress[episode.file] {
            Button { downloads.cancel(episode) } label: {
                ZStack {
                    ProgressView(value: fraction)
                        .progressViewStyle(.circular)
                    Image(systemName: "stop.fill")
                        .font(.system(size: 8))
                }
                .frame(width: 24, height: 24)
            }
            .accessibilityLabel("Cancel download")
        } else {
            Button { downloads.download(episode) } label: {
                Image(systemName: "arrow.down.circle")
            }
            .accessibilityLabel("Download")
        }
    }
}
```

- [ ] **Step 3: Build**

Run the app build command. Expected: `BUILD SUCCEEDED`. Fix any isolation errors with `nonisolated` as in Task 2.

- [ ] **Step 4: Commit**

The download button is hidden until a base URL exists, so it is exercised in Task 5, after the bucket is set up.

```bash
/usr/bin/git add BibleApp/Audio/DownloadManager.swift BibleApp/Views/ListenView.swift
/usr/bin/git commit -m "Download episodes for offline listening

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Buffering indicator

**Files:**
- Modify: `BibleApp/Audio/AudioPlayer.swift`
- Modify: `BibleApp/Views/PlayerView.swift`
- Modify: `BibleApp/Views/MiniPlayerView.swift`

**Interfaces:**
- Produces: `AudioPlayer.isBuffering: Bool` — true while the player waits for data. Views show a spinner when `audio.isPlaying && audio.isBuffering`.

- [ ] **Step 1: Observe the player's time-control status**

In `BibleApp/Audio/AudioPlayer.swift`, add next to `private(set) var hasTranscript = false`:
```swift
    /// True while the player is waiting for data to play.
    private(set) var isBuffering = false
```
Add next to `@ObservationIgnored private var statusObservation: NSKeyValueObservation?`:
```swift
    @ObservationIgnored private var timeControlObservation: NSKeyValueObservation?
```
At the end of `private init()`, after the `addPeriodicTimeObserver` call, add:
```swift
        timeControlObservation = player.observe(\.timeControlStatus, options: [.new]) { player, _ in
            let waiting = player.timeControlStatus == .waitingToPlayAtSpecifiedRate
            Task { @MainActor in AudioPlayer.shared.isBuffering = waiting }
        }
```

- [ ] **Step 2: Show it in the player**

In `BibleApp/Views/PlayerView.swift`, replace
```swift
            Button {
                audio.togglePlayPause()
            } label: {
                Image(systemName: audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 68))
            }
```
with
```swift
            Button {
                audio.togglePlayPause()
            } label: {
                if audio.isPlaying && audio.isBuffering {
                    ProgressView()
                        .controlSize(.large)
                        .frame(width: 68, height: 68)
                } else {
                    Image(systemName: audio.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 68))
                }
            }
```

In `BibleApp/Views/MiniPlayerView.swift`, replace
```swift
                Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
```
with
```swift
                Group {
                    if audio.isPlaying && audio.isBuffering {
                        ProgressView()
                    } else {
                        Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
```

- [ ] **Step 4: Build and commit**

Run the app build command. Expected: `BUILD SUCCEEDED`.

```bash
/usr/bin/git add BibleApp/Audio/AudioPlayer.swift BibleApp/Views/PlayerView.swift BibleApp/Views/MiniPlayerView.swift
/usr/bin/git commit -m "Show a spinner while the player waits for data

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Host on R2, point the app at it, verify end to end

This task needs the user's Cloudflare login, so stop and ask the user to run the Cloudflare commands themselves (interactive login) and to give you the bucket's public URL.

**Files:**
- Create: `docs/audio-hosting.md`
- Modify: `BibleApp/Audio/AudioConfig.swift` (`baseURL`)
- Modify: `docs/superpowers/specs/2026-10-01-remote-audio-design.md` (record the two deviations)

**Interfaces:**
- Consumes: everything from Tasks 1–4.

- [ ] **Step 1: Write the hosting guide**

Create `docs/audio-hosting.md` with exactly this content:

````markdown
# Hosting audio on Cloudflare R2

The app streams episodes from a public R2 bucket. Layout:

```
episodes.json
<id>.m4a
<id>.transcript.json
```

File names are flat and are used as-is by the app; never reuse a name for
different content (the app caches transcripts by name), publish a new name.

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

Optional karaoke transcript (writes `my-episode.transcript.json`):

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
````

(Make sure `../tools/transcribe_audio.py` usage matches its real CLI: run `../tools/transcribe_audio.py --help` and correct the command in the guide if the arguments differ.)

- [ ] **Step 2: Ask the user to create the bucket and share the URL**

Tell the user to follow "One-time setup" steps 1–2 in `docs/audio-hosting.md` and send you the `https://pub-….r2.dev` URL. Do not guess a URL.

- [ ] **Step 3: Upload the test episode**

With the user's `wrangler login` done, from the project dir upload `BibleApp/Resources/audio/test.m4a`, `test.transcript.json` and a `episodes.json` equal to the bundled one (as in the guide's commands, bucket name as the user chose). Verify:

```bash
curl -sI <base URL>/test.m4a | head -1
curl -s <base URL>/episodes.json
```
Expected: `HTTP/2 200` and the JSON.

- [ ] **Step 4: Point the app at the bucket**

In `BibleApp/Audio/AudioConfig.swift` change
```swift
    static let baseURL: URL? = nil
```
to the user's URL, e.g.
```swift
    static let baseURL: URL? = URL(string: "https://pub-0123456789abcdef.r2.dev")
```
(using the real value) and update its doc comment to drop "Nil until the bucket exists".

- [ ] **Step 5: Verify on the Simulator**

Because `test.m4a` is also bundled, the app would play the bundled copy. To prove streaming, temporarily upload a second episode `stream-test` (copy of `test.m4a` under a new name, added to the uploaded `episodes.json`, not bundled). Build and launch, then check:

1. Listen tab shows both episodes after a moment; "Stream Test" plays (spinner may flash), the scrubber advances, the karaoke line shows.
2. Tap its download arrow: a progress ring runs, then the filled "downloaded" icon. Confirm the file exists:
   `xcrun simctl get_app_container booted com.trailbyte.bible data` then `ls <path>/Library/Application\ Support/Episodes`.
3. Turn the Mac's Wi-Fi off, force-quit and relaunch the app: the list still shows both episodes (cached catalog), the downloaded one plays with its karaoke, and the non-downloaded one fails with "Couldn't play this episode. Check your internet connection."
4. Turn Wi-Fi back on. Tap the downloaded icon → "Remove Download" removes it (arrow outline returns).

Report which checks passed. Real-device checks (Lock Screen, background download) stay with the user.

- [ ] **Step 6: Update the spec**

In `docs/superpowers/specs/2026-10-01-remote-audio-design.md`: under "Components → `DownloadManager`" and `EpisodeStore`, say downloads live in Application Support (excluded from backup), the catalog and transcript caches in Caches; and in "Testing" replace "App tests: `DownloadManager` lifecycle …" with "`DownloadManager` has no unit tests (the app has no test target); it is checked manually."

- [ ] **Step 7: Commit**

```bash
/usr/bin/git add docs/audio-hosting.md docs/superpowers/specs/2026-10-01-remote-audio-design.md BibleApp/Audio/AudioConfig.swift
/usr/bin/git commit -m "Point the app at the R2 bucket and document audio hosting

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```
