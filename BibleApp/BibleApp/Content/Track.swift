import FirebaseAnalytics

/// Every analytics event the app sends. Names are fixed and one per action;
/// what varies (which mood, which book) goes in parameters.
enum Track {
    static func onboardingComplete() { log("onboarding_complete") }
    static func moodSelect(_ mood: String) { log("mood_select", ["mood": mood]) }
    static func verseSave(saved: Bool) { log("verse_save", ["saved": saved ? 1 : 0]) }
    static func chapterOpen(book: String, chapter: Int) { log("chapter_open", ["book": book, "chapter": chapter]) }
    static func chapterComplete(book: String, chapter: Int) { log("chapter_complete", ["book": book, "chapter": chapter]) }
    static func translationChange(_ translation: String) { log("translation_change", ["translation": translation]) }
    static func shareOpen(source: String) { log("share_open", ["source": source]) }
    static func shareImage(format: String, theme: String) { log("share_image", ["format": format, "theme": theme]) }
    static func verseCopy(source: String) { log("verse_copy", ["source": source]) }
    static func reminderToggle(on: Bool) { log("reminder_toggle", ["on": on ? 1 : 0]) }
    static func widgetGuideOpen(source: String) { log("widget_guide_open", ["source": source]) }
    static func reviewPrompt() { log("review_prompt") }
    static func widgetAdded(family: String) { log("widget_added", ["family": family]) }

    /// Lets the funnel split people with a widget on screen from those without.
    static func setHasWidget(_ has: Bool) {
        guard !BibleAppApp.isRunningUITests else { return }
        Analytics.setUserProperty(has ? "yes" : "no", forName: "has_widget")
    }

    private static func log(_ name: String, _ parameters: [String: Any]? = nil) {
        guard !BibleAppApp.isRunningUITests else { return }
        Analytics.logEvent(name, parameters: parameters)
    }
}
