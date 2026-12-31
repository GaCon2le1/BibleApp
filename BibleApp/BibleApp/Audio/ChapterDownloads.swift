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

    private init() {}

    func configure(_ catalog: ScriptureLibrary) {
        guard library == nil else { return }
        library = catalog
        let fm = FileManager.default
        #if DEBUG
        let fresh = BibleAppApp.isRunningUITests && !ProcessInfo.processInfo.arguments.contains("-ribbonKeepTestAudio")
        if fresh {
            Self.preferences?.removeObject(forKey: pendingKey)
            Self.preferences?.removeObject(forKey: "kjv.queue")
        }
        #endif
        for folder in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [] {
            let id = folder.lastPathComponent
            if id.hasPrefix(".partial-") { try? fm.removeItem(at: folder); continue }
            guard valid(id) else { continue }
            #if DEBUG
            if fresh { try? fm.removeItem(at: folder); continue }
            #endif
            if let bytes = Self.size(folder) { saved[id] = bytes }
            else { try? fm.removeItem(at: folder) }
        }
        if let ids = Self.preferences?.stringArray(forKey: pendingKey) { download(ids) }
    }

    private func valid(_ id: String) -> Bool {
        guard let verse = library?.verse(id, translation: .kjv) else { return false }
        return verse.id == id && verse.number == 1 && verse.translation == .kjv
    }

    private static func size(_ folder: URL) -> Int64? {
        var bytes: Int64 = 0
        for name in ["chapter.mp3", "chapter.verses.json"] {
            guard let count = try? folder.appending(component: name).resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  count > 0 else { return nil }
            bytes += Int64(count)
        }
        return bytes
    }

    func source(_ chapter: ChapterRecording) -> URL {
        let id = chapter.firstVerseID
        let folder = root.appending(component: id)
        guard let bytes = saved[id] else { return chapter.url }
        guard Self.size(folder) == bytes else {
            invalidate(id)
            return chapter.url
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

    func invalidate(_ id: String) {
        guard saved.removeValue(forKey: id) != nil else { return }
        try? FileManager.default.removeItem(at: root.appending(component: id))
        failures[id] = "Incomplete recording. Download again."
    }

    private func pump() {
        Self.preferences?.set(pending, forKey: pendingKey)
        guard let library else { return }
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
                    try await Self.stage(source: source, book: first.book, chapter: first.chapter,
                                         count: count, staging: staging, observer: observer)
                    try Task.checkCancellation()
                    guard let bytes = Self.size(staging) else { throw URLError(.cannotDecodeContentData) }
                    let target = root.appending(component: id)
                    try FileManager.default.moveItem(at: staging, to: target)
                    saved[id] = bytes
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
                                          staging: URL, observer: ChapterProgress) async throws {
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
