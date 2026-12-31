import BibleFeedKit
import Foundation
import Observation

/// A bounded, device-local library. The 12 possible playheads are independent
/// of the general Audio library even though both play the same recordings.
@Observable final class PrayerShelf {
    static let shared = PrayerShelf()
    private let key = "prayer.library.v1"
    private let defaults: UserDefaults?
    private let psalmKey = "prayer.psalms.v1"
    private(set) var savedPsalms: Set<String> = []
    private(set) var library: PrayerLibrary {
        didSet {
            guard library != oldValue, let defaults, let data = try? JSONEncoder().encode(library) else { return }
            defaults.set(data, forKey: key)
        }
    }

    private init() {
        if BibleAppApp.isRunningUITests {
            // Only the persistence test shares an isolated suite across launches.
            let token = ProcessInfo.processInfo.environment["RIBBON_PRAYER_TEST_SUITE"]
            defaults = token.flatMap(UUID.init(uuidString:)).flatMap {
                UserDefaults(suiteName: "test.prayer." + $0.uuidString)
            }
        } else {
            defaults = .standard
        }
        savedPsalms = Set(defaults?.stringArray(forKey: psalmKey) ?? [])
        library = defaults?.data(forKey: key).flatMap { try? JSONDecoder().decode(PrayerLibrary.self, from: $0) }
            ?? PrayerLibrary()
    }

    func isFavorite(_ recording: PrayerRecording) -> Bool {
        recording.psalm == nil ? library.favorites.contains(recording.mood.topic) :
            savedPsalms.contains(recording.episode.id)
    }

    func toggle(_ recording: PrayerRecording) {
        guard recording.psalm != nil else { library.toggleFavorite(recording.mood.topic); return }
        if !savedPsalms.insert(recording.episode.id).inserted { savedPsalms.remove(recording.episode.id) }
        defaults?.set(Array(savedPsalms), forKey: psalmKey)
    }

    func bookmark(_ recording: PrayerRecording) -> PrayerLibrary.Bookmark? {
        library.bookmark(for: recording.mood.topic, duration: recording.episode.durationSeconds)
    }

    var latest: PrayerRecording? {
        for point in library.bookmarks {
            if let recording = PrayerRecording.catalog[point.topic], bookmark(recording) != nil { return recording }
        }
        return nil
    }

    func start(_ session: PrayerSession) {
        if let journey = session.journey { library.select(journey) }
    }

    func save(_ session: PrayerSession, elapsed: Double) {
        guard !session.quick else { return }
        library.record(session.recording.mood.topic, seconds: elapsed, duration: session.duration,
                       journey: session.journey, quick: false)
    }

    func finish(_ session: PrayerSession) {
        if let journey = session.journey {
            library.amen(session.recording.mood.topic, in: journey, on: session.date)
        }
    }
}
