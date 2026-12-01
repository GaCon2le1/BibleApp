import SwiftUI
import WidgetKit
import BibleFeedKit

private enum TodayRoute: Hashable {
    case settings
}

/// The Today tab: the verse on the widget, a mood check-in that swaps the
/// verse (and the widget), and a one-time prompt to add the widget.
struct TodayView: View {
    let store: ContentStore
    let state: UserState

    @State private var mood: Mood?
    @State private var moodOffset = 0
    @State private var moodVerseID: String?
    @State private var content: [String: VerseContent] = [:]
    @State private var isMoodPickerPresented = false
    @State private var isContextPresented = false
    @State private var isWidgetGuidePresented = false
    @State private var hasWidget = true

    private var verseOfTheDay: VerseIndexEntry? {
        VerseOfTheDay.entry(in: store.index, on: .now)
    }

    private var currentEntry: VerseIndexEntry? {
        if mood != nil, let moodVerseID, let entry = store.entry(for: moodVerseID) {
            return entry
        }
        return verseOfTheDay
    }

    private var currentText: String? {
        guard let id = currentEntry?.id, let verse = content[id] else { return nil }
        return verse.translations[state.preferredTranslation]?.displayText
            ?? verse.translations[.kjv]?.displayText
    }

    private var shownTranslation: Translation {
        guard let id = currentEntry?.id, let verse = content[id],
              verse.translations[state.preferredTranslation] == nil else { return state.preferredTranslation }
        return .kjv
    }

    private var showsWidgetPrompt: Bool {
        !hasWidget && !state.hasDismissedWidgetPrompt
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.eyebrow)
                        .kerning(1)
                        .textCase(.uppercase)
                        .foregroundStyle(Color.theme.textSecondary)
                        .padding(.bottom, -Spacing.s)

                    if let entry = currentEntry {
                        VerseHeroCard(eyebrow: mood?.eyebrow ?? "Verse of the day",
                                      text: currentText,
                                      reference: entry.reference,
                                      translation: shownTranslation.rawValue,
                                      isSaved: state.savedSet.contains(entry.id),
                                      onAnother: mood == nil ? nil : { showAnother() },
                                      onSave: { state.toggleSaved(entry.id) },
                                      onContext: { isContextPresented = true })
                    }

                    moodSection

                    if showsWidgetPrompt {
                        PromptCard(title: "Keep today's verse on your Lock Screen",
                                   message: "The widget changes with the mood you pick here.",
                                   actionTitle: "Show me how",
                                   action: { isWidgetGuidePresented = true },
                                   onDismiss: { withAnimation(.smooth) { state.hasDismissedWidgetPrompt = true } })
                        .transition(.opacity)
                    }
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.top, Spacing.xs)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
            .background(Color.theme.background.ignoresSafeArea())
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    StreakPill(days: state.streak)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: TodayRoute.settings) {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .settings: SettingsView(state: state)
                }
            }
            .sheet(isPresented: $isMoodPickerPresented) {
                MoodPickerSheet(selected: mood) { picked in
                    isMoodPickerPresented = false
                    select(picked)
                }
            }
            .sheet(isPresented: $isContextPresented) {
                if let entry = currentEntry {
                    VerseContextSheet(reference: entry.reference,
                                      text: currentText ?? "",
                                      translation: shownTranslation.rawValue,
                                      context: content[entry.id]?.context ?? "")
                }
            }
            .sheet(isPresented: $isWidgetGuidePresented) {
                WidgetGuideSheet(reference: currentEntry?.reference ?? "",
                                 text: currentText ?? "")
            }
            .sensoryFeedback(.selection, trigger: mood)
        }
        .task { restoreMood() }
        .task(id: currentEntry?.id) { await loadCurrent() }
        .task { await refreshWidgetPresence() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Task { await refreshWidgetPresence() }
        }
    }

    private var moodSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionHeader(title: "How are you today?",
                          actionTitle: "More",
                          action: { isMoodPickerPresented = true })
            FlowLayout(spacing: Spacing.s) {
                ForEach(chipMoods) { item in
                    MoodChip(title: item.title, isOn: mood == item) {
                        select(mood == item ? nil : item)
                    }
                }
            }
        }
    }

    /// The featured chips, plus the current mood when it was picked from "More".
    private var chipMoods: [Mood] {
        guard let mood, !Mood.featured.contains(mood) else { return Mood.featured }
        return Mood.featured + [mood]
    }

    private func select(_ newMood: Mood?) {
        withAnimation(.smooth(duration: 0.25)) {
            mood = newMood
            moodOffset = 0
            moodVerseID = newMood.flatMap {
                MoodVerse.entry(for: $0, in: store.index, on: .now, offset: 0)?.id
            }
        }
        state.setMood(newMood?.rawValue, verseID: moodVerseID)
        refreshWidget()
    }

    private func showAnother() {
        guard let mood else { return }
        withAnimation(.smooth(duration: 0.25)) {
            moodOffset += 1
            moodVerseID = MoodVerse.entry(for: mood, in: store.index, on: .now, offset: moodOffset)?.id
        }
        state.setMood(mood.rawValue, verseID: moodVerseID)
        refreshWidget()
    }

    private func restoreMood() {
        guard mood == nil, let raw = state.todaysMood, let saved = Mood(rawValue: raw) else { return }
        mood = saved
        moodVerseID = state.todaysMoodVerseID
    }

    private func loadCurrent() async {
        guard let id = currentEntry?.id, content[id] == nil else { return }
        let loaded = await store.content(for: [id])
        for (key, value) in loaded { content[key] = value }
    }

    private func refreshWidget() {
        Task { await VerseWidgetUpdater.refresh(store: store, state: state) }
    }

    private func refreshWidgetPresence() async {
        let configurations = await withCheckedContinuation { continuation in
            WidgetCenter.shared.getCurrentConfigurations { result in
                continuation.resume(returning: (try? result.get()) ?? [])
            }
        }
        hasWidget = !configurations.isEmpty
    }
}
