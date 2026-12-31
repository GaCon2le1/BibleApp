import SwiftUI
import BibleFeedKit

struct PlaylistScreen: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Group {
            if SmartListening.shared.bedtime { BedtimePlayer() }
            else { PlaylistPlayer() }
        }
        .onChange(of: AudioPlayer.shared.playlist == nil, initial: true) { _, closed in
            if closed { dismiss() }
        }
    }
}

struct PlaylistPlayer: View {
    private let audio = AudioPlayer.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(ScriptureStore.self) private var library
    @State private var destination: PlaylistTrack?

    var body: some View {
        NavigationStack {
            if let run = audio.playlist {
                ScrollViewReader { proxy in
                    List {
                        Section {
                            VStack(spacing: 13) {
                                Text(run.title.uppercased()).font(.caption.bold()).tracking(1.2)
                                    .foregroundStyle(Color.prayerGold)
                                Text(run.current.metadata(library).title)
                                    .font(.ribbonSerif(25, weight: .semibold))
                                    .accessibilityIdentifier("playlist.current")
                                Text("\(run.index + 1) of \(run.tracks.count)")
                                    .font(.caption.monospacedDigit())
                                    .accessibilityIdentifier("playlist.position")
                                PlaylistCaption()
                                PlaylistTransport(run: run)
                                HStack {
                                    Button("Bedtime Mode", systemImage: "moon.stars") { audio.enableNightMix() }
                                        .accessibilityIdentifier("playlist.bedtime")
                                    Spacer()
                                    ListeningTimerButton()
                                }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.prayerGold)
                                .buttonStyle(.plain)
                                .disabled(audio.playlistEnded || audio.playlistFailed)
                            }
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color.prayerIvory)
                            .padding(20).frame(maxWidth: .infinity)
                            .background {
                                PlaylistArt(scene: audio.daily?.period.scene ?? audio.prayer?.scene ?? .sea)
                                    .overlay(Color.prayerBlue.opacity(0.48))
                            }
                            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                        }.id("playlistTop")
                        Section("Play order") {
                            ForEach(run.tracks) { track in
                                Button {
                                    if let index = run.tracks.firstIndex(of: track), let next = run.selecting(index) {
                                        audio.playPlaylist(next)
                                        proxy.scrollTo("playlistTop", anchor: .top)
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: track == run.current ? "waveform" : "play.fill")
                                            .frame(width: 28)
                                        PlaylistTrackLabel(track: track)
                                    }
                                }
                                .accessibilityAddTraits(track == run.current ? .isSelected : [])
                                .accessibilityIdentifier("playlist.jump." + track.id)
                            }
                        }
                    }
                    .scrollContentBackground(.hidden).background(Color.ribbonCream)
                }
                .navigationTitle("Now playing").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Minimize", systemImage: "chevron.down") { dismiss() }
                            .accessibilityIdentifier("playlist.minimize")
                    }
                    if FeatureFlags.personalPlaylists {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Add to playlist", systemImage: "text.badge.plus") { destination = run.current }
                                .accessibilityIdentifier("playlist.saveTrack")
                        }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Stop playlist", systemImage: "xmark") { audio.closeMiniPlayer(); dismiss() }
                            .accessibilityIdentifier("playlist.stop")
                    }
                }
            }
        }
        .sheet(item: $destination) { PlaylistDestination(tracks: [$0]) }
        .tint(Color.ribbonRed).presentationDragIndicator(.visible)
    }
}

struct PlaylistCaption: View {
    var bedtime = false
    private let audio = AudioPlayer.shared
    @Environment(ScriptureStore.self) private var library
    @Environment(\.ribbonMotion) private var motion

    private var text: String {
        if audio.playlistEnded { return "Playlist complete" }
        if audio.smartRest { return "Rest here until the timer ends." }
        if audio.stoppedAtBoundary { return "Timer ended. Press play for the next track." }
        if audio.playlistFailed { return "Couldn’t play this recording. Retry or choose another track." }
        if audio.isBuffering { return "Loading…" }
        if let daily = audio.daily {
            let stage = daily.plan.segment(at: audio.elapsed).id
            if stage == .breathe { return audio.elapsed.truncatingRemainder(dividingBy: 8) < 4 ? "Breathe in" : "Breathe out" }
            if stage == .rest { return "Stay here in stillness." }
            return daily.plan.captions.line(at: audio.elapsed)?.text ?? daily.recording.episode.subtitle
        }
        if let chapter = audio.chapter {
            if let verse = audio.spokenVerseNumber {
                return library.verse("\(chapter.book).\(chapter.chapter).\(verse)", translation: .kjv)?.text ?? chapter.title
            }
            return "King James Version"
        }
        return audio.currentLine ?? audio.prayer?.recording.episode.subtitle ?? audio.current?.subtitle ?? ""
    }

    var body: some View {
        let line = text
        Text(bedtime && audio.prayer?.recording.psalm != nil && !audio.smartRest && !audio.stoppedAtBoundary ? "“\(line)”" : line)
            .font(.ribbonSerif(bedtime ? 20 : 18)).lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .frame(minHeight: 78).contentTransition(.opacity).animation(motion.fade, value: text)
            .accessibilityIdentifier("playlist.caption")
    }
}

private struct PlaylistTransport: View {
    let run: PlaylistRun
    private let audio = AudioPlayer.shared
    @State private var scrub: Double?

    var body: some View {
        VStack(spacing: 8) {
            let length = audio.playlistDuration
            let position = scrub ?? audio.playlistPosition
            if !audio.playlistFailed && !audio.playlistEnded {
                Slider(value: Binding(get: { min(max(0, position), max(0.01, length)) }, set: { scrub = $0 }),
                       in: 0...max(0.01, length)) { editing in
                    if !editing, let value = scrub {
                        audio.seek(to: value + (audio.prayer?.range.lowerBound ?? audio.clip?.range?.lowerBound ?? 0))
                        scrub = nil
                    }
                }
                .tint(Color.prayerGold).accessibilityLabel("Track position")
                .disabled(length <= 0 || audio.isBuffering)
                HStack { Text(PlaybackTime.format(position)); Spacer(); Text(PlaybackTime.format(length)) }
                    .font(.caption.monospacedDigit())
            }
            HStack(spacing: 26) {
                Button { if let previous = run.previous { audio.playPlaylist(previous) } } label: {
                    Image(systemName: "backward.end.fill").frame(width: 46, height: 46)
                }
                .disabled(run.previous == nil).opacity(run.previous == nil ? 0.4 : 1)
                .accessibilityLabel("Previous track").accessibilityIdentifier("playlist.previous")
                Button { audio.togglePlayPause() } label: {
                    let retry = audio.playlistFailed || audio.playlistEnded
                    Image(systemName: retry ? "arrow.counterclockwise" : audio.isPlaying ? "pause.fill" : "play.fill")
                        .frame(width: 62, height: 62)
                        .foregroundStyle(Color.prayerBlue).background(Color.prayerGold, in: Circle())
                }
                .accessibilityLabel(audio.playlistEnded ? "Play again" : audio.playlistFailed ? "Retry" : audio.isPlaying ? "Pause" : "Play")
                .accessibilityIdentifier("playlist.toggle")
                Button { if let next = run.next { audio.playPlaylist(next) } } label: {
                    Image(systemName: "forward.end.fill").frame(width: 46, height: 46)
                }
                .disabled(run.next == nil).opacity(run.next == nil ? 0.4 : 1)
                .accessibilityLabel("Next track").accessibilityIdentifier("playlist.next")
            }.font(.title2)
        }
        .buttonStyle(.plain)
        .onChange(of: run.current) { scrub = nil }
    }
}
