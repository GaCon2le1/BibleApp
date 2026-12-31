import BibleFeedKit
import Foundation
import Testing

@Suite struct VerseLoopTests {
    private func loop(_ verses: ClosedRange<Int>, count: Int? = 3, gap: Int = 3, lines: Int = 6,
                      duration: Double = 43.8) throws -> VerseLoop? {
        let payload = #"{"translation":"KJV","book":"PSA","chapter":23,"startsMs":[2690,5860,11790,17665,27280,35830]}"#
        let timeline = try JSONDecoder().decode(VerseTimeline.self, from: Data(payload.utf8))
        return VerseLoop(timeline: timeline, verseCount: lines, duration: duration,
                         verses: verses, count: count, gap: gap)
    }

    @Test func repeatPassageWithExactEnd() throws {
        var passage = try #require(try loop(4...5))
        #expect(passage.range == 17.665..<35.83)
        #expect(passage.gap == 3)
        #expect(passage.advance() == true)
        #expect(passage.advance() == true)
        #expect(passage.advance() == false)
        #expect(passage.pass == 3)
    }

    @Test func firstAndLastVerse() throws {
        var first = try #require(try loop(1...1, count: 5, gap: 0))
        #expect(first.range == 2.69..<5.86)
        for _ in 1..<5 { #expect(first.advance() == true) }
        #expect(first.advance() == false)
        var last = try #require(try loop(6...6, count: nil, gap: 10))
        #expect(last.range == 35.83..<43.8)
        for _ in 0..<100 { #expect(last.advance() == true) }
    }

    @Test func invalidBoundsOrDifferentRecording() throws {
        #expect(try loop(0...1) == nil)
        #expect(try loop(1...7) == nil)
        #expect(try loop(1...3, lines: 5) == nil)
        #expect(try loop(2...4, duration: 33) == nil)
        #expect(try loop(1...1, count: 0) == nil)
        #expect(try loop(1...1, gap: -1) == nil)
    }
}
