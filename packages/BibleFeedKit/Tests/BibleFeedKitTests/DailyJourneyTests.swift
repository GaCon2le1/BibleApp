import Foundation
import Testing
@testable import BibleFeedKit

@Suite struct DailyJourneyTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
    }

    private func journey(_ day: Int, _ hour: Int = 12, entries: [String] = []) -> DailyJourney {
        DailyJourney(on: date(day, hour), readingDays: ["2026-3-8"],
                     prayerDates: ["2026-3-7-pm", "2026-3-8-am", "2026-3-8-pm", "2026-3-9-am"],
                     journalKeys: entries, calendar: calendar)
    }

    @Test func countsEachPracticeOnceAndDerivesReflectionFromSavedEntries() {
        let entries = ["PSA.23.2", "JHN.3.16"].map {
            ReflectionPrompt.key(for: $0, on: date(8), calendar: calendar)
        }
        #expect(journey(7).today.count == 1)
        #expect(journey(8).today.count == 2)
        #expect(journey(8, entries: entries).today.count == 3)
        #expect(journey(8, entries: [entries[1]]).today.complete)
        #expect(!journey(8, entries: []).today.reflected)
        #expect(journey(9, entries: entries).today.count == 1)
        #expect(journey(10, entries: entries).today.count == 0)
    }

    @Test func midnightRollsOverEvenWhenClockChanges() {
        let key = ReflectionPrompt.key(for: "PSA.23.2", on: date(8, 23), calendar: calendar)
        #expect(journey(8, 0, entries: [key]).today == journey(8, 23, entries: [key]).today)
        let next = journey(9, 0, entries: [key])
        #expect(next.week.count == 7)
        #expect(next.week.map(\.count) == [0, 0, 0, 0, 1, 3, 1])
        #expect(next.week.allSatisfy { calendar.component(.hour, from: $0.id) == 0 })
        #expect(journey(15, entries: [key]).week.allSatisfy { !$0.complete })
    }

    @Test func reflectionAloneIsNotReadingAndFollowsTheLocalDate() {
        var local = calendar
        local.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let instant = date(8, 23)
        #expect(DailyJourney.key(for: instant, calendar: local) == "2026-3-9")
        let entry = ReflectionPrompt.key(for: "PSA.23.2", on: instant, calendar: local)
        let result = DailyJourney(on: instant, readingDays: [], prayerDates: [], journalKeys: [entry], calendar: local)
        #expect(result.today.reflected && !result.today.read && !result.today.prayed)
        #expect(result.today.count == 1)
    }
}
