import Foundation

public enum PrayerFeeling: String, Codable, CaseIterable, Sendable {
    case peaceful = "Peaceful", grateful = "Grateful", hopeful = "Hopeful", struggling = "Still struggling"
}

/// A bounded device-local record. Keep local day and hour at the time of listening.
public struct PrayerHistory: Codable, Sendable {
    public struct Day: Codable, Sendable {
        public fileprivate(set) var seconds = 0.0
        public fileprivate(set) var topics: [Topic: Double] = [:]
        public fileprivate(set) var hours: [Int: Double] = [:]
        public fileprivate(set) var completed = 0
        public fileprivate(set) var feeling: PrayerFeeling?
    }

    private var days: [String: Day] = [:]
    private var recent: [String] = []
    public init() {}

    public func day(_ date: Date, calendar: Calendar = .current) -> Day {
        days[DailyJourney.key(for: date, calendar: calendar)] ?? Day()
    }

    public mutating func add(seconds: Double, topic: Topic, at date: Date, calendar: Calendar = .current) {
        guard seconds.isFinite, seconds > 0 else { return }
        let key = DailyJourney.key(for: date, calendar: calendar)
        var value = days[key] ?? Day()
        value.seconds += seconds
        value.hours[calendar.component(.hour, from: date), default: 0] += seconds
        value.topics[topic, default: 0] += seconds
        store(value, key: key)
    }

    public mutating func amen(_ feeling: PrayerFeeling?, at date: Date, calendar: Calendar = .current) {
        let key = DailyJourney.key(for: date, calendar: calendar)
        var value = days[key] ?? Day()
        value.completed += 1
        if let feeling { value.feeling = feeling }
        store(value, key: key)
    }

    private mutating func store(_ value: Day, key: String) {
        if days[key] == nil { recent.append(key) }
        days[key] = value
        if recent.count > 30 { days.removeValue(forKey: recent.removeFirst()) }
    }

    public func week(ending date: Date, calendar: Calendar = .current) -> [Day] {
        (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: date) }
            .map { day($0, calendar: calendar) }
    }

    public func recommendation(mood: Topic?, evening: Bool, date: Date, calendar: Calendar = .current) -> Topic {
        if let mood { return mood }
        let choices: [Topic] = evening ? [.peace, .forgiveness, .strength] : [.gratitude, .hope, .purpose]
        let offset = (calendar.ordinality(of: .day, in: .year, for: date) ?? 1) % choices.count
        let ordered = Array(choices[offset...] + choices[..<offset])
        // Today's choice stays put while the user listens.
        let prior = Array(week(ending: date, calendar: calendar).dropLast().reversed())
        func daysSince(_ topic: Topic) -> Int {
            prior.firstIndex { ($0.topics[topic] ?? 0) >= 5 } ?? prior.count
        }
        return ordered.max { daysSince($0) < daysSince($1) } ?? choices[0]
    }

    /// Vote by day instead of letting a single long recording set the routine.
    public func suggestedHour(at date: Date, calendar: Calendar = .current) -> Int? {
        var counts = [Int](repeating: 0, count: 24)
        for day in week(ending: date, calendar: calendar) {
            for (hour, seconds) in day.hours where seconds >= 10 && counts.indices.contains(hour) {
                counts[hour] += 1
            }
        }
        guard let best = counts.max(), best >= 2 else { return nil }
        return counts.firstIndex(of: best)
    }
}
