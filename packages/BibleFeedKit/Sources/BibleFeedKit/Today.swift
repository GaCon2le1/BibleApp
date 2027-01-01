import Foundation

/// Today and the widget use the same year-long rotation. Keep the core selections
/// and give the user's interests first choice of the remaining places.
public struct DailyReadings: Sendable {
    public let schedule: [VerseIndexEntry]
    private let suggestions: [Topic: [String]]
    private let alternatives: [String]

    public init(index: [VerseIndexEntry], candidates: [String], interests: Set<Topic>) {
        let byID = Dictionary(uniqueKeysWithValues: index.map { ($0.id, $0) })
        let core = index.filter { $0.tier == 1 }
        var used = Set(core.map(\.id))
        let extra = candidates.compactMap { used.insert($0).inserted ? byID[$0] : nil }
        func preferred(_ entry: VerseIndexEntry) -> Bool {
            !interests.isDisjoint(with: entry.topics)
        }
        var year = Array((core + extra.filter(preferred) + extra.filter { !preferred($0) }).prefix(365))
        if year.isEmpty { year = Array(index.prefix(365)) }
        var generator = SeededGenerator(seed: 365)
        year.shuffle(using: &generator)
        schedule = year
        alternatives = (year.filter(preferred) + year.filter { !preferred($0) }).map(\.id)

        var groups: [Topic: [String]] = [:]
        var added = Set<String>()
        // Favor the curated choices, then draw from the rest of the matching
        // topic for smaller groups or people who browse many cards in one day.
        for entry in year + extra + index where added.insert(entry.id).inserted {
            for topic in entry.topics { groups[topic, default: []].append(entry.id) }
        }
        suggestions = groups
    }

    public func verse(on date: Date, calendar: Calendar = .current) -> String? {
        VerseOfTheDay.scheduled(in: schedule, on: date, calendar: calendar)?.id
    }

    public func next(topic: Topic?, anchors: [String], excluding recent: Set<String>,
                     current: String?, seen: Set<String> = []) -> String? {
        let pool = anchors + (topic.flatMap { suggestions[$0] } ?? alternatives)
        if let fresh = pool.first(where: { $0 != current && !recent.contains($0) && !seen.contains($0) }) {
            return fresh
        }
        if let older = pool.first(where: { $0 != current && !recent.contains($0) }) {
            return older
        }
        // A user can browse the entire topic inside the exclusion window.
        // Continue from the current position instead of bouncing between two cards.
        if let current, let position = pool.lastIndex(of: current),
           let following = pool.dropFirst(position + 1).first(where: { $0 != current }) {
            return following
        }
        return pool.first { $0 != current }
    }
}

public enum TodayClock {
    public enum Period: String, Sendable {
        case morning, afternoon, evening, night
        public var isEvening: Bool { self == .evening || self == .night }
        public var greeting: String { "Good " + rawValue }
        public var prayerTitle: String { rawValue.capitalized + " prayer" }
    }

    // The recordings and completion keys still have two day/night groups.
    public static func period(at date: Date, eveningOverride: Bool? = nil,
                              calendar: Calendar = .current) -> Period {
        let period: Period
        switch calendar.component(.hour, from: date) {
        case 5..<12: period = .morning
        case 12..<17: period = .afternoon
        case 17..<22: period = .evening
        default: period = .night
        }
        guard let eveningOverride, eveningOverride != period.isEvening else { return period }
        return eveningOverride ? .evening : .morning
    }

    public static func evening(at date: Date, calendar: Calendar = .current) -> Bool {
        period(at: date, calendar: calendar).isEvening
    }

    /// Wake only when the scene needs a new day or prayer period.
    public static func nextChange(after date: Date, calendar: Calendar = .current) -> Date {
        let hour = calendar.component(.hour, from: date)
        let boundary = [5, 12, 17, 22].first { $0 > hour } ?? 0
        return calendar.nextDate(after: date, matching: DateComponents(hour: boundary, minute: 0),
                                 matchingPolicy: .nextTime) ?? date.addingTimeInterval(3600)
    }

    // Use the same civil date as the origin on either side of UTC.
    static func day(_ date: Date, calendar: Calendar) -> Int {
        var civil = Calendar(identifier: .gregorian)
        civil.timeZone = calendar.timeZone
        let epoch = civil.date(from: DateComponents(year: 2001, month: 1, day: 1))!
        return civil.dateComponents([.day], from: epoch, to: civil.startOfDay(for: date)).day ?? 0
    }
}

public struct DailyPrayers: Decodable, Sendable {
    struct Collection: Decodable, Sendable {
        let morning: [String]
        let evening: [String]
    }
    let prayers: [String: Collection]

    public func text(for topic: Topic?, evening: Bool, on date: Date, calendar: Calendar = .current) -> String? {
        guard let group = prayers[topic?.rawValue ?? "general"] ?? prayers["general"] else { return nil }
        let list = evening ? group.evening : group.morning
        guard !list.isEmpty else { return nil }
        let day = TodayClock.day(date, calendar: calendar)
        return list[(day % list.count + list.count) % list.count]
    }
}
