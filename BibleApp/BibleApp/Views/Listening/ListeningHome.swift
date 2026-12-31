import BibleFeedKit
import SwiftData
import SwiftUI

struct ContinueListeningCard: View {
    @Environment(ScriptureStore.self) private var library
    @Environment(\.dynamicTypeSize) private var type
    let resume: (ListeningBookmark, Bool) -> Void
    private let audio = AudioPlayer.shared

    var body: some View {
        if !audio.showsMiniPlayer, audio.clip == nil, let mark = SmartListening.shared.resumable, let run = mark.run {
            let metadata = run.current.metadata(library)
            let trackName = run.current.recording?.psalm?.episode.subtitle.components(separatedBy: ":").first ?? metadata.title
            if FeatureFlags.compactLayout {
                Button { resume(mark, false) } label: {
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("CONTINUE LISTENING").font(.caption.bold()).tracking(1)
                                .foregroundStyle(Color.prayerGold)
                            Text(mark.title).font(.ribbonSerif(19, weight: .semibold))
                            if !mark.standalone { Text(trackName).font(.footnote) }
                            if mark.duration > 0 {
                                HStack {
                                    ProgressView(value: mark.seconds, total: mark.duration).tint(Color.prayerGold)
                                    Text(PlaybackTime.format(mark.seconds)).font(.caption.monospacedDigit())
                                }
                            }
                        }
                        .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "play.fill").frame(width: 44, height: 44)
                            .foregroundStyle(Color.prayerBlue).background(Color.prayerGold, in: Circle())
                    }
                    .padding(16).foregroundStyle(Color.prayerIvory)
                    .background { PlaylistArt(scene: .night).overlay(Color.prayerBlue.opacity(0.45)) }
                    .clipShape(.rect(cornerRadius: 18))
                }
                .accessibilityIdentifier("continue.resume")
                .contextMenu {
                    Button("Restart", systemImage: "arrow.counterclockwise") { resume(mark, true) }
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Label("CONTINUE LISTENING", systemImage: "clock.arrow.circlepath")
                        .font(.caption.bold()).tracking(1).foregroundStyle(Color.prayerGold)
                    Text(mark.title).font(.ribbonSerif(23, weight: .semibold)).padding(.top, 14)
                    Text(mark.standalone ? metadata.subtitle : "\(trackName) · Track \(run.index + 1) of \(run.tracks.count)")
                        .font(.subheadline)
                    if mark.duration > 0 {
                        HStack {
                            ProgressView(value: mark.seconds, total: mark.duration).tint(Color.prayerGold)
                            Text("\(PlaybackTime.format(mark.seconds)) / \(PlaybackTime.format(mark.duration))")
                                .font(.caption.monospacedDigit()).accessibilityIdentifier("continue.time")
                        }
                    }
                    let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
                    layout {
                        Button { resume(mark, false) } label: {
                            Label("Resume", systemImage: "play.fill")
                                .frame(maxWidth: .infinity, minHeight: 46).foregroundStyle(Color.prayerBlue)
                                .background(Color.prayerGold, in: Capsule())
                        }.accessibilityIdentifier(mark.standalone && run.current.kind == .guided ? "prayer.continue" : "continue.resume")
                        Button { resume(mark, true) } label: {
                            Label("Restart", systemImage: "arrow.counterclockwise")
                                .frame(maxWidth: .infinity, minHeight: 46).background(.white.opacity(0.14), in: Capsule())
                        }.accessibilityIdentifier("continue.restart")
                    }
                    .font(.subheadline.bold()).padding(.top, 6)
                }
                .padding(18).foregroundStyle(Color.prayerIvory)
                .background {
                    PlaylistArt(scene: .night)
                        .overlay(LinearGradient(colors: [.prayerBlue.opacity(0.85), .prayerBlue.opacity(0.24)], startPoint: .leading, endPoint: .trailing))
                }
                .clipShape(.rect(cornerRadius: 23)).padding(.bottom, 14)
            }
        }
    }
}

struct SmartListeningCard: View {
    let mood: RibbonMood?
    @State private var playing = false
    @State private var picks = false
    @State private var routines = false
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Button { picks = true } label: {
                    HStack {
                        Text("Made for You").font(.ribbonSerif(21, weight: .semibold))
                        Spacer()
                        Text("See all").font(.subheadline.weight(.semibold))
                        Image(systemName: "chevron.right").font(.caption.bold())
                    }.frame(minHeight: 44).contentShape(.rect)
                }.accessibilityIdentifier("today.picks")
            }
            TimelineView(.everyMinute) { now in
                SuggestedListening(mood: mood?.topic, date: now.date) { playing = true }
            }
            Divider().padding(.vertical, 4)
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout())
            layout {
                Button {
                    if let group = AudioCollection.find("bedtime") {
                        group.start()
                        playing = true
                    }
                } label: {
                    Label("Bedtime Mode", systemImage: "moon.stars").frame(maxWidth: .infinity, minHeight: 44)
                }.accessibilityIdentifier("today.bedtime")
                if FeatureFlags.listeningRoutine {
                    Button { routines = true } label: {
                        Label("My routine", systemImage: "calendar").frame(maxWidth: .infinity, minHeight: 44)
                    }.accessibilityIdentifier("today.routines")
                }
            }.font(.subheadline.weight(.semibold)).foregroundStyle(Color.prayerGold)
        }
        .foregroundStyle(Color.prayerIvory).padding(.horizontal, 16).padding(.vertical, 12)
        .background(Color.prayerBlue, in: .rect(cornerRadius: 22))
        .fullScreenCover(isPresented: $playing) { PlaylistScreen() }
        .sheet(isPresented: $picks) { MadeForYou(mood: mood?.topic) }
        .sheet(isPresented: $routines) { ListeningRoutineView() }
    }
}

private func listeningPicks(window: ListeningWindow, mood: Topic?, history: [ListeningEntry]) -> [AudioCollection] {
    var recent: [String: Double] = [:]
    for entry in history {
        if let key = entry.link?.playlistTrack?.id { recent[key, default: 0] += entry.seconds }
    }
    let durations = Dictionary(uniqueKeysWithValues: AudioCollection.listening.map { ($0.id, $0.listeningDuration ?? 0) })
    return AudioCollection.ranked(window: window, mood: mood, favorites: Set(SmartListening.shared.favorites.map(\.key)),
                                  recent: recent, durations: durations)
}

struct SuggestedListening: View {
    let mood: Topic?
    let date: Date
    let open: () -> Void
    @Query private var recent: [ListeningEntry]

    init(mood: Topic?, date: Date, open: @escaping () -> Void) {
        self.mood = mood
        self.date = date
        self.open = open
        let day = Calendar.current.startOfDay(for: date)
        let cutoff = Calendar.current.date(byAdding: .day, value: -6, to: day) ?? day
        _recent = Query(filter: #Predicate<ListeningEntry> { $0.date >= cutoff })
    }

    var body: some View {
        let window = ListeningWindow.at(hour: Calendar.current.component(.hour, from: date))
        let groups = listeningPicks(window: window, mood: mood, history: recent)
        ForEach(groups.prefix(2)) { item in
            ListeningRow(item: item, open: open)
        }
    }
}

private struct ListeningRow: View {
    let item: AudioCollection
    let open: () -> Void
    var body: some View {
        Button { item.start(); open() } label: {
            HStack(spacing: 12) {
                PrayerSky(scene: item.scene).frame(width: 55, height: 55).clipShape(.rect(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title).font(.subheadline.weight(.semibold))
                    Text(item.detail).font(.caption).foregroundStyle(Color.prayerIvory.opacity(0.78))
                }
                Spacer(minLength: 2)
                Image(systemName: "play.fill").font(.subheadline)
            }
            .frame(minHeight: 62).contentShape(.rect).multilineTextAlignment(.leading)
        }.accessibilityIdentifier("pick." + item.id)
    }
}

struct MadeForYou: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ScriptureStore.self) private var library
    @State private var window = ListeningWindow.at(hour: Calendar.current.component(.hour, from: .now))
    @State var mood: Topic?
    @State private var why = false
    @State private var playing = false
    @Query private var history: [ListeningEntry]
    private let smart = SmartListening.shared

    init(mood: Topic?) {
        _mood = State(initialValue: mood)
        let day = Calendar.current.startOfDay(for: .now)
        let cutoff = Calendar.current.date(byAdding: .day, value: -6, to: day) ?? day
        _history = Query(filter: #Predicate<ListeningEntry> { $0.date >= cutoff })
    }

    private var ranked: [AudioCollection] {
        listeningPicks(window: window, mood: mood, history: history)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                let groups = ranked
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("How do you feel?").font(.headline)
                        Spacer()
                        Picker("Time of day", selection: $window) {
                            ForEach(ListeningWindow.allCases, id: \.self) { slot in Text(slot.rawValue).tag(slot) }
                        }.labelsHidden().accessibilityIdentifier("picks.window")
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72))]) {
                        chip("Any", nil)
                        chip("Anxious", .anxiety)
                        chip("Tired", .strength)
                        chip("Grateful", .gratitude)
                    }
                    if let top = groups.first { hero(top) }
                    Text("More for you").font(.ribbonSerif(22, weight: .semibold))
                    ForEach(groups.dropFirst()) { item in ListeningRow(item: item) { playing = true } }
                    if !smart.favorites.isEmpty {
                        Text("Your favorites").font(.ribbonSerif(22, weight: .semibold))
                        ForEach(smart.favorites) { item in
                            let name = item.metadata(library).title
                            Button {
                                if let run = PlaylistRun(title: name, tracks: [item]) {
                                    AudioPlayer.shared.startPlaylist(run, bedtime: true)
                                    playing = true
                                }
                            } label: {
                                HStack { Image(systemName: "heart.fill"); Text(name); Spacer(); Image(systemName: "play.fill") }
                                    .frame(minHeight: 44).contentShape(.rect)
                            }
                        }
                    }
                }.padding(20).frame(maxWidth: 600)
            }
            .background(Color.prayerBlue)
            .navigationTitle("Made for You")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("Why these picks?") { why = true } }
            }
        }
        .buttonStyle(.plain).tint(Color.prayerGold).environment(\.colorScheme, .dark).preferredColorScheme(.dark).foregroundStyle(Color.prayerIvory)
        .fullScreenCover(isPresented: $playing) { PlaylistScreen() }
        .alert("Why these picks?", isPresented: $why) {
            Button("OK") {}
        } message: {
            Text("Your mood comes first, then the time of day. Favorites and the length of your listens over the last seven days help sort the other collections. These choices stay on this device.")
        }
    }

    private func chip(_ name: String, _ value: Topic?) -> some View {
        Button { mood = value } label: {
            Text(name).font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
                .background(.white.opacity(0.1), in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(mood == value ? Color.prayerGold : .clear))
        }.accessibilityAddTraits(mood == value ? .isSelected : []).accessibilityIdentifier("pick.mood." + name)
    }

    private func hero(_ item: AudioCollection) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(mood == nil ? window.rawValue.uppercased() : "FOR YOU").font(.caption.bold()).tracking(1)
                Spacer()
                if let first = item.tracks.first {
                    Button { smart.toggle(first) } label: {
                        Image(systemName: smart.isFavorite(first) ? "heart.fill" : "heart").frame(width: 44, height: 44)
                    }.accessibilityLabel("Favorite first track")
                }
            }.foregroundStyle(Color.prayerGold)
            Spacer(minLength: 24)
            Text(item.title).font(.ribbonSerif(24, weight: .semibold)).accessibilityIdentifier("pick.featured")
            Text(item.detail).font(.subheadline)
            Button { item.start(); playing = true } label: {
                Label("Play collection", systemImage: "play.fill").font(.subheadline.bold())
                    .padding(.horizontal, 20).frame(minHeight: 46)
                    .background(Color.prayerGold, in: Capsule()).foregroundStyle(Color.prayerBlue)
            }.accessibilityIdentifier("pick.play")
        }
        .padding(18).background {
            PlaylistArt(scene: item.scene)
                .overlay(LinearGradient(colors: [.prayerBlue.opacity(0.75), .clear], startPoint: .leading, endPoint: .trailing))
        }.clipShape(.rect(cornerRadius: 22))
    }
}
