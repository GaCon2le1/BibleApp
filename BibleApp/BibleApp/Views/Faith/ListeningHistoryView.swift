import SwiftUI
import SwiftData
import BibleFeedKit

struct ListeningHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Query(sort: \ListeningEntry.date, order: .reverse) private var allEntries: [ListeningEntry]
    private var entries: [ListeningEntry] {
        FeatureFlags.legacyAudioLibrary ? allEntries : allEntries.filter { $0.kind != ListeningLink.Kind.episode.rawValue }
    }
    @Query(sort: \SavedSession.date, order: .reverse) private var saved: [SavedSession]
    @State private var destination: PlaylistTrack?
    @State private var month = false
    let replay: (ListeningLink) -> Void

    private func time(_ seconds: Double) -> String {
        let rounded = max(1, Int(seconds.rounded()))
        if rounded < 60 { return "\(rounded) sec" }
        return rounded < 3600 ? "\(rounded / 60) min" : "\(rounded / 3600) hr \(rounded / 60 % 60) min"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Listening period", selection: $month) {
                        Text("7 days").tag(false)
                        Text("30 days").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("history.period")
                    summary
                } footer: {
                    Text("Time played on this device, including quiet parts of daily sessions. Pauses and buffering are excluded.")
                }
                if !saved.isEmpty {
                    Section("Saved sessions") {
                        ForEach(saved) { star in
                            if let session = DailySession(key: star.key) {
                                HStack {
                                    Button {
                                        replay(ListeningLink(kind: .daily, key: star.key, title: session.title))
                                    } label: {
                                        row(session.title, subtitle: "\(session.period.label) · \(session.period.minutes) min",
                                            image: session.period.scene.artwork)
                                    }
                                    .accessibilityIdentifier("history.saved." + star.key)
                                    SessionHeart(session: session).foregroundStyle(Color.ribbonRed)
                                }.buttonStyle(.borderless)
                            }
                        }
                    }
                }
                Section("Recently played") {
                    if entries.isEmpty {
                        Text("Listen to a session, prayer or Bible chapter to see it here.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(entries) { entry in
                        if let link = entry.link {
                            Button { replay(link) } label: {
                                let detail = link.kind == .daily ? (DailySession(key: link.key)?.period.label ?? link.kind.title) : link.kind.title
                                row(link.title, subtitle: detail + " · " + entry.date.formatted(.dateTime.month().day().hour().minute()),
                                    image: nil, trailing: time(entry.seconds))
                            }
                            .accessibilityIdentifier("history.play." + link.kind.rawValue + "." + link.key)
                            .swipeActions(edge: .leading) {
                                if FeatureFlags.personalPlaylists {
                                    Button("Add to playlist", systemImage: "text.badge.plus") { destination = link.playlistTrack }
                                        .tint(Color.ribbonSage)
                                }
                            }
                            .contextMenu {
                                if FeatureFlags.personalPlaylists {
                                    Button("Add to playlist", systemImage: "text.badge.plus") { destination = link.playlistTrack }
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.ribbonCream)
            .navigationTitle("Listening history")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .sheet(item: $destination) { PlaylistDestination(tracks: [$0]) }
        .tint(Color.ribbonRed)
    }

    private var summary: some View {
        let today = calendar.startOfDay(for: .now)
        let dates = (0..<(month ? 30 : 7)).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let recent = entries.prefix { $0.date >= (dates.first ?? today) }
        let totals = Dictionary(grouping: recent) { calendar.startOfDay(for: $0.date) }
            .mapValues { $0.reduce(0.0) { $0 + $1.seconds } }
        let total = totals.values.reduce(0, +)
        let peak = max(1, totals.values.max() ?? 0)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(total > 0 ? time(total) : "0 min")
                    .font(.ribbonSerif(30, weight: .semibold))
                    .accessibilityIdentifier("history.duration")
                Spacer()
                Text("^[\(recent.count) listen](inflect: true)").font(.subheadline)
            }
            HStack(alignment: .bottom, spacing: month ? 3 : 9) {
                ForEach(dates, id: \.self) { date in
                    let seconds = totals[date] ?? 0
                    VStack {
                        Capsule().fill(Color.ribbonSage.opacity(0.09))
                            .overlay(alignment: .bottom) {
                                Capsule().fill(date == today ? Color.ribbonRed : Color.ribbonSage)
                                    .frame(height: seconds > 0 ? max(5, 74 * seconds / peak) : 0)
                            }
                            .frame(maxWidth: month ? 9 : 20, maxHeight: 74).frame(height: 74)
                        if !month { Text(date, format: .dateTime.weekday(.narrow)).font(.caption) }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(date.formatted(.dateTime.month().day()))
                    .accessibilityValue(seconds > 0 ? time(seconds) : "No listening")
                }
            }
            if month, let first = dates.first {
                HStack {
                    Text(first, format: .dateTime.month().day())
                    Spacer()
                    Text("Today")
                }.font(.caption)
            }
        }
        .padding(.vertical, 8).foregroundStyle(Color.ribbonInk)
    }

    private func row(_ title: String, subtitle: String, image: String?, trailing: String? = nil) -> some View {
        HStack(spacing: 12) {
            ZStack {
                if let image { Image(image).resizable().scaledToFill() }
                else { Color.ribbonRed.opacity(0.09) }
                Image(systemName: "play.fill").foregroundStyle(image == nil ? Color.ribbonRed : .white)
                    .font(.callout).shadow(color: image == nil ? .clear : .black, radius: 4)
            }
            .frame(width: 40, height: 40).clipShape(.rect(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.ribbonSerif(17, weight: .medium)).foregroundStyle(Color.ribbonInk)
                Text(subtitle).font(.caption).foregroundStyle(Color.ribbonMuted)
            }
            Spacer(minLength: 0)
            if let trailing { Text(trailing).font(.caption.monospacedDigit()).foregroundStyle(Color.ribbonMuted) }
        }
        .multilineTextAlignment(.leading).frame(minHeight: 50).contentShape(.rect)
    }
}

struct ReplayedVerse: View {
    let verse: ScriptureVerse
    private let audio = AudioPlayer.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Text(verse.text).font(.ribbonSerif(24)).lineSpacing(6)
                    Button {
                        audio.togglePlayPause()
                    } label: {
                        Text(audio.chapterFailed ? "Retry" : audio.clip?.ended == true ? "Replay" : audio.isPlaying ? "Pause" : "Play")
                    }
                    .buttonStyle(RibbonActionStyle())
                }.padding(24)
            }
            .navigationTitle(verse.reference)
            .navigationBarTitleDisplayMode(.inline)
            .background(Color.ribbonCream)
            .toolbar { Button("Done") { dismiss() } }
        }
        .presentationDetents([.medium, .large])
        .onDisappear { if audio.clip?.verse.id == verse.id { audio.stopClip() } }
    }
}
