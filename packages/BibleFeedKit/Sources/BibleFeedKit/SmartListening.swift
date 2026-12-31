import Foundation

/// Only store catalog IDs and a track-relative position. Never persist a CDN URL.
public struct ListeningBookmark: Codable, Equatable, Sendable {
    public let title: String
    public let ids: [String]
    public let index: Int
    public let seconds: Double
    public let duration: Double
    public let standalone: Bool
    public let bedtime: Bool

    public init?(run: PlaylistRun, seconds: Double, duration: Double, standalone: Bool, bedtime: Bool) {
        guard seconds.isFinite, duration.isFinite, duration > 0, seconds >= 0 else { return nil }
        let complete = seconds >= duration - 0.25
        if complete && run.next == nil { return nil }
        title = run.title
        ids = run.tracks.map(\.id)
        index = run.index + (complete ? 1 : 0)
        self.seconds = complete ? 0 : seconds
        self.duration = complete ? 0 : duration
        self.standalone = standalone
        self.bedtime = bedtime
    }

    public var run: PlaylistRun? {
        let tracks = ids.compactMap(PlaylistTrack.init(id:))
        guard tracks.count == ids.count, Set(ids).count == ids.count, seconds.isFinite,
              seconds >= 0, seconds <= duration, !standalone || ids.count == 1 else { return nil }
        return PlaylistRun(title: title, tracks: tracks, start: index)
    }
}

public enum ListeningWindow: String, Sendable, CaseIterable {
    case morning = "Early morning", work = "Late morning", noon = "Midday"
    case afternoon = "Afternoon", evening = "Evening", night = "Bedtime"

    public static func at(hour: Int) -> Self {
        switch hour {
        case 6..<9: .morning
        case 9..<12: .work
        case 12..<14: .noon
        case 14..<18: .afternoon
        case 18..<21: .evening
        default: .night
        }
    }

    public var collection: String {
        switch self {
        case .morning: "blessings"
        case .work: "resolve"
        case .noon: "moment"
        case .afternoon: "busy"
        case .evening: "thanks"
        case .night: "bedtime"
        }
    }
}

public extension AudioCollection {
    static let listening: [AudioCollection] = [
        .init(id: "bedtime", title: "Peace Before Sleep", subtitle: "Let the day come to a close.",
              tracks: [.init(.prayer,"psalm-121"), .init(.prayer,"psalm-3"), .init(.prayer,"psalm-4"),
                       .init(.prayer,"peace-en"), .init(.guided,"peace-en")]),
        .init(id: "blessings", title: "Morning Blessings", subtitle: "Begin with a prayer of gratitude.",
              tracks: [.init(.prayer,"psalm-143"), .init(.prayer,"psalm-90"), .init(.prayer,"gratitude-en")]),
        .init(id: "moment", title: "A Quiet Moment", subtitle: "Pause and take a breath.",
              tracks: [.init(.prayer,"anxiety-en"), .init(.prayer,"psalm-4"), .init(.prayer,"peace-en")]),
        .init(id: "resolve", title: "Strength for Today", subtitle: "Find courage for the next step.",
              tracks: [.init(.prayer,"strength-en"), .init(.prayer,"psalm-3"), .init(.prayer,"psalm-121")]),
        .init(id: "busy", title: "Peace in Busy Days", subtitle: "Make room for peace.",
              tracks: [.init(.prayer,"psalm-141"), .init(.prayer,"psalm-19"), .init(.prayer,"peace-en")]),
        .init(id: "thanks", title: "Evening Gratitude", subtitle: "Recall one kindness today.",
              tracks: [.init(.prayer,"gratitude-en"), .init(.prayer,"psalm-133"), .init(.prayer,"psalm-121")]),
        .init(id: "still", title: "A Moment of Peace", subtitle: "Reflect on John 14:27.",
              tracks: [.init(.guided,"peace-en")])
    ]

    /// Explicit mood and time outrank inferred preferences. Stable ties avoid shuffling on redraw.
    static func ranked(window: ListeningWindow, mood: Topic?, favorites: Set<String>,
                       recent: [String: Double], durations: [String: Double]) -> [AudioCollection] {
        let pick: String
        switch mood {
        case .anxiety, .grief, .doubt: pick = "moment"
        case .peace, .strength: pick = "bedtime"
        case .gratitude, .love: pick = "thanks"
        case .purpose, .guidance: pick = "blessings"
        case .hope, .worth: pick = "resolve"
        case .forgiveness: pick = "busy"
        case nil: pick = window.collection
        }
        let typical = recent.values.reduce(0, +) / Double(max(1, recent.count))
        func score(_ item: AudioCollection) -> Double {
            var points: Double = item.id == pick ? 100 : (item.id == window.collection ? 45 : 0)
            let keys = Set(item.tracks.map(\.key))
            points += Double(keys.intersection(favorites).count) * 4
            for track in item.tracks { points += min(3, (recent[track.id] ?? 0) / 20) }
            if typical > 0, let length = durations[item.id] {
                points += 3 / (1 + abs(typical - length) / 60)
            }
            return points
        }
        return listening.sorted { score($0) > score($1) }
    }
}

public struct ListeningRoutine: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID()
    public var name: String
    public var hour: Int
    public var minute: Int
    public var days: Set<Int>
    public var collectionID: String
    public var enabled: Bool

    public init(name: String, hour: Int, minute: Int, days: Set<Int> = Set(1...7),
                collectionID: String, enabled: Bool = false) {
        self.name = name
        self.hour = hour
        self.minute = minute
        self.days = days
        self.collectionID = collectionID
        self.enabled = enabled
    }

    /// Sunday is 1 in the Gregorian calendar. An everyday routine needs just one request.
    public var schedule: [DateComponents] {
        guard enabled, (0..<24).contains(hour), (0..<60).contains(minute),
              !days.isEmpty, days.isSubset(of: Set(1...7)) else { return [] }
        let time = DateComponents(hour: hour, minute: minute)
        if days.count == 7 { return [time] }
        return days.sorted().map { var date = time; date.weekday = $0; return date }
    }
}
