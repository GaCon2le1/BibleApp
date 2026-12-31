import Foundation
import Testing
import BibleFeedKit

@Suite struct PrayerHistoryTests {
    private let calendar: Calendar = {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }()
    private let today = Date(timeIntervalSince1970: 8 * 3600 + 50 * 86400)

    @Test func stableDailyChoiceAndMoodOverride() {
        var history = PrayerHistory()
        let morning = history.recommendation(mood: nil, evening: false, date: today, calendar: calendar)
        #expect([Topic.gratitude, .hope, .purpose].contains(morning))
        history.add(seconds: 60, topic: morning, at: today, calendar: calendar)
        #expect(history.recommendation(mood: nil, evening: false, date: today, calendar: calendar) == morning)
        history.add(seconds: 60, topic: morning, at: today.addingTimeInterval(-86400), calendar: calendar)
        #expect(history.recommendation(mood: nil, evening: false, date: today, calendar: calendar) != morning)
        #expect(history.recommendation(mood: .anxiety, evening: true, date: today, calendar: calendar) == .anxiety)
        let night = history.recommendation(mood: nil, evening: true, date: today, calendar: calendar)
        #expect([Topic.peace, .forgiveness, .strength].contains(night))
    }

    @Test func reminderRequiresTwoSeparateDays() {
        var history = PrayerHistory()
        history.add(seconds: 600, topic: .love, at: today, calendar: calendar)
        history.add(seconds: 40, topic: .hope, at: today, calendar: calendar)
        #expect(history.suggestedHour(at: today, calendar: calendar) == nil)
        history.add(seconds: 30, topic: .grief, at: today.addingTimeInterval(-6 * 86400), calendar: calendar)
        #expect(history.suggestedHour(at: today, calendar: calendar) == 8)
        #expect(history.suggestedHour(at: today.addingTimeInterval(86400), calendar: calendar) == nil)
    }

    @Test func historySurvivesRoundTripAndDropsOldDays() throws {
        var history = PrayerHistory()
        for day in 0..<31 {
            history.add(seconds: 5, topic: .peace, at: today.addingTimeInterval(Double(day - 30) * 86400), calendar: calendar)
        }
        history.add(seconds: .nan, topic: .peace, at: today, calendar: calendar)
        history.add(seconds: -120, topic: .peace, at: today, calendar: calendar)
        history.amen(.grateful, at: today, calendar: calendar)
        history.amen(nil, at: today, calendar: calendar)
        let restored = try JSONDecoder().decode(PrayerHistory.self, from: JSONEncoder().encode(history))
        #expect(restored.day(today.addingTimeInterval(-30 * 86400), calendar: calendar).seconds == 0)
        #expect(restored.week(ending: today, calendar: calendar).map(\.seconds) == Array(repeating: 5, count: 7))
        #expect(restored.day(today, calendar: calendar).feeling == .grateful)
        #expect(restored.day(today, calendar: calendar).completed == 2)
    }

    @Test func allEightPsalmsArePlayableOffline() throws {
        let audio = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../BibleApp/BibleApp/Resources/audio")
        let data = try Data(contentsOf: audio.appendingPathComponent("prayer-psalms.json"))
        let psalms = try JSONDecoder().decode([PrayerPsalm].self, from: data)
        #expect(psalms.count == 8)
        #expect(Set(psalms.map(\.collection)).count == 4)
        #expect(Set(psalms.map(\.episode.id)).count == 8)
        for psalm in psalms {
            let timeline = try #require(PrayerTimeline(psalm: psalm))
            #expect(timeline.quick == 0..<psalm.episode.durationSeconds)
            #expect(timeline.verseID.hasPrefix("PSA."))
            #expect(!psalm.prayer.isEmpty)
            #expect(psalm.lines.count >= 3)
            let recording = try Data(contentsOf: audio.appendingPathComponent(psalm.episode.file))
            #expect(recording.count > 100_000)
            for line in psalm.lines { #expect(timeline.transcript.line(at: line.start) == line) }
        }
    }
}
