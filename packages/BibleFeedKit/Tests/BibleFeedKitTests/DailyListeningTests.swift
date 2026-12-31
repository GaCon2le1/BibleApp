import Foundation
import Testing
import BibleFeedKit

@Suite struct DailyListeningTests {
    @Test func allFortyEightProgramsFitAndKeepCompletePrayers() throws {
        let audio = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../BibleApp/BibleApp/Resources/audio")
        let episodes = try EpisodeCatalog.decode(Data(contentsOf: audio.appendingPathComponent("episodes.json")))
        #expect(episodes.count == 12)
        for episode in episodes {
            let file = try #require(episode.transcript)
            let data = try Data(contentsOf: audio.appendingPathComponent(file))
            let t = try #require(PrayerTimeline(data: data, duration: episode.durationSeconds))
            for period in ListeningPeriod.allCases {
                let plan = try #require(DailyListening(period: period, timeline: t))
                #expect(plan.duration == Double(period.minutes * 60))
                #expect(plan.segments.map(\.id) == DailyListening.Stage.allCases)
                #expect(plan.segments[3].source == t.quick)
                #expect(plan.segments.last?.range.upperBound == plan.duration)
                for part in plan.segments {
                    #expect(plan.segment(at: part.range.lowerBound).id == part.id)
                    if let source = part.source {
                        #expect(abs(source.upperBound - source.lowerBound - (part.range.upperBound - part.range.lowerBound)) < 0.001)
                        #expect(!t.transcript.lines.contains { $0.start < source.upperBound && ($0.end ?? 0) > source.upperBound })
                        #expect(plan.captions.lines.contains { part.range.contains($0.start) })
                    }
                }
                for (a,b) in zip(plan.segments, plan.segments.dropFirst()) {
                    #expect(a.range.upperBound == b.range.lowerBound)
                }
            }
        }
    }

    @Test func periodsAndMoodOverride() {
        let calendar = Calendar.current
        for (hour, expected) in [(0, ListeningPeriod.bedtime), (5, .morning), (12, .midday), (18, .evening), (21, .bedtime)] {
            let date = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: .now)!
            #expect(ListeningPeriod.current(at: date) == expected)
            for topic in Topic.allCases { #expect(expected.topic(on: date, mood: topic) == topic) }
        }
    }

    @Test func listeningTimeExcludesPausesAndBuffering() {
        var clock = ListeningClock()
        #expect(clock.update(playing: true, at: 1) == 0)
        #expect(clock.update(playing: true, at: 3) == 2)
        #expect(clock.update(playing: false, at: 4) == 1)
        #expect(clock.update(playing: false, at: 8) == 0)
        #expect(clock.update(playing: true, at: 12) == 0)
        #expect(clock.update(playing: false, at: 12.5) == 0.5)
    }
}
