import Foundation

public struct ScriptureBook: Decodable, Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let testament: String
    public let group: String
    public var chapters: Int
    public let canon: String
}

public struct ScriptureVerse: Identifiable, Hashable, Sendable {
    public let id: String
    public let book: String
    public let chapter: Int
    public let number: Int
    public let text: String
    public let reference: String
    public let translation: Translation
}

/// A read-only index of the local editions. Verse IDs from the curated feed
/// use Protestant numbering. Unmapped Catholic passages keep their own IDs.
public struct ScriptureLibrary: Sendable {
    private struct Catalog: Decodable { let books: [ScriptureBook] }
    private struct Source: Decodable {
        struct Book: Decodable {
            struct Chapter: Decodable {
                struct Verse: Decodable { let verse: Int; let text: String }
                let chapter: Int
                let verses: [Verse]
            }
            let name: String
            let chapters: [Chapter]
        }
        let books: [Book]
    }
    private struct Position: Decodable, Sendable {
        let chapter: Int
        let verse: Int
    }

    private let editions: [Translation: [String: [[String]]]]
    private let catalog: [ScriptureBook]
    private let names: [String: String]
    private let catholicPositions: [String: Position]
    private let canonicalIDs: [String: String]

    public enum LoadError: Error {
        case missingBook(String), malformedChapter(String)
    }

    public init(read: (String) throws -> Data) throws {
        let decoder = JSONDecoder()
        let books = try decoder.decode(Catalog.self, from: read("bible_books")).books
        catalog = books
        names = Dictionary(uniqueKeysWithValues: books.map { ($0.id, $0.id == "PSA" ? "Psalm" : $0.name) })
        let mapping = try decoder.decode([String: Position].self, from: read("cpdv_verse_map"))
        catholicPositions = mapping
        var reverse: [String: String] = [:]
        for id in mapping.keys.sorted() {
            guard let item = mapping[id], let book = id.split(separator: ".").first else { continue }
            let address = "\(book).\(item.chapter).\(item.verse)"
            if reverse[address] == nil { reverse[address] = id }
        }
        canonicalIDs = reverse
        var output: [Translation: [String: [[String]]]] = [:]
        for edition in Translation.allCases {
            let source = try decoder.decode(Source.self, from: read(edition.rawValue))
            let byName = Dictionary(uniqueKeysWithValues: source.books.map { (Self.normalize($0.name), $0) })
            for book in books where edition == .cpdv || book.canon == "protestant" {
                guard let raw = byName[book.name] else { throw LoadError.missingBook(book.name) }
                output[edition, default: [:]][book.id] = try raw.chapters.enumerated().map { index, chapter in
                    guard chapter.chapter == index + 1, !chapter.verses.isEmpty else {
                        throw LoadError.malformedChapter(book.name)
                    }
                    return try chapter.verses.enumerated().map { offset, verse in
                        guard verse.verse == offset + 1 else { throw LoadError.malformedChapter(book.name) }
                        return verse.text.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                }
            }
        }
        editions = output
    }

    private static func normalize(_ name: String) -> String {
        if name == "Revelation of John" { return "Revelation" }
        for (prefix, number) in [("I ", "1 "), ("II ", "2 "), ("III ", "3 ")] where name.hasPrefix(prefix) {
            return number + name.dropFirst(prefix.count)
        }
        return name
    }

    public func books(for translation: Translation) -> [ScriptureBook] {
        catalog.compactMap { item in
            guard let count = editions[translation]?[item.id]?.count else { return nil }
            var book = item
            book.chapters = count
            return book
        }
    }

    public func chapter(book: String, number: Int, translation: Translation) -> [ScriptureVerse] {
        guard let chapters = editions[translation]?[book], number > 0, number <= chapters.count else { return [] }
        return chapters[number - 1].enumerated().map { offset, text in
            makeVerse(book, number, offset + 1, text, translation)
        }
    }

    public func verse(_ id: String, translation: Translation) -> ScriptureVerse? {
        let local = id.hasPrefix("CPDV.")
        let edition = local ? Translation.cpdv : translation
        let parts = (local ? String(id.dropFirst(5)) : id).split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, let ch = Int(parts[1]), let num = Int(parts[2]), ch > 0, num > 0 else { return nil }
        let book = String(parts[0])
        let position = !local && edition == .cpdv ? catholicPositions[id] : nil
        // A Protestant address is not a reliable Catholic address: for
        // example, the Psalms use different numbering in the two editions.
        guard edition != .cpdv || local || position != nil else { return nil }
        let chapter = position?.chapter ?? ch
        let number = position?.verse ?? num
        guard let chapters = editions[edition]?[book], chapter > 0, chapter <= chapters.count,
              number > 0, number <= chapters[chapter - 1].count else { return nil }
        return makeVerse(book, chapter, number, chapters[chapter - 1][number - 1], edition)
    }

    private func makeVerse(_ book: String, _ chapter: Int, _ number: Int,
                           _ text: String, _ translation: Translation) -> ScriptureVerse {
        let address = "\(book).\(chapter).\(number)"
        let id = translation == .cpdv ? canonicalIDs[address] ?? "CPDV.\(address)" : address
        return ScriptureVerse(id: id, book: book, chapter: chapter, number: number, text: text,
                              reference: "\(names[book] ?? book) \(chapter):\(number)", translation: translation)
    }

    public func search(_ term: String, translation: Translation, limit: Int = 120) async -> [ScriptureVerse] {
        let query = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, limit > 0 else { return [] }
        var matches: [ScriptureVerse] = []
        for book in books(for: translation) {
            guard let chapters = editions[translation]?[book.id] else { continue }
            for (index, lines) in chapters.enumerated() {
                if Task.isCancelled { return [] }
                for (offset, text) in lines.enumerated() where text.localizedCaseInsensitiveContains(query) {
                    matches.append(makeVerse(book.id, index + 1, offset + 1, text, translation))
                    if matches.count == limit { return matches }
                }
            }
        }
        return matches
    }
}

