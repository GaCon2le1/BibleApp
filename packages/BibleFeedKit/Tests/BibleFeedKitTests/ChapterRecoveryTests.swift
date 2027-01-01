import Testing
import BibleFeedKit

@Test func retriesAreBoundedUntilPlaybackAdvances() {
    var retry = ChapterRecovery()
    let first = retry.nextDelay(position: 12)
    #expect(first == .seconds(2))
    retry.advanced(to: 12.1)
    let second = retry.nextDelay(position: 13)
    #expect(second == .seconds(5))
    retry.advanced(to: 22.99)
    let exhausted = retry.nextDelay(position: 23)
    #expect(exhausted == nil)
    retry.advanced(to: 23)
    #expect(retry.attempts == 0)
}
