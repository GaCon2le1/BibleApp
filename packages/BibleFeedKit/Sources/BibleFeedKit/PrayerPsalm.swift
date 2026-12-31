import Foundation

/// Standalone readings have no introduction, guided pauses or closing segment.
public struct PrayerPsalm: Decodable, Sendable {
    public let episode: Episode
    public let topic: Topic
    public let collection: String
    public let prayer: String
    public let verseID: String
    public let lines: [TranscriptLine]
}
