import Foundation

/// One verse as the widget shows it.
struct WidgetVerse: Codable, Equatable, Hashable {
    let id: String
    let reference: String
    let text: String

    var url: URL { URL(string: "bibleapp://verse/\(id)")! }

    static let fallback = WidgetVerse(
        id: "PSA.46.1",
        reference: "Psalm 46:1",
        text: "God is our refuge and strength, a very present help in trouble.")
}

/// A mood the widget can switch to, with the verses it cycles through.
struct WidgetMood: Codable, Equatable {
    let raw: String
    let title: String
    let eyebrow: String
    let verses: [WidgetVerse]

    var face: String { "mood-\(raw)" }
}

/// The verse of the day from `start` until the next day's verse.
struct WidgetDay: Codable, Equatable {
    let start: Date
    let verse: WidgetVerse
}

/// Everything the widget needs to draw and react to taps without the app.
/// Written by the app, read by the widget extension through the App Group.
struct VerseWidgetPayload: Codable, Equatable {
    /// The current verse day first, then the next ones, so the timeline can
    /// switch verses at the user's chosen time with the app closed.
    let days: [WidgetDay]
    /// All moods, the six shown on the large widget first.
    let moods: [WidgetMood]
    let featuredCount: Int
    let translation: String
    let streak: Int
    let isActiveToday: Bool
    let savedIDs: Set<String>
    let written: Date

    var featured: ArraySlice<WidgetMood> { moods.prefix(featuredCount) }

    func mood(_ raw: String?) -> WidgetMood? {
        guard let raw else { return nil }
        return moods.first { $0.raw == raw }
    }

    /// The verse day that contains `date`.
    func day(at date: Date) -> WidgetDay? {
        days.last { $0.start <= date } ?? days.first
    }

    /// Start of the verse day showing now, or today's midnight before any payload.
    static func currentDayStart(at date: Date = .now) -> Date {
        loadPayloadStart(at: date) ?? Calendar.current.startOfDay(for: date)
    }

    private static func loadPayloadStart(at date: Date) -> Date? {
        VerseWidgetStore.loadPayload()?.day(at: date)?.start
    }

    static let fallback = VerseWidgetPayload(
        days: [WidgetDay(start: .distantPast, verse: .fallback)],
        moods: [], featuredCount: 0, translation: "KJV",
        streak: 0, isActiveToday: false, savedIDs: [], written: .distantPast)
}

/// What the user changed on the widget: a mood, another verse, or "read".
/// The widget writes it; the app picks it up the next time it runs.
struct WidgetSelection: Codable, Equatable {
    /// Start of the verse day the selection belongs to. Ignored on any other day.
    var dayStart: Date
    var mood: String?
    var offset: Int
    var isRead: Bool
    var updated: Date
    /// True once the app has applied it, so a later app change wins.
    var isFromWidget: Bool
}

enum VerseWidgetStore {
    static let groupID = "group.com.trailbyte.bible.widget"
    private static let payloadKey = "verseWidgetPayload.v2"
    private static let selectionKey = "verseWidgetSelection"
    private static let overridesKey = "verseWidgetSavedOverrides"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: groupID) }

    static func loadPayload() -> VerseWidgetPayload? {
        guard let data = defaults?.data(forKey: payloadKey) else { return nil }
        return try? JSONDecoder().decode(VerseWidgetPayload.self, from: data)
    }

    static func save(_ payload: VerseWidgetPayload) {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        defaults?.set(data, forKey: payloadKey)
    }

    static func loadSelection() -> WidgetSelection? {
        guard let data = defaults?.data(forKey: selectionKey) else { return nil }
        return try? JSONDecoder().decode(WidgetSelection.self, from: data)
    }

    static func save(_ selection: WidgetSelection) {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        defaults?.set(data, forKey: selectionKey)
    }

    /// Save/unsave requests made from the widget. The extension cannot write
    /// the app's SwiftData store, so the app applies these when it next runs.
    static func savedOverrides() -> [String: Bool] {
        defaults?.dictionary(forKey: overridesKey) as? [String: Bool] ?? [:]
    }

    static func setSavedOverride(_ id: String, saved: Bool) {
        var all = savedOverrides()
        all[id] = saved
        defaults?.set(all, forKey: overridesKey)
    }

    static func clearSavedOverrides() {
        defaults?.removeObject(forKey: overridesKey)
    }
}

/// The verse shown at a moment, after applying the widget selection.
struct ResolvedWidgetVerse: Equatable {
    let verse: WidgetVerse
    let mood: WidgetMood?
    let isSaved: Bool
    let isRead: Bool
    let streak: Int
    /// The mood list has more than one verse, so "another" makes sense.
    var canShowAnother: Bool { (mood?.verses.count ?? 0) > 1 }

    static func resolve(_ payload: VerseWidgetPayload,
                        selection: WidgetSelection?,
                        at date: Date) -> ResolvedWidgetVerse {
        let day = payload.day(at: date)
        // The app's "active today" only holds for the day it was written on.
        let isWrittenDay = day?.start == payload.days.first?.start
        let liveSelection = selection.flatMap { $0.dayStart == day?.start ? $0 : nil }

        var verse = day?.verse ?? .fallback
        var mood: WidgetMood?
        if let liveSelection, let picked = payload.mood(liveSelection.mood), !picked.verses.isEmpty {
            mood = picked
            verse = picked.verses[liveSelection.offset % picked.verses.count]
        }

        let wasActive = isWrittenDay && payload.isActiveToday
        let isRead = liveSelection?.isRead == true || wasActive
        // Picking a mood or marking read counts today before the app has run.
        let countsToday = !wasActive && (isRead || mood != nil)
        let saved = VerseWidgetStore.savedOverrides()[verse.id] ?? payload.savedIDs.contains(verse.id)
        return ResolvedWidgetVerse(verse: verse, mood: mood, isSaved: saved, isRead: isRead,
                                   streak: payload.streak + (countsToday ? 1 : 0))
    }
}
