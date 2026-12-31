import Foundation

/// Topic order is part of the saved journey. Each recording occurs once per path.
public enum PrayerJourney: String, CaseIterable, Codable, Sendable, Identifiable {
    case stillness, courage, renewal
    public var id: Self { self }

    public var topics: [Topic] {
        switch self {
        case .stillness: [.anxiety, .peace, .guidance, .strength, .love, .gratitude, .hope]
        case .courage: [.doubt, .worth, .strength, .guidance, .forgiveness, .hope, .purpose]
        case .renewal: [.grief, .love, .worth, .forgiveness, .peace, .gratitude, .purpose]
        }
    }

    public func day(for topic: Topic) -> Int? {
        topics.firstIndex(of: topic).map { $0 + 1 }
    }
}

/// Separate from reading journeys, Today streaks and regular episode playback.
public struct PrayerLibrary: Codable, Equatable, Sendable {
    public struct Bookmark: Codable, Equatable, Sendable {
        public let topic: Topic
        public let seconds: Double
        public let journey: PrayerJourney?

        public func position(duration: Double) -> Double? {
            guard duration.isFinite, seconds.isFinite, seconds >= 5, seconds < duration - 5 else { return nil }
            return seconds
        }
    }

    public private(set) var favorites: [Topic] = []
    public private(set) var bookmarks: [Bookmark] = []
    public private(set) var active: PrayerJourney?
    private var days: [String: [String]] = [:]

    public init() {}

    public mutating func toggleFavorite(_ topic: Topic) {
        if favorites.contains(topic) { favorites.removeAll { $0 == topic } }
        else { favorites.insert(topic, at: 0) }
    }

    public func bookmark(for topic: Topic, duration: Double) -> Bookmark? {
        bookmarks.first { $0.topic == topic && $0.position(duration: duration) != nil }
    }

    /// Quick prayers, sleep ambience and regular episodes have no bookmark.
    public mutating func record(_ topic: Topic, seconds: Double, duration: Double,
                                journey: PrayerJourney?, quick: Bool) {
        guard !quick, seconds.isFinite, duration.isFinite, duration > 0 else { return }
        bookmarks.removeAll { $0.topic == topic }
        let point = Bookmark(topic: topic, seconds: seconds, journey: journey)
        if point.position(duration: duration) != nil { bookmarks.insert(point, at: 0) }
    }

    public mutating func select(_ journey: PrayerJourney) {
        active = journey
    }

    public func completed(_ journey: PrayerJourney) -> Int {
        min(days[journey.rawValue]?.count ?? 0, journey.topics.count)
    }

    /// The first unfinished prayer is available again on the next local day.
    /// Missing a day never moves the listener forward or resets progress.
    public func next(_ journey: PrayerJourney, on date: Date, calendar: Calendar = .current) -> Topic? {
        let history = days[journey.rawValue] ?? []
        guard !history.contains(DailyJourney.key(for: date, calendar: calendar)) else { return nil }
        return journey.topics.dropFirst(history.count).first
    }

    @discardableResult
    public mutating func amen(_ topic: Topic, in journey: PrayerJourney, on date: Date,
                              calendar: Calendar = .current) -> Bool {
        guard next(journey, on: date, calendar: calendar) == topic else { return false }
        days[journey.rawValue, default: []].append(DailyJourney.key(for: date, calendar: calendar))
        active = journey
        return true
    }
}
