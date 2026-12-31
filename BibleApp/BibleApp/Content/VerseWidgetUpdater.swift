import Foundation
import WidgetKit
import BibleFeedKit

/// The verse day starts at the time picked in Settings ("New verse at"),
/// not at midnight.
enum VerseDay {
    static var verseTime: TimeInterval {
        UserDefaults.standard.object(forKey: SettingsKeys.verseTime) as? Double ?? 7 * 3600
    }

    /// A date whose calendar day names the verse showing at `date`.
    static func dayDate(at date: Date = .now) -> Date {
        date.addingTimeInterval(-verseTime)
    }

    /// When the verse showing at `date` appeared.
    static func start(at date: Date = .now, calendar: Calendar = .current) -> Date {
        let day = calendar.startOfDay(for: dayDate(at: date))
        let minutes = Int(verseTime / 60)
        return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) ?? day
    }
}

enum VerseWidgetUpdater {
    private static let versesPerMood = 5
    private static let daysAhead = 3
    /// Reminders go a week ahead, so they keep coming if the app isn't opened.
    private static let reminderDays = 7

    /// Applies taps made on the widget, then writes what the widget needs for
    /// the next few days and reloads it. Leaves the old data if text fails to load.
    static func refresh(store: ContentStore, state: UserState) async {
        guard !store.index.isEmpty else { return }
        applyWidgetSaves(to: state)
        applyWidgetSelection(to: state)

        let calendar = Calendar.current
        let firstStart = VerseDay.start()
        let starts = (0..<reminderDays).compactMap { calendar.date(byAdding: .day, value: $0, to: firstStart) }
        let dayEntries = starts.compactMap { start in
            VerseOfTheDay.entry(in: store.index, on: VerseDay.dayDate(at: start)).map { (start, $0) }
        }

        let currentMood = state.todaysMood.flatMap(Mood.init(rawValue:))
        let moods = Mood.featured + Mood.allCases.filter { !Mood.featured.contains($0) }
        let moodEntries: [(Mood, [VerseIndexEntry])] = moods.map { mood in
            var list = (0..<versesPerMood).compactMap {
                MoodVerse.entry(for: mood, in: store.index, on: .now, offset: $0)
            }
            // The verse picked in the app comes first, so the widget matches Today.
            if mood == currentMood, let id = state.todaysMoodVerseID, let picked = store.entry(for: id) {
                list.removeAll { $0.id == id }
                list.insert(picked, at: 0)
            }
            return (mood, uniqued(list))
        }

        let ids = Set(dayEntries.map(\.1.id) + moodEntries.flatMap { $0.1.map(\.id) })
        let content = await store.content(for: Array(ids))
        let translation = state.preferredTranslation
        func widgetVerse(_ entry: VerseIndexEntry) -> WidgetVerse? {
            guard let text = content[entry.id]?.translations[translation]?.displayText
                    ?? content[entry.id]?.translations[.kjv]?.displayText,
                  !text.isEmpty else { return nil }
            return WidgetVerse(id: entry.id, reference: entry.reference, text: text)
        }

        let allDays = dayEntries.compactMap { start, entry in widgetVerse(entry).map { WidgetDay(start: start, verse: $0) } }
        await DailyReminder.schedule(allDays.map { DailyReminder.Day(start: $0.start, reference: $0.verse.reference, text: $0.verse.text) })
        let days = Array(allDays.prefix(daysAhead))
        guard !days.isEmpty else { return }
        let widgetMoods = moodEntries.map { mood, entries in
            WidgetMood(raw: mood.rawValue, title: mood.title, eyebrow: mood.eyebrow,
                       verses: entries.compactMap(widgetVerse))
        }

        VerseWidgetStore.save(VerseWidgetPayload(days: days,
                                                 moods: widgetMoods,
                                                 featuredCount: Mood.featured.count,
                                                 translation: translation.rawValue,
                                                 streak: state.streak,
                                                 isActiveToday: state.isActiveToday,
                                                 savedIDs: state.savedSet.intersection(ids),
                                                 written: .now))
        let previous = VerseWidgetStore.loadSelection()
        VerseWidgetStore.save(WidgetSelection(dayStart: firstStart,
                                              mood: state.todaysMood,
                                              offset: 0,
                                              isRead: previous?.dayStart == firstStart && previous?.isRead == true,
                                              updated: .now,
                                              isFromWidget: false))
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Applies save/unsave taps made on the widget to the app's own state.
    private static func applyWidgetSaves(to state: UserState) {
        let overrides = VerseWidgetStore.savedOverrides()
        guard !overrides.isEmpty else { return }
        for (id, wanted) in overrides where state.savedSet.contains(id) != wanted {
            state.toggleSaved(id)
        }
        VerseWidgetStore.clearSavedOverrides()
    }

    /// Applies a mood, "another verse" or "read" tapped on the widget today.
    private static func applyWidgetSelection(to state: UserState) {
        guard let selection = VerseWidgetStore.loadSelection(), selection.isFromWidget,
              selection.dayStart == VerseDay.start(),
              let payload = VerseWidgetStore.loadPayload() else { return }

        if selection.isRead { state.markActiveToday() }

        if let mood = payload.mood(selection.mood), !mood.verses.isEmpty {
            let verse = mood.verses[selection.offset % mood.verses.count]
            if state.todaysMood != mood.raw || state.todaysMoodVerseID != verse.id {
                state.setMood(mood.raw, verseID: verse.id)
            }
        } else if selection.mood == nil, state.todaysMood != nil,
                  selection.updated > (state.moodDate ?? .distantPast) {
            state.setMood(nil, verseID: nil)
        }
    }

    private static func uniqued(_ entries: [VerseIndexEntry]) -> [VerseIndexEntry] {
        var seen = Set<String>()
        return entries.filter { seen.insert($0.id).inserted }
    }
}
