import SwiftUI
import WidgetKit
import BibleFeedKit

private enum TodayRoute: Hashable {
    case settings
}

/// Steps of the first-open-of-the-day intro: blocks appear, the ribbon drops
/// onto the card, the verse reveals, then today's streak ring closes.
private enum IntroStep: Int, Comparable {
    case hidden, blocks, ribbon, text, done

    static func < (lhs: IntroStep, rhs: IntroStep) -> Bool { lhs.rawValue < rhs.rawValue }
}

/// The Today tab: this week's streak, the verse on the widget, and a mood
/// check-in that swaps the verse (and the widget).
struct TodayView: View {
    let store: ContentStore
    let state: UserState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(BibleNavigator.self) private var bible
    @AppStorage("todayIntroDay") private var introDay = ""

    @State private var mood: Mood?
    @State private var moodOffset = 0
    @State private var moodVerseID: String?
    @State private var content: [String: VerseContent] = [:]
    @State private var isMoodPickerPresented = false
    @State private var isContextPresented = false
    @State private var isWidgetGuidePresented = false
    @State private var hasWidget = true
    @State private var step: IntroStep = .hidden
    @State private var todayRing: Double = 1
    @State private var streakCelebration = 0
    @State private var moodReveal: Double = 1

    private var todayKey: String {
        Date.now.formatted(.iso8601.year().month().day())
    }

    /// The intro plays once a day, and never with Reduce Motion on.
    private var playsIntro: Bool {
        !reduceMotion && introDay != todayKey
    }

    private func shown(_ needed: IntroStep) -> Bool {
        !playsIntro || step >= needed
    }

    private var verseOfTheDay: VerseIndexEntry? {
        VerseOfTheDay.entry(in: store.index, on: VerseDay.dayDate())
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

    private var activeDays: Set<Date> {
        Set(state.activeDays.map { Calendar.current.startOfDay(for: $0) })
    }

    private var weekMoods: [Date: Mood] {
        state.moodsByDay.compactMapValues(Mood.init(rawValue:))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    header
                        .padding(.bottom, -Spacing.xs)
                        .introRise(shown(.blocks), delay: 0)

                    CheckInCard(streak: state.streak,
                                activeDays: activeDays,
                                moods: weekMoods,
                                selected: mood,
                                bubbleMoods: bubbleMoods,
                                todayRing: todayRing,
                                onSelect: { select($0) },
                                onMore: { isMoodPickerPresented = true })
                        .introRise(shown(.blocks), delay: 0.05)

                    if let entry = currentEntry {
                        VerseHeroCard(eyebrow: mood?.eyebrow ?? "Verse of the day",
                                      text: currentText,
                                      reference: entry.reference,
                                      translation: shownTranslation.rawValue,
                                      isSaved: state.savedSet.contains(entry.id),
                                      onAnother: mood == nil ? nil : { showAnother() },
                                      onSave: { state.toggleSaved(entry.id) },
                                      onRead: { isContextPresented = true },
                                      ribbonDrop: shown(.ribbon) ? 1 : 0,
                                      textReveal: shown(.text) ? moodReveal : 0)
                        .introRise(shown(.blocks), delay: 0.12)
                    }

                    if showsWidgetPrompt {
                        WidgetPromptCard(reference: currentEntry?.reference ?? "",
                                         text: currentText ?? "",
                                         onShow: { Track.widgetGuideOpen(source: "today"); isWidgetGuidePresented = true },
                                         onDismiss: { withAnimation(.smooth) { state.hasDismissedWidgetPrompt = true } })
                        .transition(.opacity)
                        .introRise(shown(.blocks), delay: 0.24)
                    }
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.top, Spacing.xs)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
            .statusBarScrim(.dawn)
            .background { AppBackground(style: .dawn) }
            .navigationTitle("Today")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: TodayRoute.self) { route in
                switch route {
                case .settings: SettingsView(state: state, onAddWidget: { Track.widgetGuideOpen(source: "settings"); isWidgetGuidePresented = true })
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
                                      context: content[entry.id]?.context ?? "") {
                        bible.open(book: entry.book, chapter: entry.chapter, verse: entry.verse)
                    }
                }
            }
            .sheet(isPresented: $isWidgetGuidePresented) {
                WidgetGuideSheet(reference: currentEntry?.reference ?? "",
                                 text: currentText ?? "")
            }
            .sensoryFeedback(.selection, trigger: mood)
            .sensoryFeedback(.success, trigger: streakCelebration)
        }
        .task { restoreMood() }
        // A mood or "another verse" picked on the widget lands in the state
        // when the app comes back; follow it here.
        .onChange(of: state.moodVerseID) { _, _ in followState() }
        .onChange(of: state.moodRaw) { _, _ in followState() }
        .task(id: currentEntry?.id) { await loadCurrent() }
        .task { await playIntro() }
        .task { await refreshWidgetPresence() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Task { await refreshWidgetPresence() }
        }
    }

    /// Serif title and date, aligned with the content below, and the
    /// Settings button. Replaces the system large title, which sits on a
    /// 16pt margin and only draws in SF Pro.
    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Today")
                    .font(.screenTitle)
                    .foregroundStyle(Color.theme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.eyebrow)
                    .kerning(1)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.theme.textSecondary)
            }
            Spacer(minLength: Spacing.s)
            NavigationLink(value: TodayRoute.settings) {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .foregroundStyle(Color.theme.textPrimary)
                    .chromeGlassCircle()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
        .padding(.top, Spacing.s)
    }

    /// The featured moods, with the current one first when it was picked from "More".
    private var bubbleMoods: [Mood] {
        guard let mood, !Mood.featured.contains(mood) else { return Mood.featured }
        return [mood] + Mood.featured
    }

    /// First open of the day: blocks rise, the ribbon drops onto the card,
    /// the verse sharpens in, then today's ring closes and the streak ticks up.
    private func playIntro() async {
        let countsToday = !state.isActiveToday
        guard playsIntro else {
            if countsToday { state.markActiveToday() }
            return
        }
        if countsToday { todayRing = 0 }
        await loadCurrent()

        withAnimation(.easeOut(duration: 0.35)) { step = .blocks }
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.spring(duration: 0.6, bounce: 0.3)) { step = .ribbon }
        try? await Task.sleep(for: .milliseconds(200))
        withAnimation(.easeOut(duration: 1.2)) { step = .text }

        if countsToday {
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation(.easeInOut(duration: 0.6)) { todayRing = 1 }
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.spring(duration: 0.45, bounce: 0.35)) { state.markActiveToday() }
            streakCelebration += 1
        } else {
            try? await Task.sleep(for: .milliseconds(1200))
        }
        step = .done
        introDay = todayKey
    }

    private func select(_ newMood: Mood?) {
        if !reduceMotion { moodReveal = 0 }
        withAnimation(.smooth(duration: 0.25)) {
            mood = newMood
            moodOffset = 0
            moodVerseID = newMood.flatMap {
                MoodVerse.entry(for: $0, in: store.index, on: .now, offset: 0)?.id
            }
            state.setMood(newMood?.rawValue, verseID: moodVerseID)
        }
        replayReveal()
        refreshWidget()
    }

    /// Lets the new verse sharpen in glyph by glyph, as on the first open.
    private func replayReveal() {
        guard !reduceMotion else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(.easeOut(duration: 0.9)) { moodReveal = 1 }
        }
    }

    private func showAnother() {
        guard let mood else { return }
        if !reduceMotion { moodReveal = 0 }
        withAnimation(.smooth(duration: 0.25)) {
            moodOffset += 1
            moodVerseID = MoodVerse.entry(for: mood, in: store.index, on: .now, offset: moodOffset)?.id
        }
        state.setMood(mood.rawValue, verseID: moodVerseID)
        replayReveal()
        refreshWidget()
    }

    private func followState() {
        let stateMood = state.todaysMood.flatMap(Mood.init(rawValue:))
        guard stateMood != mood || state.todaysMoodVerseID != moodVerseID else { return }
        withAnimation(.smooth(duration: 0.25)) {
            mood = stateMood
            moodVerseID = state.todaysMoodVerseID
            moodOffset = 0
        }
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

private extension View {
    /// Fades a block in and lifts it 14pt into place, staggered by `delay`.
    func introRise(_ shown: Bool, delay: Double) -> some View {
        self
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .animation(.easeOut(duration: 0.45).delay(delay), value: shown)
    }
}
