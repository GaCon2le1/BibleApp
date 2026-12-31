import Foundation

/// A rolling week ending on today's local date. Each activity counts once per
/// day, independently of the current verse, edition, prayer period or streak.
public struct DailyJourney: Sendable {
    public struct Day: Identifiable, Equatable, Sendable {
        public let id: Date
        public let read: Bool
        public let prayed: Bool
        public let reflected: Bool

        public var count: Int { [read, prayed, reflected].filter { $0 }.count }
        public var complete: Bool { read && prayed && reflected }
    }

    public let week: [Day]
    public var today: Day { week[week.count - 1] }

    /// Preserve the local date format already stored with moods and prayers.
    public static func key(for date: Date, calendar: Calendar = .current) -> String {
        var civil = Calendar(identifier: .gregorian)
        civil.timeZone = calendar.timeZone
        let parts = civil.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }

    public init(on date: Date, readingDays: Set<String>, prayerDates: Set<String>,
                journalKeys: [String], calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: date)
        let reflectionDays = Set(journalKeys.compactMap { key -> Int? in
            guard let dot = key.firstIndex(of: ".") else { return nil }
            return Int(key[..<dot])
        })
        let previous = (-6 ..< 0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        week = (previous + [today]).map { day in
            let key = Self.key(for: day, calendar: calendar)
            return Day(id: day, read: readingDays.contains(key),
                       prayed: prayerDates.contains(key + "-am") || prayerDates.contains(key + "-pm"),
                       reflected: reflectionDays.contains(TodayClock.day(day, calendar: calendar)))
        }
    }
}
