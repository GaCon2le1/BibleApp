import SwiftUI
import SwiftData
import BibleFeedKit

struct ContentView: View {
    let state: UserState
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = ContentStore()
    @State private var scripture = ScriptureStore()
    @State private var selectedTab = RibbonTab.today
    @State private var barHeight: CGFloat = 0
    @State private var reader: ReadingRequest?
    @State private var date = Date.now
    @State private var splashFinished = false
    @State private var didCompleteFirstActivation = false
    @State private var showingPlaylist = false
    @State private var showingPersonalize = false
    @State private var isPlayerPresented = false
    @State private var replayedVerse: ScriptureVerse?
    @State private var presentedDaily: DailySession?
    @State private var presentedPrayer: PrayerSession?
    @State private var isListening = false
    @State private var isLibraryPlayerPresented = false
    @State private var isFeedPresented = false
    @State private var pendingURL: URL?
    private let audio = AudioPlayer.shared
    let ads: AdsCoordinator

    var body: some View {
        Group {
            if store.loadFailed || scripture.loadFailed {
                ContentUnavailableView {
                    Label("Content unavailable", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("The verse library could not be loaded.")
                } actions: {
                    Button("Try again") {
                        Task {
                            store.load()
                            await scripture.load(for: state)
                        }
                    }
                }
            } else if splashFinished, scripture.library != nil, !store.index.isEmpty {
                if state.hasCompletedOnboarding {
                    mainTabs(state)
                        .task(id: canPrepareAdvertising) {
                            guard canPrepareAdvertising else { return }
                            await ads.prepareForAdvertising()
                        }
                        .onAppear {
                            if let library = scripture.library { audio.configureChapters(library) }
                            handleURLIfReady(state)
                        }
                        .onChange(of: ListeningReminders.shared.pending, initial: true) { _, id in
                            guard let id else { return }
                            ListeningReminders.shared.pending = nil
                            guard FeatureFlags.listeningRoutine,
                                  let routine = ListeningReminders.shared.routines.first(where: { $0.id == id && $0.enabled }),
                                  let collection = AudioCollection.find(routine.collectionID) else { return }
                            selectedTab = .today
                            reader = nil
                            presentedDaily = nil
                            presentedPrayer = nil
                            isListening = false
                            isFeedPresented = false
                            isPlayerPresented = false
                            replayedVerse = nil
                            collection.start()
                            showingPlaylist = true
                        }
                        .onChange(of: pendingURL) { _, _ in handleURLIfReady(state) }
                } else if FeatureFlags.firstPrayerOnboarding {
                    FirstPrayerView(state: state, store: store) { session in
                        finishPrayer(session, for: state)
                    }
                } else {
                    OnboardingView(state: state)
                }
            } else {
                RibbonLaunchView(finished: $splashFinished, returning: state.hasCompletedOnboarding)
                    .transition(.opacity)
            }
        }
        .environment(scripture)
        .alert("Translation unavailable", isPresented: $scripture.editionFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please select the translation again. Your current Bible is still available.")
        }
        .modifier(RibbonMotionScope())
        .tint(.ribbonRed)
        .preferredColorScheme(.light)
        .onOpenURL { url in
            if url.scheme == "bibleapp" { splashFinished = true }
            pendingURL = url
        }
        .onChange(of: PrayerReminder.shared.opened, initial: true) { _, opened in
            if opened {
                splashFinished = true
                selectedTab = .today
                PrayerReminder.shared.opened = false
            }
        }
        .onChange(of: state.hasCompletedOnboarding, initial: true) { _, complete in
            ads.setOnboardingComplete(!BibleAppApp.isRunningUITests && complete == true)
        }
        .task {
            if store.index.isEmpty { store.load() }
            await scripture.load(for: state)
            await LyricsActivityController.shared.endStray()
            guard !BibleAppApp.isRunningUITests else { return }
            PrayerInsights.shared.updateWidget()
            await ReadingSessionController.shared.reconcile()
        }
        .task(id: scenePhase) {
            guard scenePhase == .active, !BibleAppApp.isRunningUITests else { return }
            await WidgetPresence.track()
        }
        .task(id: date) {
            let boundary = TodayClock.nextChange(after: date)
            do {
                try await Task.sleep(for: .seconds(max(0, boundary.timeIntervalSinceNow)))
                date = .now
            } catch { return }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            date = .now
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            guard newPhase == .active else { audio.flushListeningTime(); return }
            date = .now
            guard !BibleAppApp.isRunningUITests else { return }
            Task { await ReadingSessionController.shared.reconcile() }
            VerseWidgetUpdater.applyWidgetSaves(to: state)
            let coldStart = !didCompleteFirstActivation
            didCompleteFirstActivation = true
            if coldStart || oldPhase == .background { ads.showAppOpenAdIfEligible() }
        }
    }

    // This task lives on the main tabs, after launch and onboarding. Re-evaluate
    // after system alerts, audio playback and background transitions.
    private var canPrepareAdvertising: Bool {
        (FeatureFlags.trackingAuthorization || FeatureFlags.advertisements) &&
        scenePhase == .active && !PrayerReminder.shared.busy &&
        pendingURL == nil && !audio.showsMiniPlayer && audio.clip == nil
    }

    @ViewBuilder
    private func mainTabs(_ state: UserState) -> some View {
        let id = state.dailyVerseID(in: store, on: date)
        let edition = state.preferredTranslation
        if let verse = scripture.verse(id, translation: edition) {
            TabView(selection: $selectedTab) {
                Tab(value: RibbonTab.today) {
                    RibbonTodayView(state: state, store: store, verse: verse, date: date, barHeight: barHeight,
                                    openReader: readEdition, continueChapter: { verse in
                                        audio.continueChapter()
                                        reader = ReadingRequest(id: verse.id, speaking: false, continuing: true)
                                    }, openListen: { isListening = true },
                                    openFeed: { isFeedPresented = true },
                                    openDaily: openDaily, resumeListening: resumeListening,
                                    openPrayer: presentPrayer)
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
                Tab(value: RibbonTab.bible) {
                    RibbonBibleView(state: state, openReader: read, playChapter: { id in
                        reader = ReadingRequest(id: id, speaking: true)
                    }, openListen: { isListening = true })
                    .toolbarVisibility(.hidden, for: .tabBar)
                }
                if FeatureFlags.personalizeTab {
                    Tab(value: RibbonTab.personalize) {
                        RibbonPersonalizeView(verse: verse, translation: verse.translation)
                            .toolbarVisibility(.hidden, for: .tabBar)
                    }
                }
                Tab(value: RibbonTab.faith) {
                    RibbonFaithView(state: state, replay: replay, openReader: readEdition,
                                    openPersonalize: { showingPersonalize = true },
                                    openPrayer: presentPrayer)
                        .toolbarVisibility(.hidden, for: .tabBar)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    if audio.showsMiniPlayer {
                        MiniPlayerView {
                            if audio.playlist != nil { showingPlaylist = true }
                            else if let daily = audio.daily { presentedDaily = daily }
                            else if let prayer = audio.prayer {
                                presentedPrayer = prayer
                            } else if let recording = audio.chapter, audio.isFullChapter {
                                reader = ReadingRequest(id: recording.firstVerseID, speaking: false, continuing: true)
                            } else if audio.current != nil {
                                isPlayerPresented = true
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    RibbonTabBar(selected: $selectedTab)
                }
                .background {
                    if audio.showsMiniPlayer {
                        LinearGradient(stops: [
                            .init(color: .ribbonCream.opacity(0), location: 0),
                            .init(color: .ribbonCream, location: 0.30),
                            .init(color: .ribbonCream, location: 1)
                        ], startPoint: .top, endPoint: .bottom)
                        .padding(.top, -22)
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
            }
            .background(Color.ribbonCream.ignoresSafeArea())
            .fullScreenCover(item: $reader) { request in
                RibbonReader(state: state, verseID: request.id, startSpeaking: request.speaking,
                             continuing: request.continuing, initialEdition: request.edition)
            }
            .fullScreenCover(item: $presentedDaily) { session in
                DailySessionPlayer(session: session) {
                    state.finishPrayer(on: session.date, evening: TodayClock.evening(at: session.date),
                                       verseID: session.recording.timeline.verseID)
                }
            }
            .fullScreenCover(item: $presentedPrayer) { session in
                PrayerPlayer(session: session) {
                    finishPrayer(session, for: state)
                }
            }
            .sheet(isPresented: $showingPersonalize) {
                RibbonPersonalizeView(verse: verse, translation: verse.translation)
                    .presentationDragIndicator(.visible)
            }
            .fullScreenCover(isPresented: $showingPlaylist) { PlaylistScreen() }
            .sheet(item: $replayedVerse) { verse in ReplayedVerse(verse: verse) }
            .sheet(isPresented: $isListening) {
                ListenView { isLibraryPlayerPresented = true }
                    .presentationDragIndicator(.visible)
                    .sheet(isPresented: $isLibraryPlayerPresented) { PlayerView() }
            }
            .sheet(isPresented: $isFeedPresented) {
                FeedView(store: store, state: state, pinnedID: store.entry(for: id)?.id)
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $isPlayerPresented) {
                PlayerView()
            }
            .alert("Playback", isPresented: Binding(get: { audio.alertMessage != nil },
                                                     set: { if !$0 { audio.alertMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(audio.alertMessage ?? "")
            }
            .onChange(of: selectedTab) { _, _ in ads.tabDidChange() }
            .task(id: WidgetUpdate(id: verse.id, date: Calendar.current.startOfDay(for: date),
                                   edition: edition, saved: state.savedIDs, topics: state.topics)) {
                if !BibleAppApp.isRunningUITests {
                    VerseWidgetUpdater.refresh(verse: verse, state: state, store: store, scripture: scripture)
                }
            }
        } else {
            ContentUnavailableView {
                Label("Verse unavailable", systemImage: "book")
            } description: {
                Text("This verse is unavailable in \(edition.rawValue).")
            } actions: {
                Button("Show daily verse") { state.setMood(nil, on: date, in: store) }
            }
        }
    }

    private func resumeListening(_ saved: ListeningBookmark, restart: Bool) {
        audio.restore(saved, restart: restart)
        if audio.playlist != nil { showingPlaylist = true }
        else if let daily = audio.daily { presentedDaily = daily }
        else if let prayer = audio.prayer { presentedPrayer = prayer }
        else if let clip = audio.clip { replayedVerse = clip.verse }
        else if let chapter = audio.chapter {
            reader = ReadingRequest(id: chapter.firstVerseID, speaking: false, continuing: true)
        } else if audio.current != nil { isPlayerPresented = true }
    }

    private func replay(_ link: ListeningLink) {
        switch link.kind {
        case .daily:
            if let session = DailySession(key: link.key) { openDaily(session); return }
        case .prayer, .guided:
            let catalog = Array(PrayerRecording.catalog.values) + PrayerRecording.psalms
            if let recording = catalog.first(where: { $0.episode.id == link.key }) {
                let choice = PrayerChoice(recording, quick: link.kind == .prayer)
                let session = PrayerSession(choice, date: .now, evening: TodayClock.evening(at: .now))
                audio.playPrayer(session)
                presentedPrayer = session
                return
            }
        case .chapter:
            if let first = scripture.verse(link.key, translation: .kjv), let recording = ChapterRecording(first) {
                audio.playChapter(recording, fromBeginning: true)
                reader = ReadingRequest(id: first.id, speaking: false, continuing: true)
                return
            }
        case .verse:
            if let verse = scripture.verse(link.key, translation: .kjv) {
                audio.playVerse(verse, count: scripture.chapter(book: verse.book, number: verse.chapter, translation: .kjv).count)
                replayedVerse = verse
                return
            }
        case .episode:
            if FeatureFlags.legacyAudioLibrary, let episode = EpisodeLibrary.shared.episodes.first(where: { $0.id == link.key }) {
                audio.play(episode)
                isPlayerPresented = audio.current?.id == link.key
                return
            }
        }
        audio.alertMessage = "This recording is no longer available."
    }

    private func finishPrayer(_ session: PrayerSession, for state: UserState) {
        PrayerShelf.shared.finish(session)
        PrayerInsights.shared.finish(session)
        state.finishPrayer(on: session.date, evening: session.evening, verseID: session.timeline.verseID)
    }

    private func presentPrayer(_ session: PrayerSession) {
        if audio.playlist == nil, session.resumePosition > 0, let current = audio.prayer,
           current.recording.mood.topic == session.recording.mood.topic,
           !current.quick, current.journey == session.journey,
           !audio.prayerEnded, !audio.prayerFailed, !audio.resting {
            if !audio.isPlaying { audio.resume() }
            presentedPrayer = current
        } else {
            audio.playPrayer(session)
            presentedPrayer = session
        }
    }

    private func openDaily(_ session: DailySession) {
        if audio.daily?.id != session.id { audio.playDaily(session) }
        presentedDaily = session
    }

    private func readEdition(_ id: String, _ edition: Translation?) {
        reader = ReadingRequest(id: id, speaking: false, edition: edition)
    }

    private func read(_ id: String) {
        reader = ReadingRequest(id: id, speaking: false)
    }

    private func handleURLIfReady(_ state: UserState) {
        guard let url = pendingURL, url.scheme == "bibleapp" else { return }
        pendingURL = nil
        switch url.host {
        case "feed":
            if FeatureFlags.verseFeed { isFeedPresented = true }
            else { selectedTab = .today }
        case "listen":
            if FeatureFlags.legacyAudioLibrary { isListening = true }
            else if audio.playlist != nil { showingPlaylist = true }
            else if let daily = audio.daily { presentedDaily = daily }
            else if let prayer = audio.prayer { presentedPrayer = prayer }
            else if let chapter = audio.chapter, audio.isFullChapter {
                reader = ReadingRequest(id: chapter.firstVerseID, speaking: false, continuing: true)
            } else { selectedTab = .today }
        case "daily-prayer", "resume-prayer":
            selectedTab = .today
            if audio.playlist == nil, let prayer = audio.prayer, !audio.prayerEnded, !audio.prayerFailed {
                if !audio.isPlaying { audio.resume() }
                presentedPrayer = prayer
                return
            }
            let now = Date.now
            let evening = TodayClock.evening(at: now)
            let saved = url.host == "resume-prayer" ? PrayerShelf.shared.latest : nil
            guard let recording = saved ?? PrayerRecording.today(mood: state.mood(on: now), evening: evening, date: now) else { return }
            let choice = PrayerChoice(recording, quick: saved == nil, resume: saved != nil)
            let session = PrayerSession(choice, date: now, evening: evening)
            audio.playPrayer(session)
            presentedPrayer = session
        case "prayer":
            if audio.playlist != nil, url.lastPathComponent == audio.prayer?.id.uuidString { showingPlaylist = true; return }
            guard let session = audio.prayer, url.lastPathComponent == session.id.uuidString else { return }
            if presentedPrayer?.id != session.id { presentedPrayer = session }
        case "today": selectedTab = .today
        case "bible": selectedTab = .bible
        case "personalize":
            if FeatureFlags.personalizeTab { selectedTab = .personalize }
            else { selectedTab = .faith; showingPersonalize = true }
        case "faith": selectedTab = .faith
        case "verse":
            let id = url.lastPathComponent
            guard scripture.verse(id, translation: state.preferredTranslation) != nil else { return }
            selectedTab = .bible
            read(id)
        default: break
        }
    }

    private struct ReadingRequest: Identifiable {
        let id: String
        let speaking: Bool
        var continuing = false
        var edition: Translation?
    }

    private struct WidgetUpdate: Equatable {
        let id: String
        let date: Date
        let edition: Translation
        let saved: [String]
        let topics: Set<Topic>
    }
}

#Preview {
    ContentView(state: UserState(), ads: AdsCoordinator())
        .modelContainer(for: [UserState.self, JournalEntry.self, ListeningEntry.self, SavedSession.self, PersonalPlaylist.self], inMemory: true)
}
