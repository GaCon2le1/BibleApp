import BibleFeedKit
import Foundation
import Testing

@Suite struct PrayerLibraryTests {
    private let start = Date(timeIntervalSince1970: 1_735_732_800)

    @Test func catalogCoversAllTwelveRecordings() {
        #expect(Set(PrayerJourney.allCases.flatMap(\.topics)) == Set(Topic.allCases))
        for journey in PrayerJourney.allCases {
            #expect(journey.topics.count == 7)
            #expect(Set(journey.topics).count == 7)
            for (i, topic) in journey.topics.enumerated() {
                #expect(journey.day(for: topic) == i + 1)
            }
        }
    }

    @Test func sevenDaysInOrderWithGapsAndReplays() {
        var library = PrayerLibrary()
        for journey in PrayerJourney.allCases {
            library.select(journey)
            #expect(library.completed(journey) == 0)
            for (i, topic) in journey.topics.enumerated() {
                let date = start.addingTimeInterval(Double(i) * 3 * 86400)
                #expect(library.next(journey, on: date) == topic)
                let wrong = journey.topics[(i + 1) % 7]
                let outOfOrder = library.amen(wrong, in: journey, on: date)
                #expect(!outOfOrder)
                let completed = library.amen(topic, in: journey, on: date)
                #expect(completed)
                let repeated = library.amen(topic, in: journey, on: date)
                #expect(!repeated)
                let sameDay = library.amen(wrong, in: journey, on: date)
                #expect(!sameDay)
                #expect(library.next(journey, on: date) == nil)
                #expect(library.completed(journey) == i + 1)
            }
            #expect(library.next(journey, on: start.addingTimeInterval(30 * 86400)) == nil)
        }
    }

    @Test func nextDayUsesLocalMidnight() {
        var library = PrayerLibrary()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 7 * 3600)!
        let midnight = calendar.startOfDay(for: start)
        let first = library.amen(.anxiety, in: .stillness, on: midnight.addingTimeInterval(-1), calendar: calendar)
        #expect(first)
        #expect(library.next(.stillness, on: midnight, calendar: calendar) == .peace)
        #expect(library.completed(.courage) == 0)
    }

    @Test func progressSurvivesRelaunchAndFavoriteChanges() throws {
        var library = PrayerLibrary()
        library.toggleFavorite(.peace)
        library.toggleFavorite(.grief)
        library.toggleFavorite(.peace)
        library.amen(.anxiety, in: .stillness, on: start)
        library.record(.peace, seconds: 125.6, duration: 300, journey: .stillness, quick: false)
        library.record(.peace, seconds: 290, duration: 300, journey: nil, quick: true)
        library.record(.love, seconds: 32, duration: 400, journey: nil, quick: false)
        let saved = try JSONEncoder().encode(library)
        let restored = try JSONDecoder().decode(PrayerLibrary.self, from: saved)
        #expect(restored == library)
        #expect(restored.favorites == [.grief])
        #expect(restored.active == .stillness)
        #expect(restored.bookmarks.map(\.topic) == [.love, .peace])
        #expect(restored.bookmark(for: .peace, duration: 300)?.journey == .stillness)
        #expect(restored.bookmark(for: .peace, duration: 300)?.seconds == 125.6)
        #expect(restored.bookmark(for: .peace, duration: 100) == nil)
    }

    @Test func forgetsStartAndCompletionAndRejectsInvalidTimes() {
        var library = PrayerLibrary()
        for position in [0.0, 4.99, 295, 300] {
            library.record(.hope, seconds: 5, duration: 300, journey: nil, quick: false)
            #expect(library.bookmarks.count == 1)
            library.record(.hope, seconds: position, duration: 300, journey: nil, quick: false)
            #expect(library.bookmarks.isEmpty)
        }
        library.record(.grief, seconds: .nan, duration: 300, journey: nil, quick: false)
        #expect(library.bookmarks.isEmpty)
    }
}
