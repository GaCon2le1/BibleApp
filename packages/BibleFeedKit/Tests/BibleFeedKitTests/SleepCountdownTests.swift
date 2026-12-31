import Testing
import BibleFeedKit

@Suite struct SleepCountdownTests {
    @Test func holdsDuringPausesAndResumesOnce() {
        let start = ContinuousClock.now
        var clock = SleepCountdown(seconds: 600)
        #expect(clock.seconds(at: start + .seconds(55)) == 600)
        clock.resume(at: start)
        clock.resume(at: start + .seconds(3))
        clock.pause(at: start + .seconds(70))
        clock.pause(at: start + .seconds(90))
        #expect(clock.seconds(at: start + .seconds(1200)) == 530)
        clock.resume(at: start + .seconds(1400))
        #expect(clock.seconds(at: start + .seconds(1931)) == 0)
    }

    @Test func singlePrayerStopsWithOrWithoutAmbience() {
        let start = ContinuousClock.now
        var clock = SleepCountdown(seconds: 60, stopAtPrayerEnd: true)
        clock.resume(at: start)
        #expect(clock.afterPrayer(at: start, hasAmbience: true) == .finish)
        #expect(clock.afterPrayer(at: start, hasAmbience: false) == .finish)
        #expect(clock.gain(at: start + .seconds(55)) == 0.25)
        clock.stopAtPrayerEnd = false
        #expect(clock.afterPrayer(at: start, hasAmbience: true) == .ambience)
        #expect(clock.afterPrayer(at: start, hasAmbience: false) == .repeatVoice)
    }

    @Test func fadeAndExpiry() {
        let start = ContinuousClock.now
        for minutes in [10, 20, 30, 60] {
            var timer = SleepCountdown(seconds: minutes * 60)
            timer.resume(at: start)
            let end = start + .seconds(minutes * 60)
            #expect(timer.gain(at: end - .seconds(15)) == 1)
            #expect(timer.gain(at: end - .milliseconds(7500)) == 0.25)
            #expect(timer.gain(at: end) == 0)
            #expect(timer.afterPrayer(at: start, hasAmbience: false) == .repeatVoice)
            #expect(timer.afterPrayer(at: end - .seconds(10), hasAmbience: false) == .finish)
            #expect(timer.afterPrayer(at: end - .seconds(10), hasAmbience: true) == .ambience)
            #expect(timer.afterPrayer(at: end, hasAmbience: true) == .finish)
        }
    }
}
