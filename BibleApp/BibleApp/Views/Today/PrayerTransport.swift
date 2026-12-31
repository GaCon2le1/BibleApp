import SwiftUI
import BibleFeedKit

struct PrayerTransport: View {
    let session: PrayerSession
    @Binding var scrubbing: Bool
    var introductory = false
    @State private var scrub: Double?
    @State private var introWaveform: ChapterWaveform?
    private let audio = AudioPlayer.shared

    private var position: Double {
        if introductory && audio.prayer == nil { return session.duration }
        return scrub ?? min(session.duration, max(0, audio.elapsed - session.range.lowerBound))
    }

    var body: some View {
        VStack(spacing: introductory ? 8 : 20) {
            if !audio.resting { progress }
            HStack(spacing: 38) {
                if !audio.resting {
                    Button { audio.skip(by: -5) } label: {
                        Image(systemName: "gobackward.5").frame(width: 48, height: 48).contentShape(.rect)
                    }
                    .accessibilityLabel("Back 5 seconds")
                }
                Button { audio.togglePlayPause() } label: {
                    Group {
                        if audio.isBuffering { ProgressView().tint(introductory ? .white : Color.prayerBlue) }
                        else { Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill") }
                    }
                    .font(.title.weight(.medium))
                    .foregroundStyle(introductory ? .white : Color.prayerBlue)
                    .frame(width: introductory ? 62 : 72, height: introductory ? 62 : 72)
                    .background {
                        if introductory {
                            Circle().fill(Color.ribbonRed)
                        } else {
                            Circle().fill(LinearGradient(colors: [Color(hex: 0xFFE9C5), .prayerGold, Color(hex: 0xF4C78F)],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                        }
                    }
                    .padding(6).background(Color.prayerGold.opacity(introductory ? 0 : 0.08), in: Circle())
                    .shadow(color: .prayerGold.opacity(introductory ? 0 : 0.18), radius: 20)
                }
                .accessibilityLabel(audio.isPlaying ? "Pause" : "Play")
                .accessibilityIdentifier(audio.resting ? "prayer.restToggle" : "prayer.toggle")
                if !audio.resting {
                    Button { audio.skip(by: 5) } label: {
                        Image(systemName: "goforward.5").frame(width: 48, height: 48).contentShape(.rect)
                    }
                    .accessibilityLabel("Forward 5 seconds")
                }
            }
            .font(.title.weight(.regular))
        }
    }

    private var progress: some View {
        VStack(spacing: 0) {
            Slider(value: Binding(get: { position }, set: { scrub = $0 }),
                   in: 0...session.duration) { editing in
                scrubbing = editing
                if !editing, let scrub {
                    audio.seek(to: session.range.lowerBound + scrub)
                    self.scrub = nil
                }
            }
            .opacity(introWaveform == nil ? 1 : 0.03)
            .overlay {
                if let introWaveform {
                    ChapterWaveformTrack(waveform: introWaveform,
                                         progress: position / session.duration, tint: .ribbonRed)
                        .allowsHitTesting(false)
                } else if !session.quick && session.recording.psalm == nil {
                    GeometryReader { proxy in
                        let timeline = session.timeline
                        ForEach([timeline.scripture, timeline.reflection, timeline.quick.lowerBound], id: \.self) { time in
                            let fraction = time / session.duration
                            let width = max(0, proxy.size.width - 28)
                            if abs(position - time) * width > 14 * session.duration {
                                Rectangle().fill(Color.prayerBlue.opacity(0.85)).frame(width: 2, height: 4)
                                    .position(x: 14 + fraction * width, y: proxy.size.height / 2)
                            }
                        }
                    }
                    .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .frame(minHeight: introductory ? 44 : nil)
            .task(id: session.id) {
                if introductory {
                    introWaveform = ChapterWaveform.reading("short." + session.recording.episode.id)
                }
            }
            .accessibilityLabel("Prayer position")
            .accessibilityValue(PlaybackTime.format(position) + " of " + PlaybackTime.format(session.duration))
            HStack {
                Text(PlaybackTime.format(position))
                Spacer()
                Text(PlaybackTime.format(session.duration))
            }
            .font(.caption.monospacedDigit()).opacity(0.9)
        }
        .padding(.horizontal, 10)
    }
}
