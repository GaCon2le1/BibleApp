import Foundation

/// How far into each episode the listener got, in seconds. Written every few
/// seconds while playing, so it lives in `UserDefaults` rather than SwiftData.
struct PlaybackProgressStore {
    private let defaults: UserDefaults?
    private var temporary: [String: Double] = [:]
    private let key = "audio.positions"

    init(defaults: UserDefaults = .standard) {
        self.defaults = BibleAppApp.isRunningUITests ? nil : defaults
    }

    func position(for episodeID: String) -> Double? {
        positions[episodeID]
    }

    mutating func save(_ seconds: Double, for episodeID: String) {
        guard let defaults else { temporary[episodeID] = seconds; return }
        var all = positions
        all[episodeID] = seconds
        defaults.set(all, forKey: key)
    }

    private var positions: [String: Double] {
        defaults?.dictionary(forKey: key) as? [String: Double] ?? temporary
    }
}
