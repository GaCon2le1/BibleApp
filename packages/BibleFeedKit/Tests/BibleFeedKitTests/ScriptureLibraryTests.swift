import Foundation
import Testing
@testable import BibleFeedKit

@Test func bundledScriptureSupportsOfflineReading() async throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../..").standardizedFileURL
    let library = try ScriptureLibrary { name in
        let directory = switch name {
        case "bible_books": "BibleApp/BibleApp/Resources/json"
        case "cpdv_verse_map": "data/curation"
        default: "data/source"
        }
        return try Data(contentsOf: root.appendingPathComponent("\(directory)/\(name).json"))
    }
    #expect(library.nextKJVChapter(book: "PSA", chapter: 23)?.id == "PSA.24.1")
    #expect(library.nextKJVChapter(book: "GEN", chapter: 50)?.id == "EXO.1.1")
    #expect(library.nextKJVChapter(book: "REV", chapter: 22) == nil)
    #expect(library.nextKJVChapter(book: "PSA", chapter: 151) == nil)
    let feedURL = root.appendingPathComponent("BibleApp/BibleApp/Resources/json/feed_index.json")
    let feed = try JSONDecoder().decode(FeedIndex.self, from: Data(contentsOf: feedURL))
    let offsetsURL = root.appendingPathComponent("workers/kjv-audio/verse-starts.json")
    let timestamps = try JSONDecoder().decode([String: [Int]].self, from: Data(contentsOf: offsetsURL))
    for edition in Translation.allCases {
        #expect(feed.verses.allSatisfy { entry in
            guard let verse = library.verse(entry.id, translation: edition) else { return false }
            return verse.id == entry.id && verse.translation == edition && !verse.text.isEmpty
        })
        let books = library.books(for: edition)
        #expect(books.count == (edition == .cpdv ? 73 : 66))
        for book in books {
            for number in 1...book.chapters {
                let chapter = library.chapter(book: book.id, number: number, translation: edition)
                let summary = library.chapterSummary(book: book.id, number: number, translation: edition)
                #expect(summary?.first == chapter.first)
                #expect(summary?.count == chapter.count)
                #expect(!chapter.isEmpty)
                if edition == .kjv {
                    let starts = try #require(timestamps["\(book.id).\(number)"])
                    #expect(starts.count == chapter.count)
                    #expect(zip(starts, starts.dropFirst()).allSatisfy(<))
                }
                #expect(chapter.allSatisfy { library.verse($0.id, translation: edition) == $0 })
            }
        }
    }
    let psalm = try #require(library.verse("PSA.23.2", translation: .bsb))
    #expect(psalm.text.contains("green pastures"))
    #expect(library.verse(psalm.id, translation: .cpdv)?.reference == "Psalm 22:2")
    #expect(library.verse("PSA.22.3", translation: .cpdv) == nil)
    #expect(library.verse("CPDV.PSA.22.3", translation: .cpdv)?.reference == "Psalm 22:3")
    #expect(library.verse("CPDV.TOB.1.1", translation: .kjv)?.translation == .cpdv)
    #expect(library.chapter(book: "PSA", number: 23, translation: .bsb).count == 6)
    #expect(library.verse("GEN.0.1", translation: .bsb) == nil)
    #expect(library.verse("GEN.1.-1", translation: .bsb) == nil)
    let results = await library.search(" GREEN Pastures ", translation: .bsb)
    #expect(results.contains(psalm))
}


@Test func partialLibraryLoadsOnlyRequestedFilesAndPreservesSnapshots() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("../../../..").standardizedFileURL
    var requests: [String] = []
    func read(_ name: String) throws -> Data {
        requests.append(name)
        let directory = switch name {
        case "bible_books": "BibleApp/BibleApp/Resources/json"
        case "cpdv_verse_map": "data/curation"
        default: "data/source"
        }
        return try Data(contentsOf: root.appendingPathComponent("\(directory)/\(name).json"))
    }
    let start = try ScriptureLibrary(loading: [.kjv], read: read)
    #expect(requests == ["bible_books", Translation.kjv.rawValue])
    let enriched = try start.adding(.cpdv, read: read).adding(.cpdv, read: read)
    #expect(requests.suffix(2) == ["cpdv_verse_map", Translation.cpdv.rawValue])
    #expect(requests.count == 4)
    #expect(!start.contains(.cpdv))
    #expect(enriched.books(for: .cpdv).count == 73)
    #expect(enriched.verse("PSA.23.1", translation: .cpdv)?.translation == .cpdv)
    #expect(enriched.verse("PSA.23.1", translation: .kjv) == start.verse("PSA.23.1", translation: .kjv))
    #expect(throws: CocoaError.self) {
        _ = try enriched.adding(.bsb) { _ in throw CocoaError(.fileNoSuchFile) }
    }
    #expect(!enriched.contains(.bsb))
}
