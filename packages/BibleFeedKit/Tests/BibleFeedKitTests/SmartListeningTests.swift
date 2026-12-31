import BibleFeedKit
import Testing
import Foundation

@Suite struct SmartListeningTests {
    @Test func restoresOrderAndRelativeOffset() throws {
        let order: [PlaylistTrack] = [.init(.chapter, "PSA.23.1"), .init(.prayer,"peace-en"), .init(.daily,"midday.peace")]
        let run = try #require(PlaylistRun(title: "Rest", tracks: order, start: 1))
        let mark = try #require(ListeningBookmark(run: run, seconds: 7.4, duration: 18, standalone: false, bedtime: true))
        let bytes = try JSONEncoder().encode(mark)
        let saved = try JSONDecoder().decode(ListeningBookmark.self, from: bytes)
        #expect(saved.run?.tracks == order)
        #expect(saved.run?.current == order[1])
        #expect(saved.seconds == 7.4 && saved.bedtime)
        let end = ListeningBookmark(run: run, seconds: 18, duration: 18, standalone: false, bedtime: true)
        #expect(end?.run?.current == order[2])
        #expect(end?.seconds == 0)
        let last = try #require(run.next)
        #expect(ListeningBookmark(run: last, seconds: 20, duration: 20, standalone: false, bedtime: true) == nil)
        #expect(ListeningBookmark(run: last, seconds: .nan, duration: 20, standalone: false, bedtime: true) == nil)
    }

    @Test func routineSchedule() throws {
        var r = ListeningRoutine(name: "Walk", hour: 7, minute: 45, collectionID: "moment")
        #expect(r.schedule.isEmpty)
        r.enabled = true
        #expect(r.schedule == [DateComponents(hour: 7, minute: 45)])
        r.days = [7,1]
        #expect(r.schedule.map(\.weekday) == [1,7])
        #expect(r.schedule.allSatisfy { $0.hour == 7 && $0.minute == 45 })
        r.days = []
        #expect(r.schedule.isEmpty)
        r.days = [8]
        #expect(r.schedule.isEmpty)
        let data = try JSONEncoder().encode(r)
        #expect(try JSONDecoder().decode(ListeningRoutine.self, from: data) == r)
    }

    @Test func timeAndMoodOutrankInferredPreference() {
        for (hour, id) in [(5,"bedtime"), (6,"blessings"), (9,"resolve"), (12,"moment"),
                          (14,"busy"), (18,"thanks"), (21,"bedtime")] {
            let window = ListeningWindow.at(hour: hour)
            let result = AudioCollection.ranked(window: window, mood: nil,
                favorites: ["peace-en"], recent: ["prayer:anxiety-en": 120], durations: [:])
            #expect(result.first?.id == id)
        }
        let picks = AudioCollection.ranked(window: .night, mood: .anxiety, favorites: ["psalm-90"],
                                           recent: ["prayer:gratitude-en": 150], durations: [:])
        #expect(picks.prefix(3).map(\.id) == ["moment", "bedtime", "blessings"])
    }

    @Test func timerFadeExcludesPause() {
        let now = ContinuousClock.now
        var clock = SleepCountdown(seconds: 300)
        clock.resume(at: now)
        clock.pause(at: now + .seconds(285))
        #expect(clock.gain(at: now + .seconds(400), fadeSeconds: 30) == 0.25)
        clock.resume(at: now + .seconds(410))
        #expect(clock.seconds(at: now + .seconds(420)) == 5)
        #expect(clock.gain(at: now + .seconds(425), fadeSeconds: 30) == 0)
    }
}
