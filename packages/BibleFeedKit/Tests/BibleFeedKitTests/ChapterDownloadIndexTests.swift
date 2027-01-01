import Foundation
import Testing
import BibleFeedKit

@Suite struct ChapterDownloadIndexTests {
    private func fixture(_ operation: (URL) throws -> Void) throws {
        let root = FileManager.default.temporaryDirectory.appending(component: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try operation(root)
    }

    @Test func temporaryPermissionFailureCanRecoverWithoutRedownloading() throws {
        try fixture { root in
            let fm = FileManager.default
            let chapter = root.appending(component: "PSA.23.1")
            try fm.createDirectory(at: chapter, withIntermediateDirectories: false)
            for name in ["chapter.mp3", "chapter.verses.json"] {
                try Data([1, 2]).write(to: chapter.appending(component: name))
            }
            try fm.setAttributes([.posixPermissions: 0o000], ofItemAtPath: chapter.path)
            defer { try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: chapter.path) }
            let blocked = try ChapterDownloadIndex.scan(root: root) { _ in true }
            #expect(blocked["PSA.23.1"] == .unavailable)
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: chapter.path)
            let restored = try ChapterDownloadIndex.scan(root: root) { _ in true }
            #expect(restored["PSA.23.1"] == .complete(4))
        }
    }

    @Test func keepsIncompleteAndUnreadableChapters() throws {
        try fixture { root in
            let fm = FileManager.default
            let chapter = root.appending(component: "PSA.23.1")
            try fm.createDirectory(at: chapter, withIntermediateDirectories: false)
            let audio = chapter.appending(component: "chapter.mp3")
            let timing = chapter.appending(component: "chapter.verses.json")
            try Data([1, 2, 3]).write(to: audio)
            #expect(ChapterDownloadIndex.status(at: chapter) == .incomplete)
            try Data().write(to: timing)
            #expect(ChapterDownloadIndex.status(at: chapter) == .incomplete)
            try fm.removeItem(at: timing)
            try fm.createSymbolicLink(at: timing, withDestinationURL: timing)
            let partial = root.appending(component: ".partial-" + UUID().uuidString)
            try fm.createDirectory(at: partial, withIntermediateDirectories: false)
            let result = try ChapterDownloadIndex.scan(root: root) { $0 == "PSA.23.1" }
            #expect(result["PSA.23.1"] != nil)
            #expect(try Data(contentsOf: audio) == Data([1, 2, 3]))
            #expect(!fm.fileExists(atPath: partial.path))
            #expect(throws: (any Error).self) { try ChapterDownloadIndex.scan(root: audio) { _ in true } }
        }
    }

    @Test func chapterCounts() throws {
        try fixture { root in
            var count = 0
            for total in [0, 100, 1189] {
                for n in count..<total {
                    let folder = root.appending(component: "test.\(n).1")
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
                    try Data([1, 2, 3]).write(to: folder.appending(component: "chapter.mp3"))
                    try Data([4]).write(to: folder.appending(component: "chapter.verses.json"))
                }
                count = total
                let start = ContinuousClock.now
                let rows = try ChapterDownloadIndex.scan(root: root) { $0.hasPrefix("test.") }
                print("Chapter index \(total) folders in \(start.duration(to: .now))")
                #expect(rows.count == total)
                #expect(rows.values.allSatisfy { $0 == .complete(4) })
            }
        }
    }
}
