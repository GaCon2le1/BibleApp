import Foundation

/// One listenable audio episode, streamed from the server or bundled with the app.
public struct Episode: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    /// Audio file name including its extension, e.g. "test.m4a". Flat: it is
    /// the path under the server's base URL and the name of the bundled or
    /// downloaded copy.
    public let file: String
    public let durationSeconds: Double
    /// File name of the karaoke transcript, if the episode has one. Same rules
    /// as `file`.
    public let transcript: String?

    public init(id: String, title: String, subtitle: String, file: String,
                durationSeconds: Double, transcript: String? = nil) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.file = file
        self.durationSeconds = durationSeconds
        self.transcript = transcript
    }
}

/// Reads `episodes.json`: `{"episodes": [Episode]}`.
public enum EpisodeCatalog {
    private struct Root: Decodable {
        let episodes: [Episode]
    }

    public static func decode(_ data: Data) throws -> [Episode] {
        try JSONDecoder().decode(Root.self, from: data).episodes
    }
}
