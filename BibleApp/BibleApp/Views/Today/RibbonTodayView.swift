import SwiftUI
import SwiftData
import BibleFeedKit

struct RibbonTodayView: View {
    @ScaledMetric(relativeTo: .body) private var labelSize: CGFloat = 11
    @Environment(ScriptureStore.self) private var scripture
    let state: UserState
    let store: ContentStore
    let verse: ScriptureVerse
    let date: Date
    let barHeight: CGFloat
    let openReader: (String, Translation) -> Void
    let continueChapter: (ScriptureVerse) -> Void
    private let audio = AudioPlayer.shared
    private var displayed: ScriptureVerse {
        if audio.playlist == nil, let clip = audio.clip, clip.verse.id == verse.id, !audio.chapterFailed { return clip.verse }
        return verse
    }
    let openListen: () -> Void
    let openFeed: () -> Void
    let openDaily: (DailySession) -> Void
    let resumeListening: (ListeningBookmark, Bool) -> Void
    let openPrayer: (PrayerSession) -> Void

    @Query private var recentEntries: [JournalEntry]
    @State private var draft: JournalEntry?
    @State private var settingsHeight: PresentationDetent = .large

    init(state: UserState, store: ContentStore, verse: ScriptureVerse, date: Date, barHeight: CGFloat,
         openReader: @escaping (String, Translation) -> Void,
         continueChapter: @escaping (ScriptureVerse) -> Void,
         openListen: @escaping () -> Void, openFeed: @escaping () -> Void,
         openDaily: @escaping (DailySession) -> Void,
         resumeListening: @escaping (ListeningBookmark, Bool) -> Void,
         openPrayer: @escaping (PrayerSession) -> Void) {
        self.state = state
        self.store = store
        self.verse = verse
        self.date = date
        self.barHeight = barHeight
        self.openReader = openReader
        self.continueChapter = continueChapter
        self.openListen = openListen
        self.openFeed = openFeed
        self.openDaily = openDaily
        self.resumeListening = resumeListening
        self.openPrayer = openPrayer
        // Keep the original local day in the journal key authoritative when
        // travelling. Fetch a small margin around the visible week.
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: -8, to: calendar.startOfDay(for: date)) ?? date
        _recentEntries = Query(filter: #Predicate<JournalEntry> { $0.createdAt >= start })
    }

    @State private var panel: TodayPanel?
    @State private var moodSaveFailed = false
    @State private var nextAction: NextAction?
    @State private var coverStatusBar = false
    @State private var manualEvening: Bool?
    @State private var editingTopics = false
    @State private var playingSleep = false
    private var period: TodayClock.Period { TodayClock.period(at: date, eveningOverride: manualEvening) }
    private var evening: Bool { period.isEvening }
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private enum NextAction { case reader, topics, feed, listen, play(PrayerSession) }
    private enum TodayPanel: Int, Identifiable {
        case moods, about, prayer, prepare, settings, prayerLibrary, prayerJourneys
        var id: Self { self }
    }

    private var mood: RibbonMood? { state.mood(on: date) }
    private var quickMoods: [RibbonMood] {
        let choices = RibbonMood.all
        var result = [choices[0], choices[3], choices[4], choices[1]]
        if let mood, !result.contains(mood) { result[3] = mood }
        return result
    }
    private var art: String { evening ? "RibbonNight" : "RibbonDawn" }
    private var hasPrayed: Bool { state.hasPrayed(on: date, evening: evening) }

    var body: some View {
        let journey = state.dailyJourney(on: date, journalKeys: recentEntries.map(\.key))
        let key = ReflectionPrompt.key(for: verse.id, on: date)
        let saved = recentEntries.first { $0.key == key }
        let question = ReflectionPrompt.question(for: store.entry(for: verse.id), mood: mood?.topic, on: date)
        let write = {
            draft = saved ?? JournalEntry(key: key, verse: displayed, mood: mood?.name, prompt: question)
        }
        return GeometryReader { proxy in
            let top = proxy.safeAreaInsets.top
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(spacing: 0) {
                        header(journey.today, scroll: scroll)
                            .frame(minHeight: FeatureFlags.dailyJourney ? 162 : 124, alignment: .top)
                        if !FeatureFlags.compactLayout {
                            ContinueListeningCard(resume: resumeListening)
                        }
                        DailyPrayerCard(recording: PrayerRecording.today(mood: mood, evening: evening, date: date),
                                        period: period, prayed: hasPrayed,
                                        prepare: { panel = .prepare },
                                        read: { panel = .prayer }, openDaily: openDaily) { choice in
                            openPrayer(session(choice))
                        }
                        .ribbonEntrance(2)
                        moodPicker
                            .padding(.top, 14)
                            .ribbonEntrance(1)
                        if FeatureFlags.compactLayout {
                            if SmartListening.shared.resumable != nil {
                                ContinueListeningCard(resume: resumeListening)
                                    .padding(.top, 14)
                            } else if !audio.showsMiniPlayer, audio.clip == nil, PrayerShelf.shared.latest != nil {
                                PrayerContinueCard { choice in openPrayer(session(choice)) }
                                    .padding(.top, 14)
                            }
                        } else {
                            DailySessionCard(mood: mood, open: openDaily)
                                .padding(.top, 16)
                                .ribbonEntrance(2)
                        }
                        if FeatureFlags.standaloneMadeForYou {
                            SmartListeningCard(mood: mood).padding(.top, 16)
                        }
                        DailyVerseCard(
                            verse: displayed, headline: mood?.headline ?? "Verse of the day",
                            saved: state.savedSet.contains(verse.id),
                            toggleSave: { state.toggleSaved(verse.id) },
                            another: rotateVerse,
                            read: readChapter,
                            continueChapter: { passage in
                                markRead()
                                continueChapter(passage)
                            },
                            about: { panel = .about },
                            reflect: FeatureFlags.compactLayout ? write : nil,
                            hasReflection: saved != nil
                        )
                        .padding(.top, 16)
                        .ribbonEntrance(5)
                        VStack(spacing: 12) {
                            if !FeatureFlags.compactLayout, SmartListening.shared.resumable == nil {
                                PrayerContinueCard { choice in openPrayer(session(choice)) }
                            }
                            if FeatureFlags.compactLayout {
                                explore
                            } else {
                                prayerLibrary
                                PrayerJourneyLink(date: date) { panel = .prayerJourneys }
                            }
                            if FeatureFlags.personalPlaylists { PlaylistLauncher(today: true) }
                        }
                        .padding(.top, 16)
                        .ribbonEntrance(3)
                        if !FeatureFlags.compactLayout {
                            DailyReflectionCard(key: key, question: question, saved: saved, write: write)
                                .padding(.top, 14)
                                .ribbonEntrance(4)
                        }
                        if FeatureFlags.dailyJourney {
                            DailyJourneyCard(journey: journey, markRead: markRead,
                                             pray: { panel = .prayer }, reflect: write)
                                .padding(.top, 14)
                                .id("dailyJourney")
                                .ribbonEntrance(5)
                        }
                    }
                    .padding(.horizontal, 21)
                    // On iOS 18 the nested scroll view can extend underneath the floating bar.
                    .padding(.bottom, 20 + barHeight)
                    .frame(maxWidth: 660)
                    .frame(maxWidth: .infinity)
                    .background(alignment: .top) {
                        DailyLandscape(art: art, mood: mood, statusBarHeight: top)
                            .frame(height: (FeatureFlags.dailyJourney ? 162 : 124) + top + 46)
                            .offset(y: -top)
                    }
                }
                .onScrollGeometryChange(for: Bool.self) {
                    $0.contentOffset.y + $0.contentInsets.top > 22
                } action: { _, scrolled in
                    coverStatusBar = scrolled
                }
                .overlay(alignment: .top) {
                    Color.ribbonCream
                        .frame(height: top)
                        .offset(y: -top)
                        .opacity(coverStatusBar ? 1 : 0)
                        .animation(motion.fade, value: coverStatusBar)
                        .allowsHitTesting(false)
                }
                .scrollIndicators(.hidden)
                .background(Color.ribbonCream.ignoresSafeArea())
            }
        }
        .foregroundStyle(Color.ribbonInk)
        .buttonStyle(RibbonPressStyle())
        .environment(\.ribbonMotion, voiceOver && motion.isFull ? .reduced : motion)
        .onChange(of: audio.clip?.ended) { _, ended in
            if audio.playlist == nil, ended == true, audio.clip?.verse.id == verse.id { markRead() }
        }
        .onChange(of: verse) { audio.stopClip() }
        .alert("Couldn’t save your check-in", isPresented: $moodSaveFailed) {
            Button("Try again", action: saveCheckIn)
            Button("Cancel", role: .cancel) {}
        } message: { Text("Check your available storage and try again.") }
        .fullScreenCover(isPresented: $editingTopics) { OnboardingView(state: state) }
        .fullScreenCover(isPresented: $playingSleep) { PlaylistScreen() }
        .sheet(item: $draft) { entry in JournalEditor(entry: entry) }
        .onDisappear { audio.stopClip() }
        .onChange(of: TodayClock.nextChange(after: date)) {
            manualEvening = nil
        }
        .sheet(item: $panel, onDismiss: performAction) { panel in
            switch panel {
            case .moods:
                MoodPickerSheet(selected: mood) { choice in
                    state.setMood(choice, on: date, in: store)
                    self.panel = nil
                    saveCheckIn()
                }
            case .prayerLibrary, .prayerJourneys:
                PrayerLibrarySheet(date: date, journeys: panel == .prayerJourneys, mood: mood?.topic) { choice in
                    dismiss(for: .play(session(choice)))
                }
            case .prepare:
                if let recording = PrayerRecording.today(mood: mood, evening: evening, date: date) {
                    PrayerPreparation(recording: recording, mood: mood, evening: evening) { choice, sound, seconds in
                        let prepared = session(choice)
                        prepared.sound = sound
                        prepared.sleepSeconds = seconds
                        dismiss(for: .play(prepared))
                    }
                }
            case .prayer:
                PrayerSheet(mood: mood, period: period,
                            words: store.prayers?.text(for: mood?.topic, evening: evening, on: date),
                            hasPrayed: hasPrayed) {
                    state.finishPrayer(on: date, evening: evening, verseID: verse.id)
                }
                .id(TodayClock.nextChange(after: date))
            case .about:
                DailyContextSheet(verse: displayed, store: store) { dismiss(for: .reader) }
            case .settings:
                NavigationStack {
                    List {
                        Section {
                            NavigationLink { PrayerReminderView() } label: {
                                Label("Prayer reminder", systemImage: "bell")
                            }
                        } header: { Text("Prayer").foregroundStyle(Color.ribbonMuted) }
                        Section {
                            Picker("Bible translation", selection: Binding(
                                get: { state.preferredTranslation },
                                set: { scripture.select($0, apply: state.setPreferredTranslation) }
                            )) {
                                ForEach(Translation.allCases, id: \.self) { translation in
                                    Text(translation.rawValue).tag(translation)
                                }
                            }
                            Text(state.preferredTranslation.displayName)
                                .font(.footnote).foregroundStyle(Color.ribbonMuted)
                        } header: { Text("Scripture").foregroundStyle(Color.ribbonMuted) }
                        Section {
                            if FeatureFlags.verseFeed {
                                Button("More verses & reflection", systemImage: "book.pages") { dismiss(for: .feed) }
                            }
                            if FeatureFlags.legacyAudioLibrary {
                                Button("Audio library", systemImage: "headphones") { dismiss(for: .listen) }
                            }
                            Button("Edit topics", systemImage: "slider.horizontal.3") { dismiss(for: .topics) }
                        } header: { Text("Explore").foregroundStyle(Color.ribbonMuted) }
                        PrivacySettings()
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color.ribbonCream)
                    .navigationTitle("Settings")
                    .toolbar {
                        Button { self.panel = nil } label: {
                            if typeSize.isAccessibilitySize { Image(systemName: "checkmark") }
                            else { Text("Done").font(.body.weight(.medium)) }
                        }
                        .accessibilityLabel("Done")
                    }
                }
                .presentationDetents([.medium, .large], selection: $settingsHeight)
            }
        }
    }

    private func header(_ day: DailyJourney.Day, scroll: ScrollViewProxy) -> some View {
        typeSize.ribbonRow(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text(FeatureFlags.compactLayout ? period.greeting : "Today")
                    .font(.custom("Literata-Regular", size: FeatureFlags.compactLayout ? 32 : 37.6, relativeTo: .largeTitle).weight(.semibold))
                    .minimumScaleFactor(0.78)
                    .tracking(-1.8)
                    .accessibilityAddTraits(.isHeader)
                Text(date.formatted(.dateTime.weekday(.wide).month(.wide).day()).uppercased())
                    .font(.system(size: labelSize, weight: .bold))
                    .tracking(1.1)
                    .fixedSize(horizontal: false, vertical: true)
                if FeatureFlags.dailyJourney {
                    DailyJourneyButton(day: day) {
                        withAnimation(motion.isFull ? .easeInOut(duration: 0.38) : nil) {
                            scroll.scrollTo("dailyJourney", anchor: .center)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .foregroundStyle(evening ? Color.white : Color.ribbonInk)
            .background {
                if typeSize.ribbonStacked {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(evening ? Color.ribbonInk.opacity(0.84) : Color.ribbonCream.opacity(0.8))
                        .padding(-6)
                }
            }
            .contentTransition(.opacity)
            .animation(motion.animation(.easeInOut(duration: 0.38)), value: evening)
            .ribbonEntrance()
            if !typeSize.ribbonStacked { Spacer(minLength: 0) }
            HStack(spacing: 8) {
                Button { manualEvening = !evening } label: {
                    RibbonIcon(evening ? "sun" : "night")
                        .id(evening)
                        .transition(motion.isFull ? .scale(scale: 0.45).combined(with: .opacity) : .opacity)
                        .frame(width: 45, height: 45)
                        .background(Color.ribbonPaper.opacity(0.79), in: Circle())
                        .animation(motion.spring, value: evening)
                }
                .accessibilityLabel("Switch to " + TodayClock.period(at: date, eveningOverride: !evening).prayerTitle.lowercased())
                .accessibilityIdentifier("daily.sky")
                Button { panel = .settings } label: {
                    RibbonIcon("settings")
                        .frame(width: 45, height: 45)
                        .background(Color.ribbonPaper.opacity(0.79), in: Circle())
                }
                .accessibilityLabel("Settings")
            }
            .padding(.vertical, typeSize.ribbonStacked ? 8 : 0)
        }
        .padding(.top, 10)
        .padding(.horizontal, 3)
    }

    private func saveCheckIn() {
        do {
            guard let context = state.modelContext else { throw CocoaError(.fileWriteUnknown) }
            try context.save()
        } catch { moodSaveFailed = true }
    }

    private var moodPicker: some View {
        VStack(spacing: 6) {
            typeSize.ribbonRow() {
                Text("How are you feeling?")
                    .font(.ribbonSerif(22, weight: .semibold)).tracking(-0.8)
                    .accessibilityAddTraits(.isHeader)
                if !typeSize.ribbonStacked { Spacer() }
                Button { panel = .moods } label: {
                    HStack(spacing: 3) {
                        Text("All 12").font(.subheadline.weight(.semibold)).fixedSize()
                        RibbonIcon("next", size: 16)
                    }
                    .foregroundStyle(Color.ribbonRed)
                    .frame(minWidth: 45, minHeight: 45)
                    .contentShape(.rect)
                }
                .accessibilityLabel("All 12 moods")
            }
            .padding(.horizontal, 2)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4),
                                     count: typeSize >= .accessibility3 ? 1 : (typeSize >= .xLarge ? 2 : 4)), spacing: 8) {
                ForEach(Array(quickMoods.enumerated()), id: \.element.id) { index, item in
                    AnimatedMoodChoice(mood: item, order: index, selected: item == mood) {
                        state.setMood(item, on: date, in: store)
                        saveCheckIn()
                    }
                }
            }
        }
    }

    private func session(_ choice: PrayerChoice) -> PrayerSession {
        PrayerSession(choice, date: date, evening: evening)
    }

    private var explore: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Explore").font(.ribbonSerif(22, weight: .semibold)).accessibilityAddTraits(.isHeader)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            layout {
                exploreTile("Prayer library", icon: "headphones", scene: .forest) { panel = .prayerLibrary }
                    .accessibilityIdentifier("prayer.library")
                if let bedtime = AudioCollection.find("bedtime") {
                    exploreTile("Sleep prayer", icon: "moon.stars", scene: .night) {
                        bedtime.start()
                        playingSleep = true
                    }
                    .accessibilityIdentifier("today.bedtime")
                }
            }
        }
    }

    private func exploreTile(_ title: String, icon: String, scene: PrayerScene, start: @escaping () -> Void) -> some View {
        Button(action: start) {
            VStack(alignment: .leading, spacing: 26) {
                Image(systemName: icon).font(.title3).foregroundStyle(Color.prayerGold)
                Text(title).font(.ribbonSerif(17, weight: .semibold)).multilineTextAlignment(.leading)
            }
            .padding(15).frame(maxWidth: .infinity, minHeight: 110, alignment: .bottomLeading)
            .foregroundStyle(Color.prayerIvory)
            .background { PlaylistArt(scene: scene) }
            .clipShape(.rect(cornerRadius: 18))
        }
    }

    private var prayerLibrary: some View {
        Button { panel = .prayerLibrary } label: {
            HStack(spacing: 14) {
                Image(systemName: "headphones").font(.title2)
                    .foregroundStyle(Color.ribbonSage)
                    .frame(width: 46, height: 46)
                    .background(Color.ribbonPaper, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Prayer library").font(.ribbonSerif(18, weight: .semibold))
                    Text("Short prayers, Psalms & guided audio")
                        .font(.footnote).foregroundStyle(Color.ribbonMuted)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                RibbonIcon("next", size: 18)
            }
            .padding(16)
            .background(Color(hex: 0xE6EBDF), in: .rect(cornerRadius: 18))
        }
        .accessibilityIdentifier("prayer.library")
    }

    private func markRead() {
        state.finishDailyReading(on: date, verseID: verse.id)
    }

    private func readChapter() {
        markRead()
        openReader(displayed.id, displayed.translation)
    }

    private func rotateVerse() {
        state.chooseNext(for: mood, on: date, in: store, current: verse.id)
    }

    private func dismiss(for action: NextAction) {
        nextAction = action
        panel = nil
    }

    private func performAction() {
        defer { nextAction = nil }
        switch nextAction {
        case .play(let session): openPrayer(session)
        case .reader: readChapter()
        case .topics: editingTopics = true
        case .feed: openFeed()
        case .listen: openListen()
        case nil: break
        }
    }
}

