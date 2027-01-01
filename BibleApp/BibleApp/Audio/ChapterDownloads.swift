import AVFoundation
import BibleFeedKit
import Observation

/// A complete download is one directory. Only publish it once the recording
/// and the matching verse offsets have both been checked.
@Observable final class ChapterDownloads {
    static let shared = ChapterDownloads()
    static var preferences: UserDefaults? {
        BibleAppApp.isRunningUITests ? UserDefaults(suiteName: "Ribbon.KJV.AudioTests") : .standard
    }
    private let root = AudioConfig.chapterDirectory(test: BibleAppApp.isRunningUITests)
    private let pendingKey = "kjv.pendingDownloads"
    private(set) var saved: [String: Int64] = [:]
    private(set) var pending: [String] = []
    private(set) var progress: [String: Double] = [:]
    private(set) var failures: [String: String] = [:]
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var library: ScriptureLibrary?

    private(set) var scanning = false
    private(set) var scanFailed = false

    private init() {}

    func configure(_ catalog: ScriptureLibrary) {
        guard library == nil else { return }
        library = catalog
        let fresh = BibleAppApp.isRunningUITests && !ProcessInfo.processInfo.arguments.contains("-ribbonKeepTestAudio")
        if fresh {
            Self.preferences?.removeObject(forKey: pendingKey)
            Self.preferences?.removeObject(forKey: "kjv.queue")
        }
        scanning = true
        download(Self.preferences?.stringArray(forKey: pendingKey) ?? [])
        scan(catalog, fresh: fresh)
    }

    func retryScan() {
        guard let library, scanFailed, !scanning else { return }
        scanning = true
        scan(library, fresh: false)
    }

    private func scan(_ catalog: ScriptureLibrary, fresh: Bool) {
        let root = root
        let task = Task.detached(priority: .utility) {
            let index = try ChapterDownloadIndex.scan(root: root) { id in
                guard let first = catalog.verse(id, translation: .kjv),
                      first.id == id, first.number == 1, first.translation == .kjv else { return false }
                if fresh {
                    try? FileManager.default.removeItem(at: root.appending(component: id))
                    return false
                }
                return true
            }
            var complete: [String: Int64] = [:]
            var issues: [String: String] = [:]
            var unavailable: Set<String> = []
            for (id, status) in index {
                switch status {
                case .complete(let bytes): complete[id] = bytes
                case .incomplete: issues[id] = "Incomplete recording. Download again."
                case .unavailable:
                    unavailable.insert(id)
                    issues[id] = "Couldn’t read this download. Try again later."
                }
            }
            return (complete, issues, unavailable)
        }
        Task {
            do {
                let (complete, issues, unavailable) = try await task.value
                saved = complete
                failures = issues
                pending.removeAll { unavailable.contains($0) || complete[$0] != nil }
                scanFailed = false
            } catch {
                scanFailed = true
            }
            scanning = false
            pump()
        }
    }

    private func valid(_ id: String) -> Bool {
        guard let verse = library?.verse(id, translation: .kjv) else { return false }
        return verse.id == id && verse.number == 1 && verse.translation == .kjv
    }

    func source(_ chapter: ChapterRecording) -> URL {
        let id = chapter.firstVerseID
        let folder = root.appending(component: id)
        // A widget can start playback before the initial index has arrived.
        if saved[id] == nil {
            guard scanning || scanFailed,
                  case .complete = ChapterDownloadIndex.status(at: folder) else { return chapter.url }
        }
        return folder.appending(component: "chapter.mp3")
    }

    func download(_ ids: [String]) {
        var seen = Set(pending)
        for id in ids where saved[id] == nil && seen.insert(id).inserted && valid(id) {
            failures[id] = nil
            pending.append(id)
        }
        pump()
    }

    func cancel(_ ids: [String]) {
        let removing = Set(ids)
        for id in removing {
            tasks.removeValue(forKey: id)?.cancel()
            failures[id] = nil
            progress[id] = nil
        }
        pending.removeAll { removing.contains($0) }
        pump()
    }

    func delete(_ id: String) {
        guard saved[id] != nil else { return }
        if AudioPlayer.shared.localChapterID == id {
            failures[id] = "Close the player before removing this download."
            return
        }
        do {
            try FileManager.default.removeItem(at: root.appending(component: id))
            saved[id] = nil
            failures[id] = nil
        } catch {
            failures[id] = "Couldn’t remove this download."
        }
    }

    func playbackFailed(_ id: String) {
        // An AVPlayer failure can be transient. Keep the original files until
        // the user deletes them or a validated replacement is ready.
        saved[id] = nil
        failures[id] = "Couldn’t play this download. Try again or download a new copy."
    }

    private func pump() {
        Self.preferences?.set(pending, forKey: pendingKey)
        guard let library, !scanning, !scanFailed else { return }
        for id in pending where tasks[id] == nil {
            guard tasks.count < 2 else { break }
            guard let first = library.verse(id, translation: .kjv), let recording = ChapterRecording(first) else { continue }
            let count = library.chapter(book: first.book, number: first.chapter, translation: .kjv).count
            let staging = root.appending(component: ".partial-" + UUID().uuidString)
            let source = recording.url
            progress[id] = 0
            tasks[id] = Task {
                defer { try? FileManager.default.removeItem(at: staging) }
                do {
                    try Task.checkCancellation()
                    let observer = ChapterProgress { [self] fraction in
                        Task { @MainActor in
                            guard self.progress[id] != nil else { return }
                            self.progress[id] = fraction
                        }
                    }
                    let bytes = try await Self.stage(source: source, book: first.book, chapter: first.chapter,
                                                     count: count, staging: staging, observer: observer)
                    try Task.checkCancellation()
                    let target = root.appending(component: id)
                    if FileManager.default.fileExists(atPath: target.path) {
                        guard AudioPlayer.shared.localChapterID != id else { throw CocoaError(.fileWriteFileExists) }
                        _ = try FileManager.default.replaceItemAt(target, withItemAt: staging)
                    } else {
                        try FileManager.default.moveItem(at: staging, to: target)
                    }
                    failures[id] = nil
                    saved[id] = bytes
                    Track.downloadCompleted.record()
                } catch {
                    guard !Task.isCancelled else { return }
                    failures[id] = (error as? CocoaError)?.code == .fileWriteOutOfSpace
                        ? "Storage full. Free some space and try again." : "Couldn’t download. Tap to retry."
                }
                tasks[id] = nil
                progress[id] = nil
                pending.removeAll { $0 == id }
                pump()
            }
        }
    }

    nonisolated private static func stage(source: URL, book: String, chapter: Int, count: Int,
                                          staging: URL, observer: ChapterProgress) async throws -> Int64 {
        let fm = FileManager.default
        try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        let endpoint = source.deletingPathExtension().appendingPathExtension("verses.json")
        let (data, info) = try await URLSession.shared.data(for: URLRequest(url: endpoint, timeoutInterval: 25))
        guard (info as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let timeline = try JSONDecoder().decode(VerseTimeline.self, from: data)
        guard timeline.book == book, timeline.chapter == chapter, timeline.startsMs.count == count else {
            throw URLError(.cannotDecodeContentData)
        }
        try Task.checkCancellation()
        let (file, response) = try await URLSession.shared.download(for: URLRequest(url: source, timeoutInterval: 60),
                                                                   delegate: observer)
        defer { try? fm.removeItem(at: file) }
        let bytes = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard (response as? HTTPURLResponse)?.statusCode == 200, bytes > 0,
              response.expectedContentLength < 0 || response.expectedContentLength == Int64(bytes)
        else { throw URLError(.badServerResponse) }
        let audio = staging.appending(component: "chapter.mp3")
        try fm.moveItem(at: file, to: audio)
        let asset = AVURLAsset(url: audio)
        let duration = try await asset.load(.duration)
        guard try await asset.load(.isPlayable),
              timeline.interval(for: 1, count: count, duration: duration.seconds) != nil else {
            throw URLError(.cannotDecodeContentData)
        }
        try data.write(to: staging.appending(component: "chapter.verses.json"), options: .atomic)
        guard case .complete(let size) = ChapterDownloadIndex.status(at: staging) else {
            throw URLError(.cannotDecodeContentData)
        }
        return size
    }
}

nonisolated private final class ChapterProgress: NSObject, URLSessionDownloadDelegate {
    let update: @Sendable (Double) -> Void
    init(_ update: @escaping @Sendable (Double) -> Void) { self.update = update }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {}

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let total = Double(totalBytesExpectedToWrite)
        let fraction = Double(totalBytesWritten) / total
        if Int(fraction * 20) > Int(Double(totalBytesWritten - bytesWritten) / total * 20) { update(fraction) }
    }
}
