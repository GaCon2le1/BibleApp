import Foundation

/// Where an episode's audio or transcript is read from.
public enum EpisodeSource: Equatable, Sendable {
    /// A file on this device: a download, or one bundled with the app.
    case local(URL)
    /// A file to stream or fetch from the server.
    case remote(URL)

    public var url: URL {
        switch self {
        case .local(let url), .remote(let url): url
        }
    }

    public var isRemote: Bool {
        if case .remote = self { true } else { false }
    }

    /// Picks where to read `path` from: a download first, then a copy
    /// bundled in the app, then `base` + `path` on the server. Nil if none
    /// of them applies.
    public static func resolve(path: String, base: URL?, downloaded: URL?, bundled: URL?) -> EpisodeSource? {
        if let downloaded { return .local(downloaded) }
        if let bundled { return .local(bundled) }
        guard let base else { return nil }
        return .remote(base.appending(path: path))
    }
}

extension EpisodeCatalog {
    /// The first of `candidates` that decodes to at least one episode, so a
    /// missing, broken or empty list falls through to the next. Empty if none
    /// is usable.
    public static func firstValid(_ candidates: [Data?]) -> [Episode] {
        for case let data? in candidates {
            if let episodes = try? decode(data), !episodes.isEmpty {
                return episodes
            }
        }
        return []
    }
}
