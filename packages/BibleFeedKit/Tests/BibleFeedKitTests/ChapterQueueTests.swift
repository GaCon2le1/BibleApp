import BibleFeedKit
import Foundation
import Testing

@Suite struct ChapterQueueTests {
    @Test func restoresUniqueEntriesAndPromotesExistingChapter() {
        var queue = ChapterQueue(["A", "B", "A", "", "C"])
        queue.add("B")
        queue.add("C", next: true)
        #expect(queue.ids == ["C", "A", "B"])
        queue.remove("A")
        #expect(queue.ids == ["C", "B"])
    }

    @Test func reorderAndIgnoreStaleOffsets() {
        var queue = ChapterQueue(["A", "B", "C", "D"])
        queue.move(IndexSet([0, 2]), to: 4)
        #expect(queue.ids == ["B", "D", "A", "C"])
        queue.move(IndexSet(integer: 3), to: 1)
        queue.move(IndexSet(integer: 4), to: 1)
        #expect(queue.ids == ["B", "C", "D", "A"])
    }

    @Test func timerHasPriorityWithoutConsumingNextChapter() {
        let queue = ChapterQueue(["A", "B"])
        #expect(queue.upcoming(after: "A", sleep: .off, remaining: nil) == "B")
        #expect(queue.upcoming(after: "C", sleep: .endOfChapter, remaining: nil) == nil)
        #expect(queue.upcoming(after: "C", sleep: .minutes(5), remaining: 0) == nil)
        #expect(queue.upcoming(after: "C", sleep: .minutes(5), remaining: 1) == "A")
        #expect(queue.ids == ["A", "B"])
    }
}
