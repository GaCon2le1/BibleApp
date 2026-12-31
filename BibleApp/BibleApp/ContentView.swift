import SwiftUI
import SwiftData
import StoreKit

private enum RootTab: Hashable {
    case today
    case book
    case saved
}

struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var states: [UserState]
    @State private var store = ContentStore()
    @State private var selectedTab: RootTab = .today
    @State private var bible = BibleNavigator()
    @State private var didCompleteFirstActivation = false
    @State private var isPlayerPresented = false
    @AppStorage(SettingsKeys.appearance) private var appearance = AppearanceChoice.auto.rawValue
    @AppStorage(SettingsKeys.verseTime) private var verseTime = 7 * 3600.0
    @AppStorage(SettingsKeys.dailyReminder) private var dailyReminder = true
    @AppStorage(ReviewPrompt.dueKey) private var reviewDue = false
    @Environment(\.requestReview) private var requestReview
    private let audio = AudioPlayer.shared
    let ads: AdsCoordinator

    var body: some View {
        Group {
            if store.loadFailed {
                ContentUnavailableView {
                    Label("Content unavailable", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("The verse library could not be loaded.")
                } actions: {
                    Button("Try again") { store.load() }
                }
            } else if let state = states.first {
                if state.hasCompletedOnboarding {
                    TabView(selection: $selectedTab) {
                        TodayView(store: store, state: state)
                            .legacyMiniPlayerInset(isEnabled: audio.current != nil) {
                                MiniPlayerView { isPlayerPresented = true }
                            }
                            .tabItem { Label("Today", systemImage: "sun.horizon") }
                            .tag(RootTab.today)
                        BookView(store: store, state: state)
                            .legacyMiniPlayerInset(isEnabled: audio.current != nil) {
                                MiniPlayerView { isPlayerPresented = true }
                            }
                            .tabItem { Label("Bible", systemImage: "book") }
                            .tag(RootTab.book)
                        LibraryView(store: store, state: state)
                            .legacyMiniPlayerInset(isEnabled: audio.current != nil) {
                                MiniPlayerView { isPlayerPresented = true }
                            }
                            .tabItem { Label("Saved", systemImage: "bookmark") }
                            .tag(RootTab.saved)
                    }
                    .miniPlayerAccessory(isEnabled: audio.current != nil) {
                        MiniPlayerView { isPlayerPresented = true }
                    }
                    .sheet(isPresented: $isPlayerPresented) {
                        PlayerView()
                    }
                    .alert("Playback",
                           isPresented: Binding(get: { audio.alertMessage != nil },
                                                set: { if !$0 { audio.alertMessage = nil } })) {
                        Button("OK", role: .cancel) {}
                    } message: {
                        Text(audio.alertMessage ?? "")
                    }
                    .environment(bible)
                    .onChange(of: selectedTab) { _, _ in
                        ads.tabDidChange()
                    }
                    .onChange(of: bible.openRequests) { _, _ in
                        selectedTab = .book
                    }
                    .onOpenURL { url in
                        guard url.scheme == "bibleapp" else { return }
                        selectedTab = .today
                    }
                } else {
                    OnboardingView(state: state)
                }
            } else {
                ProgressView()
            }
        }
        .preferredColorScheme(AppearanceChoice(rawValue: appearance)?.colorScheme)
        .onAppear {
            store.load()
            if states.isEmpty {
                context.insert(UserState())
            }
        }
        .onChange(of: states.first?.hasCompletedOnboarding) { _, completed in
            ads.setOnboardingComplete(completed ?? false)
        }
        .task {
            await ReadingSessionController.shared.reconcile()
            LyricsActivityController.shared.endStray()
            await WidgetPresence.track()
        }
        .task(id: "\(store.index.count)-\(states.first?.preferredTranslationRaw ?? "")") {
            guard !store.index.isEmpty, let state = states.first else { return }
            await VerseWidgetUpdater.refresh(store: store, state: state)
        }
        .onChange(of: verseTime) { _, _ in
            guard let state = states.first else { return }
            Task { await VerseWidgetUpdater.refresh(store: store, state: state) }
        }
        .onChange(of: dailyReminder) { _, _ in
            guard let state = states.first else { return }
            Task { await VerseWidgetUpdater.refresh(store: store, state: state) }
        }
        .task(id: reviewDue) {
            guard reviewDue else { return }
            // Let the save or mood pick finish before the system sheet shows.
            try? await Task.sleep(for: .seconds(1.2))
            reviewDue = false
            requestReview()
            Track.reviewPrompt()
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            guard newPhase == .active else { return }
            Task { await ReadingSessionController.shared.reconcile() }
            Task { await WidgetPresence.track() }
            if let state = states.first {
                Task { await VerseWidgetUpdater.refresh(store: store, state: state) }
            }
            let isColdStart = !didCompleteFirstActivation
            didCompleteFirstActivation = true
            guard isColdStart || oldPhase == .background else { return }
            ads.showAppOpenAdIfEligible()
        }
    }
}

#Preview {
    ContentView(ads: AdsCoordinator())
        .modelContainer(for: UserState.self, inMemory: true)
}
