import BibleFeedKit
import Foundation
import Observation
import WidgetKit

@Observable final class PrayerInsights {
    static let shared = PrayerInsights()
    private let key = "prayer.history.v1"
    private(set) var history: PrayerHistory

    private init() {
        let data = BibleAppApp.isRunningUITests ? nil : UserDefaults.standard.data(forKey: key)
        history = data.flatMap { try? JSONDecoder().decode(PrayerHistory.self, from: $0) } ?? PrayerHistory()
    }

    func record(seconds: Double, topic: Topic) {
        history.add(seconds: seconds, topic: topic, at: .now)
        save()
    }

    func finish(_ session: PrayerSession) {
        history.amen(session.feeling, at: .now)
        save()
        updateWidget()
    }

    private func save() {
        guard !BibleAppApp.isRunningUITests, let data = try? JSONEncoder().encode(history) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    func updateWidget() {
        guard !BibleAppApp.isRunningUITests else { return }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let days = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
            .filter { history.day($0).seconds >= 1 || history.day($0).completed > 0 }
        let snapshot = PrayerWidgetSnapshot(listenedDays: days, canResume: PrayerShelf.shared.latest != nil)
        guard PrayerWidgetSnapshot.shared != snapshot else { return }
        PrayerWidgetSnapshot.shared = snapshot
        WidgetCenter.shared.reloadTimelines(ofKind: PrayerWidgetSnapshot.kind)
    }
}
