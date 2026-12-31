import BibleFeedKit
import SwiftData
import Foundation

@Model final class PersonalPlaylist {
    @Attribute(.unique) var uuid: UUID
    var title: String
    var created: Date
    var trackIDs: [String]

    init(title: String, tracks: [PlaylistTrack] = []) {
        uuid = UUID()
        self.title = title
        created = .now
        trackIDs = PlaylistTrack.merging([], with: tracks)
    }

    var tracks: [PlaylistTrack] { trackIDs.compactMap(PlaylistTrack.init(id:)) }
}

extension AudioCollection {
    var scene: PrayerScene {
        switch id {
        case "peace", "moment", "busy", "still": .sea
        case "morning", "gratitude", "blessings", "resolve": .dawn
        case "sleep", "bedtime", "thanks": .night
        case "grief": .rain
        case "grace": .sky
        default: .forest
        }
    }
}

extension ListeningLink {
    var playlistTrack: PlaylistTrack? {
        PlaylistTrack.Kind(rawValue: kind.rawValue).map { PlaylistTrack($0, key) }
    }
}

extension PlaylistTrack {
    var recording: PrayerRecording? {
        PrayerRecording.catalog.values.first { $0.episode.id == key }
            ?? PrayerRecording.psalms.first { $0.episode.id == key }
    }

    var episode: Episode? {
        EpisodeLibrary.shared.episodes.first { $0.id == key }
    }

    var availableOffline: Bool {
        if let chapterID { return ChapterDownloads.shared.saved[chapterID] != nil }
        if kind == .episode { return episode.flatMap { EpisodeStore.audioSource(for: $0) }?.isRemote == false }
        return true
    }

    func metadata(_ library: ScriptureStore) -> (title: String, subtitle: String) {
        switch kind {
        case .chapter, .verse:
            if let verse = library.verse(key, translation: .kjv) {
                return (kind == .verse ? verse.reference : verse.chapterTitle, availableOffline ? "KJV · Offline" : "KJV · Streaming")
            }
        case .prayer, .guided:
            if let recording {
                let label = kind == .guided ? "Guided" : recording.psalm == nil ? "Prayer" : recording.episode.subtitle
                let length = kind == .guided ? recording.episode.durationSeconds : recording.quickDuration
                return (recording.title, label + " · " + PlaybackTime.format(length))
            }
        case .daily:
            if let session = DailySession(key: key) {
                return (session.title, "\(session.period.label) · \(session.period.minutes) min")
            }
        case .episode:
            if let episode { return (episode.title, episode.subtitle) }
        }
        return ("Recording unavailable", key)
    }
}
