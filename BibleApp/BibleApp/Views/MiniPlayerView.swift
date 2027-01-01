import SwiftUI
import BibleFeedKit

struct MiniPlayerView: View {
    let onOpen: () -> Void
    private let audio = AudioPlayer.shared
    @State private var sleepSheet = false
    @State private var destination: PlaylistTrack?
    @Environment(\.dynamicTypeSize) private var type

    private var title: String {
        if audio.smartRest { return audio.listeningMixer.sound.title }
        if let run = audio.playlist, audio.playlistEnded || audio.playlistUnavailable { return run.title }
        if let clip = audio.clip, audio.playlist != nil { return clip.verse.reference }
        if let daily = audio.daily { return daily.title }
        if audio.resting { return audio.mixer.sound.title }
        return audio.chapter?.title ?? audio.prayer?.recording.title ?? audio.current?.title ?? ""
    }

    private var subtitle: String {
        if audio.reconnecting { return "Reconnecting…" }
        if audio.slowConnection { return "Slow connection · Loading…" }
        if let run = audio.playlist {
            if audio.playlistEnded { return "Playlist complete" }
            if audio.playlistFailed { return "Tap to retry" }
            return "\(run.index + 1)/\(run.tracks.count) · \(run.title)"
        }
        if audio.dailyFailed || audio.chapterFailed || audio.prayerFailed { return "Tap to retry" }
        if audio.isBuffering { return "Loading…" }
        if audio.dailyEnded { return "Return for Amen" }
        if let daily = audio.daily { return daily.plan.segment(at: audio.elapsed).id.rawValue.capitalized + " · " + daily.period.label }
        if audio.prayerEnded || audio.chapterCompleted { return "Finished" }
        if audio.isFullChapter {
            if audio.quietSeconds > 0 { return "Quiet · \(audio.quietSeconds)s" }
            if let number = audio.spokenVerseNumber {
                return "Verse \(number) · " + (audio.localChapterID == nil ? "KJV" : "Offline")
            }
            return "King James Version"
        }
        if audio.prayer != nil, audio.mixer.secondsLeft > 0 {
            return "Sleep · " + PlaybackTime.format(Double(audio.mixer.secondsLeft))
        }
        return audio.prayer?.recording.episode.subtitle ?? audio.current?.subtitle ?? ""
    }

    private var artwork: String {
        if let daily = audio.daily { return daily.period.scene.artwork }
        if audio.isFullChapter { return audio.chapterScene.artwork }
        return audio.prayer?.scene.artwork ?? "AudioArtwork"
    }

    var body: some View {
        VStack(spacing: 6) {
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 3))
            layout {
                Button(action: onOpen) {
                    HStack(spacing: 10) {
                        Image(artwork).resizable().scaledToFill().frame(width: 44, height: 44)
                            .clipShape(.rect(cornerRadius: 13))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).font(.subheadline.weight(.semibold))
                            Text(subtitle).font(.caption).foregroundStyle(Color.prayerIvory.opacity(0.82))
                        }
                        .lineLimit(type.isAccessibilitySize ? 2 : 1)
                        .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .contentShape(.rect)
                }
                .accessibilityLabel("Open player")
                .accessibilityValue(title + ", " + subtitle)
                .accessibilityIdentifier("mini.open")
                .contextMenu {
                    if FeatureFlags.personalPlaylists, let track = audio.currentPlaylistTrack {
                        Button("Add to playlist", systemImage: "text.badge.plus") { destination = track }
                    }
                }
                HStack(spacing: 2) {
                    if let run = audio.playlist, let next = run.next {
                        Button { audio.playPlaylist(next) } label: {
                            Image(systemName: "forward.end.fill").frame(width: 44, height: 44)
                        }.accessibilityLabel("Next track").accessibilityIdentifier("mini.next")
                    }
                    if audio.playlist == nil && audio.isFullChapter && !audio.chapterFailed {
                        ChapterSleepButton(compact: true, tint: .prayerGold) { sleepSheet = true }
                    } else if !audio.playlistEnded && !audio.dailyEnded && !audio.prayerEnded && !audio.playlistFailed {
                        ListeningTimerButton(mini: true)
                    }
                    Button {
                        if audio.dailyEnded || audio.prayerEnded { onOpen() } else { audio.togglePlayPause() }
                    } label: {
                        ZStack {
                            Circle().fill(Color.prayerGold)
                            if audio.isPlaying && audio.isBuffering {
                                ProgressView().tint(Color.prayerBlue)
                            } else {
                                Image(systemName: playbackIcon).font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Color.prayerBlue)
                            }
                        }
                        .frame(width: 40, height: 40)
                        .frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .accessibilityLabel(audio.dailyEnded || audio.prayerEnded ? "Return to prayer" : audio.isPlaying ? "Pause" : "Play")
                    .accessibilityIdentifier("mini.play")
                    Button(action: audio.closeMiniPlayer) {
                        Image(systemName: "xmark").font(.body)
                            .frame(width: 44, height: 44).contentShape(.rect)
                    }
                    .accessibilityLabel("Close player")
                    .accessibilityIdentifier("mini.close")
                }
            }
            MiniProgress(audio: audio).padding(.horizontal, 8)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.prayerIvory)
        .padding(.vertical, 10).padding(.horizontal, 10)
        .frame(maxWidth: 600)
        .background(LinearGradient(colors: [Color(hex: 0x293F55), .prayerBlue],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: .rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
        .sheet(item: $destination) { PlaylistDestination(tracks: [$0]) }
        .sheet(isPresented: $sleepSheet) { ChapterSleepView() }
    }

    private var playbackIcon: String {
        if audio.playlistEnded || audio.playlistUnavailable { return "arrow.counterclockwise" }
        if audio.dailyEnded || audio.prayerEnded { return "chevron.up" }
        if audio.chapterCompleted || audio.prayerFailed || audio.chapterFailed { return "arrow.counterclockwise" }
        return audio.isPlaying ? "pause.fill" : "play.fill"
    }
}

/// Keep frequent playback updates out of the tab bar and navigation hierarchy.
private struct MiniProgress: View {
    let audio: AudioPlayer

    private var fraction: Double {
        if audio.playlistEnded { return 1 }
        if audio.playlist != nil { return audio.playlistPosition / max(0.01, audio.playlistDuration) }
        if audio.resting {
            return 1 - Double(audio.mixer.secondsLeft) / Double(max(1, audio.mixer.timerLength))
        }
        if let range = audio.prayer?.range {
            return (audio.elapsed - range.lowerBound) / max(0.01, range.upperBound - range.lowerBound)
        }
        return audio.duration > 0 ? audio.elapsed / audio.duration : 0
    }

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(Color.prayerIvory.opacity(0.2))
                .overlay(alignment: .leading) {
                    Capsule().fill(Color.prayerGold).frame(width: proxy.size.width * min(1, max(0, fraction)))
                }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}
