import Foundation
import WidgetKit
import BibleFeedKit

enum VerseWidgetUpdater {
    static func refresh(verse: ScriptureVerse, state: UserState, store: ContentStore, scripture: ScriptureStore) {
        applyWidgetSaves(to: state)
        let saved = state.savedSet
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let readings = store.readings(for: state.topics)
        // The widget has no copy of the three editions. Supply a month of
        // entries so it can roll over at midnight while the app is closed.
        let schedule = (0...30).compactMap { offset -> VerseWidgetSnapshot? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let passage: ScriptureVerse
            if offset == 0 {
                passage = verse
            } else {
                guard let id = readings.verse(on: day),
                      let next = scripture.verse(id, translation: verse.translation) else { return nil }
                passage = next
            }
            return VerseWidgetSnapshot(id: passage.id,
                                       reference: "\(passage.reference) · \(passage.translation.rawValue)",
                                       text: passage.text, day: day, isSaved: saved.contains(passage.id))
        }
        guard !schedule.isEmpty, schedule != VerseWidgetStore.schedule() else { return }
        VerseWidgetStore.save(schedule)
        WidgetCenter.shared.reloadTimelines(ofKind: "VerseOfTheDay")
    }

    /// Applies save/unsave taps made on the widget to the app's own state.
    static func applyWidgetSaves(to state: UserState) {
        let overrides = VerseWidgetStore.savedOverrides()
        guard !overrides.isEmpty else { return }
        for (id, wanted) in overrides where state.savedSet.contains(id) != wanted {
            state.toggleSaved(id)
        }
        VerseWidgetStore.clearSavedOverrides()
    }
}
