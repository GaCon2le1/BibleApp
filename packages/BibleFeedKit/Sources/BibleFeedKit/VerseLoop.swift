/// A repeat is bounded by the actual verse offsets in this recording.
/// One pass includes the initial listen. An unlimited loop uses a nil count.
public struct VerseLoop: Equatable, Sendable {
    public let verses: ClosedRange<Int>
    public let range: Range<Double>
    public let count: Int?
    public let gap: Int
    public private(set) var pass = 1

    public init?(timeline: VerseTimeline, verseCount: Int, duration: Double,
                 verses: ClosedRange<Int>, count: Int?, gap: Int) {
        guard count == nil || count == 3 || count == 5, [0, 3, 5, 10].contains(gap),
              let first = timeline.interval(for: verses.lowerBound, count: verseCount, duration: duration),
              let last = timeline.interval(for: verses.upperBound, count: verseCount, duration: duration)
        else { return nil }
        self.verses = verses
        self.range = first.lowerBound..<last.upperBound
        self.count = count
        self.gap = gap
    }

    public mutating func advance() -> Bool {
        if let count, pass >= count { return false }
        pass += 1
        return true
    }
}
