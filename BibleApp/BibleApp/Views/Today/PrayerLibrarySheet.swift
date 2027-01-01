import BibleFeedKit
import SwiftUI

struct PrayerHeart: View {
    let recording: PrayerRecording
    var source = "player"
    private let shelf = PrayerShelf.shared
    @Environment(\.ribbonMotion) private var motion

    var body: some View {
        let saved = shelf.isFavorite(recording)
        Button { shelf.toggle(recording) } label: {
            Image(systemName: saved ? "heart.fill" : "heart")
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .font(.title3)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
                .contentTransition(.opacity)
                .animation(motion.fade, value: saved)
        }
        .accessibilityLabel(saved ? "Remove \(recording.title) from favorites" : "Add \(recording.title) to favorites")
        .accessibilityAddTraits(saved ? .isSelected : [])
        .accessibilityIdentifier(source + ".heart." + recording.favoriteID)
        .sensoryFeedback(.selection, trigger: saved)
    }
}

struct PrayerContinueCard: View {
    let play: (PrayerChoice) -> Void
    private let shelf = PrayerShelf.shared

    var body: some View {
        if let recording = shelf.latest, let point = shelf.bookmark(recording),
           AudioPlayer.shared.prayer == nil {
            Button { play(PrayerChoice(recording, quick: false, resume: true)) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "play.fill")
                        .foregroundStyle(Color.ribbonPaper)
                        .frame(width: 46, height: 46)
                        .background(Color.ribbonRed, in: Circle())
                    VStack(alignment: .leading, spacing: 5) {
                        Text("CONTINUE LISTENING").font(.caption2.bold()).tracking(1)
                            .foregroundStyle(Color.ribbonRed)
                        Text(recording.mood.prayerTitle).font(.ribbonSerif(17, weight: .semibold))
                        HStack {
                            ProgressView(value: point.seconds, total: recording.episode.durationSeconds).tint(Color.ribbonRed)
                            Text("\(PlaybackTime.format(recording.episode.durationSeconds - point.seconds)) left")
                                .font(.footnote.monospacedDigit()).foregroundStyle(Color.ribbonMuted)
                        }
                    }
                    .multilineTextAlignment(.leading)
                }
                .padding(16)
                .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
            }
            .accessibilityIdentifier("prayer.continue")
        }
    }
}

struct PrayerLibrarySheet: View {
    enum Section: String, CaseIterable { case all = "All", psalms = "Psalms", favorites = "Favorites", journeys = "Journeys" }
    let date: Date
    let play: (PrayerChoice) -> Void
    let mood: Topic?
    @State private var collections = false
    @State private var section: Section
    @State private var path: [PrayerJourney]
    @Environment(\.dismiss) private var dismiss
    private let shelf = PrayerShelf.shared

    init(date: Date, journeys: Bool, favorites: Bool = false, mood: Topic? = nil, play: @escaping (PrayerChoice) -> Void) {
        self.date = date
        self.mood = mood
        self.play = play
        _section = State(initialValue: journeys ? .journeys : (favorites ? .favorites : .all))
        _path = State(initialValue: journeys ? [PrayerShelf.shared.library.active].compactMap { $0 } : [])
    }

    private var recordings: [PrayerRecording] {
        let topics = section == .favorites ? shelf.library.favorites : RibbonMood.all.map(\.topic)
        return topics.compactMap { PrayerRecording.catalog[$0] }
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                Picker("Prayer library", selection: $section) {
                    ForEach(Section.allCases, id: \.self) { tab in Text(tab.rawValue).tag(tab) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 18).padding(.vertical, 10)
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if section == .psalms {
                            PsalmCollections(readings: PrayerRecording.psalms, play: play)
                        } else if section == .journeys {
                            ForEach(PrayerJourney.allCases) { journey in
                                Button { path.append(journey) } label: {
                                    PrayerJourneyBanner(journey: journey, date: date)
                                }
                                .accessibilityIdentifier("journey." + journey.rawValue)
                            }
                        } else {
                            let favorites = PrayerRecording.psalms.filter { shelf.isFavorite($0) }
                            if section == .favorites && recordings.isEmpty && favorites.isEmpty {
                                ContentUnavailableView("No favorites yet", systemImage: "heart",
                                                       description: Text("Tap the heart on any prayer to find it here."))
                                Button("Explore prayers") { section = .all }.buttonStyle(RibbonActionStyle())
                            }
                            if section == .all {
                                PrayerContinueCard(play: play)
                                if FeatureFlags.compactLayout {
                                    Button("Themed collections", systemImage: "rectangle.stack", action: { collections = true })
                                        .font(.headline).frame(minHeight: 44)
                                        .accessibilityIdentifier("prayer.collections")
                                }
                            }
                            ForEach(recordings, id: \.episode.id) { recording in
                                PrayerLibraryRow(recording: recording, play: play)
                            }
                            if section == .favorites {
                                ForEach(favorites, id: \.episode.id) { PsalmRow(recording: $0, play: play) }
                            }
                        }
                    }
                    .padding(.horizontal, 18).padding(.top, 5).padding(.bottom, 24)
                    .frame(maxWidth: 650)
                    .frame(maxWidth: .infinity)
                }
                .id(section)
                .scrollIndicators(.hidden)
            }
            .background(Color.ribbonCream)
            .navigationTitle("Prayer library")
            .sheet(isPresented: $collections) { PlaylistLibrary(mood: mood) }
            .toolbar { Button("Done") { dismiss() } }
            .navigationDestination(for: PrayerJourney.self) { journey in
                PrayerJourneyDetail(journey: journey, date: date, play: play)
                    .toolbar { Button("Done") { dismiss() } }
            }
        }
        .foregroundStyle(Color.ribbonInk)
        .tint(Color.ribbonRed)
        .buttonStyle(RibbonPressStyle())
    }
}

private struct PrayerLibraryRow: View {
    let recording: PrayerRecording
    let play: (PrayerChoice) -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image("Mood" + recording.mood.name).resizable().scaledToFit()
                    .frame(width: 42, height: 42).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(recording.mood.prayerTitle).font(.ribbonSerif(17, weight: .semibold))
                    Text(recording.episode.subtitle).font(.footnote).foregroundStyle(Color.ribbonMuted)
                }
                Spacer(minLength: 0)
                PrayerHeart(recording: recording, source: "library").foregroundStyle(Color.ribbonRed)
            }
            PrayerPlayButtons(recording: recording, journey: nil, play: play)
        }
        .padding(14)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 20))
    }
}

struct PrayerPlayButtons: View {
    let recording: PrayerRecording
    let journey: PrayerJourney?
    let play: (PrayerChoice) -> Void

    var body: some View {
        let saved = PrayerShelf.shared.bookmark(recording)
        VStack(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { actions(saved).fixedSize() }
                VStack(spacing: 6) { actions(saved) }
            }
            if saved != nil {
                Button("Start guided reflection over") { play(PrayerChoice(recording, quick: false, journey: journey)) }
                    .font(.footnote.weight(.medium)).foregroundStyle(Color.ribbonMuted)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("restart." + recording.mood.name)
            }
        }
        .font(.subheadline.weight(.semibold))
    }

    @ViewBuilder private func actions(_ point: PrayerLibrary.Bookmark?) -> some View {
        Button { play(PrayerChoice(recording, quick: true, journey: journey)) } label: {
            Label("Pray · \(PlaybackTime.format(recording.quickDuration))", systemImage: "play.fill")
                .padding(.horizontal, 12).frame(minHeight: 44)
                .foregroundStyle(.white).background(Color.ribbonRed, in: Capsule())
        }
        .accessibilityIdentifier("quick." + recording.mood.name)
        Button { play(PrayerChoice(recording, quick: false, journey: journey, resume: true)) } label: {
            Text(point.map { "Resume · " + PlaybackTime.format($0.seconds) }
                 ?? "Guided · " + PlaybackTime.format(recording.episode.durationSeconds))
                .padding(.horizontal, 14).frame(minHeight: 44)
                .foregroundStyle(Color.ribbonSage).background(Color(hex: 0xE6EBDF), in: Capsule())
        }
        .accessibilityIdentifier("guided." + recording.mood.name)
    }
}
