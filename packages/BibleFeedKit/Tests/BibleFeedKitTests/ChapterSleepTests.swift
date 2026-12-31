import BibleFeedKit
import Testing

@Suite struct ChapterSleepTests {
    @Test func endOverridesAutoplay() {
        #expect(!ChapterSleep.endOfChapter.continuesAfterChapter(autoplay: true, remaining: nil))
        #expect(ChapterSleep.off.continuesAfterChapter(autoplay: true, remaining: nil))
        #expect(!ChapterSleep.off.continuesAfterChapter(autoplay: false, remaining: nil))
    }

    @Test func timedPlaybackCrossesChaptersOnlyWhileTimeRemains() {
        let sleep = ChapterSleep.minutes(5)
        #expect(sleep.continuesAfterChapter(autoplay: false, remaining: 0.5))
        #expect(!sleep.continuesAfterChapter(autoplay: true, remaining: 0))
        #expect(!sleep.continuesAfterChapter(autoplay: true, remaining: nil))
    }

    @Test func pausedTimerPreservesFractionalTimeAndFade() {
        let start = ContinuousClock.now
        var timer = SleepCountdown(seconds: 300)
        timer.resume(at: start)
        timer.pause(at: start + .milliseconds(290_500))
        #expect(timer.seconds(at: start + .seconds(410)) == 9.5)
        timer.resume(at: start + .seconds(410))
        #expect(timer.gain(at: start + .seconds(412)) == 0.25)
        #expect(timer.gain(at: start + .seconds(420)) == 0)
    }
}
