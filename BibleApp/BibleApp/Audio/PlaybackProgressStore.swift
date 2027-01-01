import Foundation

/// How far into each episode the listener got, in seconds. Written every few
/// seconds while playing, so it lives in `UserDefaults` rather than SwiftData.
struct PlaybackProgressStore {
    private let defaults: UserDefaults?
    private var temporary: [String: Double] = [:]
    private let key = "audio.positions"

    init(defaults: UserDefaults = .standard) {
        if BibleAppApp.isRunningUITests {
            if ProcessInfo.processInfo.arguments.contains("-ribbonPersistAudioPosition"),
               let suite = ProcessInfo.processInfo.environment["RIBBON_PLAYLIST_TEST"] {
                self.defaults = UserDefaults(suiteName: "ribbon.playback.tests." + suite)
            } else {
                self.defaults = nil
            }
        } else {
            self.defaults = defaults
        }
    }

    func position(for episodeID: String) -> Double? {
        positions[episodeID]
    }

    mutating func save(_ seconds: Double, for episodeID: String) {
        guard seconds.isFinite, seconds >= 0 else { return }
        guard let defaults else { temporary[episodeID] = seconds; return }
        var all = positions
        guard all[episodeID] != seconds else { return }
        all[episodeID] = seconds
        defaults.set(all, forKey: key)
    }

    private var positions: [String: Double] {
        defaults?.dictionary(forKey: key) as? [String: Double] ?? temporary
    }
}
