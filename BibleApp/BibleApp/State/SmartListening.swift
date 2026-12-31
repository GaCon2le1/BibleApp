import BibleFeedKit
import Foundation
import Observation

@Observable final class SmartListening {
    static let shared = SmartListening()
    static let defaults: UserDefaults? = {
        guard BibleAppApp.isRunningUITests else { return .standard }
        return ProcessInfo.processInfo.environment["RIBBON_PLAYLIST_TEST"].flatMap(UUID.init(uuidString:))
            .flatMap { UserDefaults(suiteName: "ribbon.test." + $0.uuidString) }
    }()

    private let key = "ribbon.listening.bookmark"
    private(set) var saved: ListeningBookmark?
    private var otherFavorites = Set(defaults?.stringArray(forKey: "ribbon.listening.favorites") ?? [])
    var bedtime = false
    var fade = defaults?.object(forKey: "ribbon.listening.fade") as? Bool ?? true {
        didSet { Self.defaults?.set(fade, forKey: "ribbon.listening.fade") }
    }

    private init() {
        if let data = Self.defaults?.data(forKey: key),
           let mark = try? JSONDecoder().decode(ListeningBookmark.self, from: data), mark.run != nil {
            saved = mark
        }
    }

    // A hidden episode stays on disk but must not reopen the legacy player.
    var resumable: ListeningBookmark? {
        guard let saved, let run = saved.run else { return nil }
        if !FeatureFlags.legacyAudioLibrary && run.tracks.contains(where: { $0.kind == .episode }) { return nil }
        return saved
    }

    func save(_ value: ListeningBookmark?) {
        guard saved != value else { return }
        saved = value
        if let value {
            Self.defaults?.set(try? JSONEncoder().encode(value), forKey: key)
        } else { Self.defaults?.removeObject(forKey: key) }
    }

    func isFavorite(_ item: PlaylistTrack) -> Bool {
        if let recording = item.recording { return PrayerShelf.shared.isFavorite(recording) }
        return otherFavorites.contains(item.id)
    }

    func toggle(_ item: PlaylistTrack) {
        if let recording = item.recording { PrayerShelf.shared.toggle(recording); return }
        if !otherFavorites.insert(item.id).inserted { otherFavorites.remove(item.id) }
        Self.defaults?.set(Array(otherFavorites), forKey: "ribbon.listening.favorites")
    }

    var favorites: [PlaylistTrack] {
        let saved = PrayerRecording.psalms + PrayerRecording.catalog.values.sorted { $0.title < $1.title }
        return saved.filter { PrayerShelf.shared.isFavorite($0) }.map { PlaylistTrack(.prayer, $0.episode.id) }
            + otherFavorites.sorted().compactMap(PlaylistTrack.init(id:))
    }
}

extension AudioCollection {
    static let routineChoices = listening + catalog
    static func find(_ id: String) -> Self? { routineChoices.first { $0.id == id } }
    var listeningDuration: Double? {
        var duration = 0.0
        for track in tracks {
            if let recording = track.recording {
                duration += track.kind == .guided ? recording.episode.durationSeconds :
                    recording.timeline.quick.upperBound - recording.timeline.quick.lowerBound
            } else if track.kind == .daily, let session = DailySession(key: track.key) {
                duration += session.plan.duration
            } else { return nil }
        }
        return duration
    }

    var detail: String {
        let count = tracks.count == 1 ? "Guided reflection" : "\(tracks.count) tracks"
        return count + (listeningDuration.map { " · " + PlaybackTime.format($0) } ?? " · KJV")
    }

    func start() {
        guard let run = PlaylistRun(title: title, tracks: tracks) else { return }
        AudioPlayer.shared.startPlaylist(run, bedtime: true)
    }
}
