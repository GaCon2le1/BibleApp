import Foundation
import Testing
@testable import BibleFeedKit

@Suite struct TodayTests {
    private func load<T: Decodable>(_ file: String) throws -> T {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../BibleApp/BibleApp/Resources/json/\(file).json")
        return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
    }

    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "America/New_York")!
        return value
    }

    private func date(_ day: Int, _ hour: Int = 10, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute))!
    }

    @Test func localPrayerBoundariesIncludingSpringDST() {
        for day in [7, 8, 9] {
            let samples: [(Int, Int, TodayClock.Period, Int)] = [
                (0, 0, .night, 5), (4, 59, .night, 5), (5, 0, .morning, 12),
                (11, 59, .morning, 12), (12, 0, .afternoon, 17), (16, 59, .afternoon, 17),
                (17, 0, .evening, 22), (21, 59, .evening, 22), (22, 0, .night, 24), (23, 59, .night, 24)
            ]
            for (hour, minute, period, next) in samples {
                let time = date(day, hour, minute)
                #expect(TodayClock.period(at: time, calendar: calendar) == period)
                let evening = period == .night || period == .evening
                #expect(TodayClock.evening(at: time, calendar: calendar) == evening)
                #expect(TodayClock.period(at: time, eveningOverride: evening, calendar: calendar) == period)
                #expect(TodayClock.period(at: time, eveningOverride: !evening, calendar: calendar).isEvening != evening)
                #expect(TodayClock.nextChange(after: time, calendar: calendar) == date(day, next))
            }
        }
    }

    @Test func scheduleUsesTheLocalDateOnBothSidesOfUTC() {
        var east = calendar
        east.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        let morning = east.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 5))!
        #expect(TodayClock.day(morning, calendar: east) == TodayClock.day(date(9, 23), calendar: calendar))
    }

    @Test func olderPassagesWaitUntilFreshOptionsRunOut() throws {
        let feed: FeedIndex = try load("feed_index")
        let ids: [String] = try load("daily_candidates")
        let plan = DailyReadings(index: feed.verses, candidates: ids, interests: [])
        let anchors = ["PSA.23.2", "PSA.46.1", "ISA.41.10"]
        let id = plan.next(topic: .anxiety, anchors: anchors, excluding: ["PSA.46.1"],
                           current: nil, seen: ["PSA.23.2"])
        #expect(id == "ISA.41.10")
        let all = Set(feed.verses.map(\.id))
        let older = plan.next(topic: .anxiety, anchors: anchors, excluding: ["PSA.46.1"],
                              current: id, seen: all)
        #expect(older == "PSA.23.2")
        let next = plan.next(topic: .anxiety, anchors: anchors, excluding: all, current: older, seen: all)
        #expect(next != nil && next != older)
    }

    @Test func prayersAreUniqueAndStableWithinEachPeriod() throws {
        let bank: DailyPrayers = try load("daily_prayers")
        var words = Set<String>()
        for topic in Topic.allCases.map(Optional.some) + [nil] {
            let length = topic == nil ? 30 : 15
            let group = try #require(bank.prayers[topic?.rawValue ?? "general"])
            #expect(group.morning.count == length && group.evening.count == length)
            for evening in [false, true] {
                for day in 1...length {
                    let text = try #require(bank.text(for: topic, evening: evening, on: date(day), calendar: calendar))
                    #expect(text.count > 30 && words.insert(text).inserted)
                    #expect(bank.text(for: topic, evening: evening, on: date(day, 23), calendar: calendar) == text)
                    #expect(bank.text(for: topic, evening: evening, on: date(day + length), calendar: calendar) == text)
                }
            }
        }
        #expect(words.count == 420)
    }

    @Test func personalizedYearAndWidgetAgree() throws {
        let feed: FeedIndex = try load("feed_index")
        let ids: [String] = try load("daily_candidates")
        #expect(Set(ids).count == ids.count)
        #expect(Set(ids).isSubset(of: Set(feed.verses.map(\.id))))
        let shared = DailyReadings(index: feed.verses, candidates: ids, interests: [])
        let topics: Set<Topic> = [.doubt, .grief, .forgiveness]
        let app = DailyReadings(index: feed.verses, candidates: ids, interests: topics)
        let widget = DailyReadings(index: feed.verses, candidates: ids, interests: topics)
        func relevant(_ plan: DailyReadings) -> Int {
            plan.schedule.filter { !topics.isDisjoint(with: $0.topics) }.count
        }
        #expect(relevant(app) > relevant(shared))
        for readings in [shared, app] {
            let year = (1...365).compactMap { readings.verse(on: date($0), calendar: calendar) }
            #expect(Set(year).count == 365)
            #expect(readings.verse(on: date(366), calendar: calendar) == year.first)
        }
        for day in 1...31 {
            #expect(widget.verse(on: date(day, 0), calendar: calendar) == app.verse(on: date(day, 23), calendar: calendar))
        }
    }

    @Test func moodRotationIncludesManualChangesAndAllTwelveTopics() throws {
        let feed: FeedIndex = try load("feed_index")
        let candidates: [String] = try load("daily_candidates")
        let plan = DailyReadings(index: feed.verses, candidates: candidates, interests: [.hope])
        let lookup = Dictionary(uniqueKeysWithValues: feed.verses.map { ($0.id, $0.topics) })
        for topic in Topic.allCases {
            let anchors = Array(feed.verses.filter { $0.topics.contains(topic) }.prefix(4).map(\.id))
            var days: [[String]] = []
            for day in 1...65 {
                var today = [try #require(plan.verse(on: date(day), calendar: calendar))]
                for _ in 0..<2 {
                    let recent = Set(days.suffix(30).flatMap { $0 } + today)
                    let id = try #require(plan.next(topic: topic, anchors: anchors, excluding: recent, current: today.last))
                    #expect(!recent.contains(id))
                    #expect(lookup[id]?.contains(topic) == true)
                    today.append(id)
                }
                days.append(today)
            }
        }
    }
}

extension TodayTests {
    @Test func journalPromptsAndKeysFollowTheVerseAndLocalDay() throws {
        let feed: FeedIndex = try load("feed_index")
        let psalm = try #require(feed.verses.first { $0.id == "PSA.23.2" })
        let morning = date(8, 5)
        let evening = date(8, 23)
        let key = ReflectionPrompt.key(for: psalm.id, on: morning, calendar: calendar)
        #expect(key == ReflectionPrompt.key(for: psalm.id, on: evening, calendar: calendar))
        #expect(key != ReflectionPrompt.key(for: psalm.id, on: date(9, 0), calendar: calendar))
        #expect(key != ReflectionPrompt.key(for: "PSA.23.1", on: morning, calendar: calendar))
        let question = ReflectionPrompt.question(for: psalm, mood: .anxiety, on: morning)
        #expect(question.contains("quiet waters"))
        for topic in Topic.allCases {
            let prompts = Set((1...5).map { day in
                ReflectionPrompt.question(for: nil, mood: topic, on: date(day), calendar: calendar)
            })
            #expect(prompts.count == 5)
        }
        #expect(feed.verses.allSatisfy {
            ReflectionPrompt.question(for: $0, mood: nil, on: morning).hasSuffix("?")
        })
    }
}
