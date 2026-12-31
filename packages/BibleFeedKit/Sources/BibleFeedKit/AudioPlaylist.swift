import Foundation

/// Persist catalog references only. A playlist never owns a recording.
public struct PlaylistTrack: Identifiable, Hashable, Sendable {
    public enum Kind: String, Sendable {
        case prayer, guided, daily, chapter, verse, episode
    }
    public let kind: Kind
    public let key: String
    public var id: String { kind.rawValue + ":" + key }

    public init(_ kind: Kind, _ key: String) {
        self.kind = kind
        self.key = key
    }

    public init?(id: String) {
        guard let end = id.firstIndex(of: ":"), let kind = Kind(rawValue: String(id[..<end])) else { return nil }
        let key = String(id[id.index(after: end)...])
        guard !key.isEmpty else { return nil }
        self.init(kind, key)
    }

    public var chapterID: String? {
        if kind == .chapter { return key }
        guard kind == .verse, let end = key.lastIndex(of: ".") else { return nil }
        return String(key[..<end]) + ".1"
    }

    public static func merging(_ ids: [String], with tracks: [Self]) -> [String] {
        var seen = Set<String>()
        return (ids + tracks.map(\.id)).filter { seen.insert($0).inserted }
    }

    public static func name(_ input: String, excluding taken: [String]) -> String? {
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !taken.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else { return nil }
        return name
    }
}

/// Edits to the source list are applied the next time it is started.
public struct PlaylistRun: Sendable {
    public let title: String
    public let tracks: [PlaylistTrack]
    public private(set) var index: Int
    public var current: PlaylistTrack { tracks[index] }

    public init?(title: String, tracks: [PlaylistTrack], start: Int = 0) {
        guard tracks.indices.contains(start) else { return nil }
        self.title = title
        self.tracks = tracks
        self.index = start
    }

    public func selecting(_ destination: Int) -> Self? {
        guard tracks.indices.contains(destination) else { return nil }
        var result = self
        result.index = destination
        return result
    }

    public var next: Self? { selecting(index + 1) }
    public var previous: Self? { selecting(index - 1) }
}

public struct AudioCollection: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let tracks: [PlaylistTrack]

    public static let catalog: [Self] = [
        .init(id: "peace", title: "When worry returns", subtitle: "Let go of one worry at a time.",
              tracks: [.init(.prayer, "anxiety-en"), .init(.prayer, "psalm-4"), .init(.daily, "midday.peace")]),
        .init(id: "morning", title: "Before the day begins", subtitle: "Bring one decision into prayer.",
              tracks: [.init(.prayer, "psalm-143"), .init(.daily, "morning.guidance"), .init(.prayer, "psalm-90")]),
        .init(id: "sleep", title: "Through the night", subtitle: "Settle into rest with the Psalms.",
              tracks: [.init(.prayer, "psalm-3"), .init(.prayer, "psalm-4"), .init(.daily, "bedtime.peace")]),
        .init(id: "family", title: "For those I love", subtitle: "Pray for someone close to you.",
              tracks: [.init(.prayer, "psalm-121"), .init(.guided, "love-en"), .init(.prayer, "psalm-133")]),
        .init(id: "grief", title: "When I miss you", subtitle: "Make room for grief and hope.",
              tracks: [.init(.prayer, "grief-en"), .init(.chapter, "PSA.23.1"), .init(.daily, "evening.hope")]),
        .init(id: "grace", title: "After a hard conversation", subtitle: "Find words for a new beginning.",
              tracks: [.init(.prayer, "psalm-141"), .init(.guided, "forgiveness-en"), .init(.prayer, "psalm-19")]),
        .init(id: "gratitude", title: "Small mercies", subtitle: "Remember the good in today.",
              tracks: [.init(.prayer, "gratitude-en"), .init(.chapter, "PSA.100.1"), .init(.daily, "evening.gratitude")]),
        .init(id: "strength", title: "When strength runs low", subtitle: "A quiet pause before the next step.",
              tracks: [.init(.prayer, "strength-en"), .init(.chapter, "ISA.40.1"), .init(.prayer, "hope-en")])
    ]
}
