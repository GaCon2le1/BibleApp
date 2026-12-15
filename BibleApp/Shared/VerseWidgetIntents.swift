import AppIntents
import WidgetKit

/// The widget's settings in Edit Widget.
nonisolated struct VerseWidgetConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Verse"
    static let description = IntentDescription("Today's verse, changing with your mood.")

    @Parameter(title: "Theme", default: .dawn)
    var theme: WidgetTheme

    init() {}

    init(theme: WidgetTheme) {
        self.theme = theme
    }
}

/// Tapped from the widget's bookmark button. Runs in the widget extension, so
/// it only records the request; the app applies it to `UserState` later.
nonisolated struct ToggleVerseSavedIntent: AppIntent {
    static let title: LocalizedStringResource = "Save Verse"
    static let isDiscoverable = false

    @Parameter(title: "Verse ID") var verseID: String
    @Parameter(title: "Saved") var saved: Bool

    init() {}

    init(verseID: String, saved: Bool) {
        self.verseID = verseID
        self.saved = saved
    }

    func perform() async throws -> some IntentResult {
        VerseWidgetStore.setSavedOverride(verseID, saved: saved)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// A mood chip on the large widget. Tapping the picked mood again goes back
/// to the verse of the day.
nonisolated struct SelectWidgetMoodIntent: AppIntent {
    static let title: LocalizedStringResource = "Pick Mood"
    static let isDiscoverable = false

    @Parameter(title: "Mood") var mood: String

    init() {}

    init(mood: String) {
        self.mood = mood
    }

    func perform() async throws -> some IntentResult {
        WidgetSelectionEditor.update { selection in
            if selection.mood == mood {
                selection.mood = nil
            } else {
                selection.mood = mood
            }
            selection.offset = 0
        }
        return .result()
    }
}

/// "Another verse" for the picked mood.
nonisolated struct NextWidgetVerseIntent: AppIntent {
    static let title: LocalizedStringResource = "Another Verse"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        WidgetSelectionEditor.update { $0.offset += 1 }
        return .result()
    }
}

/// "Mark as read": counts today toward the streak without opening the app.
nonisolated struct MarkWidgetReadIntent: AppIntent {
    static let title: LocalizedStringResource = "Mark as Read"
    static let isDiscoverable = false

    init() {}

    func perform() async throws -> some IntentResult {
        WidgetSelectionEditor.update { $0.isRead = true }
        return .result()
    }
}

nonisolated enum WidgetSelectionEditor {
    /// Edits the selection for the verse day showing now, starting fresh when
    /// the stored one belongs to another day, then redraws the widgets.
    static func update(_ change: (inout WidgetSelection) -> Void) {
        let dayStart = VerseWidgetPayload.currentDayStart()
        var selection = VerseWidgetStore.loadSelection().flatMap { $0.dayStart == dayStart ? $0 : nil }
            ?? WidgetSelection(dayStart: dayStart, mood: nil, offset: 0, isRead: false,
                               updated: .now, isFromWidget: true)
        change(&selection)
        selection.updated = .now
        selection.isFromWidget = true
        VerseWidgetStore.save(selection)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
