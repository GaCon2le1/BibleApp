import Foundation
import AppIntents

/// Only public playback information goes to the extension. A paused countdown
/// contains no moving date. The system advances a running one between updates.
nonisolated struct PrayerActivityState: Codable, Hashable {
    enum Action: String, Codable {
        case play, pause, back, forward, pray, replay, nextLine, extend, endSounds
    }

    static let extensionSeconds = 10 * 60
    static let extendThreshold = 60 * 60 - extensionSeconds

    let sessionID: String
    let phase: String
    let reference: String
    let symbol: String
    let shortcut: Action?
    let sleeping: Bool
    let remaining: Int
    let deadline: Date?

    var resting: Bool { shortcut == nil }
    var url: URL? { URL(string: "bibleapp://prayer/" + sessionID) }
}

/// AudioPlaybackIntent is dispatched in the app process where AVPlayer lives.
/// Identifiers bind a tap to its original session, even for the same recording.
struct PrayerPlaybackIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Control prayer audio"
    static let isDiscoverable = false

    @Parameter(title: "Session") var sessionID: String
    @Parameter(title: "Action") var action: String

    init() {}

    init(_ action: PrayerActivityState.Action, sessionID: String) {
        self.sessionID = sessionID
        self.action = action.rawValue
    }

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET_EXTENSION
        if let command = PrayerActivityState.Action(rawValue: action) {
            AudioPlayer.shared.performPrayerAction(command, sessionID: sessionID)
            await LyricsActivityController.shared.flush()
        }
        #endif
        return .result()
    }
}
