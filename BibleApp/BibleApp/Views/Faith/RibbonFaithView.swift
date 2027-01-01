import SwiftUI
import SwiftData
import BibleFeedKit

struct RibbonFaithView: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: UserState
    @Query private var entries: [JournalEntry]
    @State private var pendingPrayer: PrayerSession?
    let replay: (ListeningLink) -> Void
    @State private var pendingReplay: ListeningLink?
    let openReader: (String, Translation?) -> Void

    let openPersonalize: () -> Void
    let openPrayer: (PrayerSession) -> Void

    private enum Panel: Hashable, Identifiable {
        case favorites, downloads, reminder
        case calendar(Date)
        case journeys
        case history
        case insights
        case journal
        case reading
        case library(FaithCollection)

        var id: Self { self }
    }

    @State private var routines = false
    @State private var panel: Panel?
    @State private var pendingVerse: (id: String, translation: Translation?)?
    // The sheet commits immediately. Reveal the new values once the card is visible again.
    @State private var coveredValues: (progress: [String: Int], streak: Int)?
    @Environment(\.calendar) private var calendar
    @Environment(\.ribbonMotion) private var motion

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                TimelineView(.everyMinute) { context in
                    let today = calendar.startOfDay(for: context.date)
                    VStack(spacing: 18) {
                        header(today)
                        FaithWeekCard(state: state, today: today) { panel = .calendar($0) }
                    }
                }
                if FeatureFlags.personalPlaylists {
                    PlaylistLauncher().padding(.top, 14)
                }
                if !FeatureFlags.compactLayout {
                    Button {
                        AudioPlayer.shared.flushListeningTime()
                        panel = .history
                    } label: {
                        HStack {
                            Label("Listening history", systemImage: "clock.arrow.circlepath").font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .padding(16).background(Color.ribbonPaper, in: .rect(cornerRadius: 18)).contentShape(.rect)
                    }
                    .accessibilityIdentifier("faith.history")
                    .padding(.top, 14)
                }
                if FeatureFlags.listeningRoutine {
                    Button { routines = true } label: {
                        HStack {
                            Label("My Listening Routine", systemImage: "calendar.badge.clock").font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.padding(16).background(Color.ribbonPaper, in: .rect(cornerRadius: 18)).contentShape(.rect)
                    }
                    .padding(.top, 14)
                    .accessibilityIdentifier("faith.routines")
                    .sheet(isPresented: $routines) { ListeningRoutineView() }
                }
                if FeatureFlags.prayerInsights {
                    Button { panel = .insights } label: {
                        HStack {
                            Label("Listening insights", systemImage: "headphones").font(.headline)
                            Spacer()
                            Image(systemName: "chevron.right")
                        }
                        .padding(16).background(Color.ribbonPaper, in: .rect(cornerRadius: 18)).contentShape(.rect)
                    }
                    .accessibilityIdentifier("faith.insights")
                    .zIndex(1)
                    .padding(.top, 14)
                }
                if FeatureFlags.faithJourney {
                    HStack {
                        heading("My journey")
                        Spacer()
                        Button { openJourney(.journeys) } label: {
                            HStack(spacing: 5) {
                                Text("See all")
                                RibbonIcon("next", size: 15)
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ribbonRed)
                            .frame(minHeight: 44)
                        }
                    }
                    .padding(.top, 10)
                    .padding(.bottom, 4)
                    let journey = FaithJourney.active(in: state)
                    let completed = coveredValues.map { $0.progress[journey.title] ?? 0 } ?? journey.completed(in: state)
                    Button { openJourney(.reading) } label: {
                        FaithJourneyCard(journey: journey, completed: completed)
                            .contentShape(.rect)
                    }
                    .buttonStyle(RibbonPressStyle(scale: 0.985))
                }
                heading("My library")
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                library
                if FeatureFlags.compactLayout {
                    sectionTitle("Listening")
                    groupedRows {
                        row("Listening history", "clock.arrow.circlepath", "faith.history") {
                            AudioPlayer.shared.flushListeningTime()
                            panel = .history
                        }
                        Divider()
                        row("Downloads", "arrow.down.circle", "faith.downloads") { panel = .downloads }
                    }
                }
                if !FeatureFlags.personalizeTab || FeatureFlags.compactLayout {
                    sectionTitle("Preferences")
                    groupedRows {
                        if !FeatureFlags.personalizeTab {
                            row("Wallpapers & widgets", "photo.on.rectangle", "faith.personalize", openPersonalize)
                            if FeatureFlags.compactLayout { Divider() }
                        }
                        if FeatureFlags.compactLayout {
                            row("Prayer reminder", "bell", "faith.reminder") { panel = .reminder }
                        }
                    }
                }
            }
            .padding(.horizontal, 21)
            .padding(.bottom, 18)
        }
        .scrollIndicators(.hidden)
        .background {
            LinearGradient(
                stops: [.init(color: Color(hex: 0xE1E8DD), location: 0),
                        .init(color: .ribbonCream, location: 0.37)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
        }
        .foregroundStyle(Color.ribbonInk)
        .buttonStyle(RibbonPressStyle())
        .sheet(item: $panel, onDismiss: sheetDidDismiss) { item in
            switch item {
            case .favorites:
                PrayerLibrarySheet(date: .now, journeys: false, favorites: true) { choice in
                    let now = Date.now
                    pendingPrayer = PrayerSession(choice, date: now, evening: TodayClock.evening(at: now))
                    panel = nil
                }
            case .downloads:
                ChapterLibrary(.downloads, focus: nil) { recording in
                    AudioPlayer.shared.playChapter(recording, fromBeginning: false)
                }
            case .reminder:
                NavigationStack {
                    PrayerReminderView()
                        .toolbar { Button("Done") { panel = nil } }
                }
            case .calendar(let date):
                FaithCalendarView(state: state, date: date, openReader: requestReader)
                    .presentationDetents([.height(654), .large])
            case .reading, .journeys:
                FaithJourneyView(state: state, showList: item == .journeys, openReader: requestReader)
                    .presentationDetents([.height(650), .large])
            case .history:
                ListeningHistoryView { link in
                    pendingReplay = link
                    panel = nil
                }
            case .insights: PrayerInsightsView()
            case .journal:
                JournalList { id, translation in
                    pendingVerse = (id, translation)
                    panel = nil
                }
                    .presentationDetents([.large])
            case .library(let section):
                FaithCollectionView(state: state, section: section, openReader: requestReader)
                    .presentationDetents([.large])
            }
        }
    }

    private func openJourney(_ destination: Panel) {
        coveredValues = (state.journeyProgress, state.streak)
        panel = destination
    }

    private func requestReader(_ id: String) {
        pendingVerse = (id, nil)
        panel = nil
    }

    private func sheetDidDismiss() {
        coveredValues = nil
        if let pendingPrayer { self.pendingPrayer = nil; openPrayer(pendingPrayer); return }
        if let pendingReplay { self.pendingReplay = nil; replay(pendingReplay); return }
        guard let request = pendingVerse else { return }
        pendingVerse = nil
        openReader(request.id, request.translation)
    }

    private func header(_ today: Date) -> some View {
        let streak = coveredValues?.streak ?? state.streak
        return typeSize.ribbonRow() {
            Text("My Faith")
                .font(.custom("Literata-Regular", size: 38, relativeTo: .largeTitle).weight(.semibold))
                .tracking(-1.8)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.ribbonStacked { Spacer() }
            Button { panel = .calendar(today) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(Color(hex: 0xD97726))
                    Text("^[\(streak) day](inflect: true)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.ribbonRed)
                        .contentTransition(motion.isFull ? .numericText(value: Double(streak)) : .opacity)
                        .animation(motion.gentle, value: streak)
                }
                .padding(.horizontal, 15)
                .frame(minHeight: 40)
                .background(Color(hex: 0xFFF9EE), in: Capsule())
                .frame(minHeight: 44).contentShape(.rect)
            }
            .accessibilityLabel("\(streak)-day streak. Open calendar")
        }
        .frame(minHeight: 82)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.ribbonSerif(22.6, weight: .semibold))
            .tracking(-0.8)
            .padding(.leading, 2)
            .accessibilityAddTraits(.isHeader)
    }

    private func sectionTitle(_ title: String) -> some View {
        heading(title).frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
    }

    private func groupedRows<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0, content: content)
            .padding(.horizontal, 16).padding(.vertical, 4)
            .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
    }

    private func row(_ title: String, _ icon: String, _ id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon).foregroundStyle(Color.ribbonSage)
                    .frame(width: 34, height: 34).background(Color(hex: 0xE1ECE4), in: Circle())
                Text(title).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                RibbonIcon("next", size: 15).foregroundStyle(Color.ribbonMuted)
            }
            .frame(minHeight: 54).contentShape(.rect)
        }
        .accessibilityIdentifier(id)
    }

    private var library: some View {
        VStack(spacing: 0) {
            if FeatureFlags.compactLayout {
                row("Favorite prayers", "heart", "faith.favorites") { panel = .favorites }
                Divider()
            }
            Button { panel = .journal } label: {
                HStack(spacing: 12) {
                    Image(systemName: "book.pages")
                        .foregroundStyle(Color.ribbonSage)
                        .frame(width: 34, height: 34)
                        .background(Color(hex: 0xE1ECE4), in: Circle())
                    Text("Journal").font(.body.weight(.medium))
                    Spacer()
                    Text(entries.count, format: .number)
                        .font(.subheadline.weight(.medium)).foregroundStyle(Color.ribbonMuted)
                    RibbonIcon("next", size: 15).foregroundStyle(Color.ribbonMuted)
                }
                .frame(minHeight: 54).contentShape(.rect)
            }
            .accessibilityIdentifier("faith.journal")
            ForEach(FaithCollection.allCases) { section in
                Rectangle().fill(Color.ribbonLine.opacity(0.6)).frame(height: 0.5)
                Button { panel = .library(section) } label: {
                    HStack(spacing: 12) {
                        RibbonIcon(section.icon, size: 18)
                            .foregroundStyle(section.tint)
                            .frame(width: 34, height: 34)
                            .background(section.background, in: Circle())
                        Text(section.rawValue)
                            .font(.body.weight(.medium))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        Text(section.ids(in: state).count, format: .number)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Color.ribbonMuted)
                        RibbonIcon("next", size: 15)
                            .foregroundStyle(Color.ribbonMuted)
                    }
                    .frame(minHeight: 54)
                    .contentShape(.rect)
                }
            }
        }
        .padding(.horizontal, 16)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
    }
}
