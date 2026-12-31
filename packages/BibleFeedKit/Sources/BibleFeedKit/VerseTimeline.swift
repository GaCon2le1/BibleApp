import Foundation

/// Millisecond offsets into one recording, in the chapter's verse order.
public struct VerseTimeline: Decodable, Sendable {
    public let book: String
    public let chapter: Int
    public let startsMs: [Int]

    private enum CodingKeys: CodingKey { case translation, book, chapter, startsMs }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        book = try container.decode(String.self, forKey: .book)
        chapter = try container.decode(Int.self, forKey: .chapter)
        startsMs = try container.decode([Int].self, forKey: .startsMs)
        guard try container.decode(String.self, forKey: .translation) == "KJV",
              let first = startsMs.first, first >= 0,
              zip(startsMs, startsMs.dropFirst()).allSatisfy(<) else {
            throw DecodingError.dataCorruptedError(forKey: .startsMs, in: container,
                                                   debugDescription: "Invalid KJV verse timeline")
        }
    }

    /// One-based, with no active verse during the chapter announcement.
    public func verse(at seconds: Double) -> Int? {
        guard seconds.isFinite else { return nil }
        return startsMs.lastIndex { Double($0) / 1_000 <= seconds }.map { $0 + 1 }
    }
}

extension VerseTimeline {
    /// The next start is the exclusive end. Never play a different verse
    /// when the recording and the local edition disagree on numbering.
    public func interval(for verse: Int, count: Int, duration: Double) -> Range<Double>? {
        guard count == startsMs.count, (1...startsMs.count).contains(verse),
              duration.isFinite, let last = startsMs.last, Double(last) / 1000 < duration else { return nil }
        let start = Double(startsMs[verse - 1]) / 1000
        let end = verse == count ? duration : Double(startsMs[verse]) / 1000
        return start..<end
    }
}
