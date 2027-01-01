import Foundation
import BibleFeedKit

/// Where remote audio lives and where this device keeps it.
nonisolated enum AudioConfig {
    /// The R2 bucket's public URL, e.g. `https://pub-xxxx.r2.dev`. Nil until
    /// the bucket exists (docs/audio-hosting.md); the app then plays only the
    /// episodes bundled with it.
    static let baseURL: URL? = nil

    // The chapter API is separate from the guided reflection catalog.
    static let kjvURL = URL(string: "https://ribbon-bible-audio.viet6990072.workers.dev/v1/kjv/")!

    /// Episodes the user downloaded. Kept out of backups, and unlike Caches
    /// iOS never purges it.
    static var downloadsDirectory: URL {
        directory(.applicationSupportDirectory, "Episodes", excludeFromBackup: true)
    }

    static func chapterDirectory(test: Bool) -> URL {
        directory(.applicationSupportDirectory, test ? "KJV-Test" : "KJV", excludeFromBackup: true)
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

/// The offline scripture index uses the same book IDs as the Worker.
/// One MP3 covers a whole chapter. The offsets are specific to this recording.
struct ChapterRecording: Equatable {
    let book: String
    let chapter: Int
    let title: String

    init?(_ verse: ScriptureVerse) {
        guard verse.translation == .kjv, verse.chapter > 0 else { return nil }
        book = verse.book
        chapter = verse.chapter
        title = verse.chapterTitle
    }

    var id: String { "kjv.\(book).\(chapter)" }

    var firstVerseID: String { "\(book).\(chapter).1" }

    func fetchTimeline(for source: URL) async throws -> VerseTimeline {
        let endpoint = source.deletingPathExtension().appendingPathExtension("verses.json")
        let data: Data
        if source.isFileURL {
            data = try await Task.detached { try Data(contentsOf: endpoint) }.value
        } else {
            let result = try await URLSession.shared.data(for: URLRequest(url: endpoint, timeoutInterval: 15))
            guard (result.1 as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            data = result.0
        }
        let timeline = try JSONDecoder().decode(VerseTimeline.self, from: data)
        guard timeline.book == book, timeline.chapter == chapter else { throw URLError(.cannotParseResponse) }
        return timeline
    }

    var url: URL {
        #if DEBUG
        if BibleAppApp.isRunningUITests && ProcessInfo.processInfo.arguments.contains("-ribbonMissingAudio") {
            return URL(filePath: "/unavailable/recording.mp3")
        }
        #endif
        return AudioConfig.kjvURL.appending(component: book).appending(component: "\(chapter).mp3")
    }
}
