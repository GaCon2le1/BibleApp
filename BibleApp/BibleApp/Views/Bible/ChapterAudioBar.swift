import SwiftUI
import BibleFeedKit

struct ChapterAudioBar: View {
    let audio: AudioPlayer
    let night: Bool
    let immersive: Bool
    let total: Int
    let waveform: ChapterWaveform?
    @Binding var panel: ChapterPanel?
    @Binding var scrubbing: Bool
    let sleep: () -> Void
    let queue: () -> Void
    let follow: () -> Void
    let preferences: () -> Void
    let readWithVoice: () -> Void
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.dynamicTypeSize) private var type
    private var tint: Color { immersive ? .prayerGold : night ? Color(hex: 0xF2B09A) : .ribbonRed }
    private var light: Color { immersive ? .prayerBlue : night ? .ribbonInk : .white }
    private var number: Int { audio.spokenVerseNumber ?? 1 }
    private var timed: Bool { audio.chapterTimingsReady(total) }

    var body: some View {
        VStack(spacing: 6) {
            if audio.chapterFailed {
                Label("Can’t load KJV audio", systemImage: "wifi.exclamationmark")
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 24) {
                    Button("Retry", systemImage: "arrow.clockwise") { audio.resume() }
                    Button("Use iOS voice", systemImage: "speaker.wave.2", action: readWithVoice)
                }.foregroundStyle(tint).frame(minHeight: 46)
            } else {
                if !immersive { Divider() }
                ChapterScrubber(audio: audio, total: total, tint: tint, waveform: waveform,
                                scrubbing: $scrubbing, follow: follow) {
                    if audio.chapterCompleted { follow(); audio.resume() } else { panel = .verses }
                }
                transport
                tools.padding(.top, 5)
            }
        }
        .frame(maxWidth: 540)
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
        .buttonStyle(RibbonPressStyle())
    }

    private var transport: some View {
        HStack(spacing: 0) {
            control("backward.end.fill", "Previous verse") { play(max(1, number - 1)) }
                .disabled(!timed || audio.spokenVerseNumber == nil)
            Spacer(minLength: 0)
            control("gobackward.15", "Back 15 seconds") { follow(); audio.skip(by: -15) }
                .disabled(audio.duration == 0)
            Spacer(minLength: 0)
            Button { audio.togglePlayPause() } label: {
                ZStack {
                    if motion.isFull && audio.isPlaying && !audio.isBuffering && audio.quietSeconds == 0 { ChapterPlayHalo(tint: tint) }
                    Circle().fill(tint.gradient)
                    if audio.isBuffering { ProgressView().tint(light) }
                    else {
                        Image(systemName: audio.chapterCompleted ? "arrow.counterclockwise" : audio.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title2.weight(.semibold)).foregroundStyle(light)
                            .contentTransition(motion.isFull ? .symbolEffect(.replace) : .opacity)
                            .animation(motion.gentle, value: audio.isPlaying)
                    }
                }
                .frame(width: 64, height: 64).padding(4)
                .background(tint.opacity(0.10), in: Circle()).contentShape(.circle)
            }
            .accessibilityLabel(audio.isPlaying ? "Pause chapter" : "Play chapter")
            .accessibilityValue(audio.isBuffering ? "Loading" : "")
            Spacer(minLength: 0)
            control("goforward.15", "Forward 15 seconds") { follow(); audio.skip(by: 15) }
                .disabled(audio.duration == 0)
            Spacer(minLength: 0)
            control("forward.end.fill", "Next verse") { play((audio.spokenVerseNumber ?? 0) + 1) }
                .disabled(!timed || (audio.spokenVerseNumber ?? 0) >= total)
        }
        .font(.title2.weight(.medium))
    }

    private func play(_ n: Int) {
        follow()
        audio.playChapterVerse(n, total: total)
    }

    private func control(_ icon: String, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).frame(width: 48, height: 48).contentShape(.rect)
        }.accessibilityLabel(name)
    }

    private var tools: some View {
        let loop = audio.verseLoop
        let label = loop.map { "\($0.pass)/" + ($0.count.map(String.init) ?? "∞") } ?? "Loop"
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0),
                                         count: type.isAccessibilitySize ? 3 : (FeatureFlags.compactLayout ? 5 : 6)), spacing: 4) {
            tool(immersive ? "Scene" : "Text", immersive ? "photo" : "textformat") {
                if immersive { panel = .scene } else { preferences() }
            }.accessibilityIdentifier(immersive ? "chapter.scene" : "chapter.text")
            tool("Sound", "waveform", active: audio.chapterMixer.sound != .voice) { panel = .sound }
                .accessibilityValue(audio.chapterMixer.sound.title)
                .accessibilityIdentifier("chapter.sound")
            if !FeatureFlags.compactLayout {
                tool(label, "repeat", active: loop != nil) { panel = .loop(loop?.verses.lowerBound ?? number) }
                    .disabled(!timed).accessibilityIdentifier("chapter.loop")
            }
            tool(audio.chapterSpeed.formatted() + "×", "speedometer", active: audio.chapterSpeed != 1) { panel = .speed }
                .accessibilityIdentifier("chapter.speed")
            ChapterSleepButton(compact: false, tint: tint, open: sleep)
            if FeatureFlags.compactLayout {
                Menu {
                    Button("Audio queue", systemImage: "list.bullet", action: queue)
                        .accessibilityIdentifier("chapter.queue")
                    Button("Verse loop", systemImage: "repeat") {
                        panel = .loop(loop?.verses.lowerBound ?? number)
                    }
                    .disabled(!timed).accessibilityIdentifier("chapter.loop")
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: "ellipsis.circle").font(.title3).frame(height: 23)
                        Text(loop == nil ? "More" : label).font(.caption.weight(.medium))
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(loop != nil || !audio.chapterQueue.ids.isEmpty ? tint : Color.primary.opacity(0.86))
                }
                .accessibilityIdentifier("chapter.more")
            } else {
                tool("Queue", "list.bullet", active: !audio.chapterQueue.ids.isEmpty, action: queue)
                    .accessibilityIdentifier("chapter.queue")
                    .accessibilityValue("\(audio.chapterQueue.ids.count) chapters")
            }
        }
    }

    private func tool(_ title: String, _ icon: String, active: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                if icon == "waveform", audio.isPlaying && audio.quietSeconds == 0 {
                    ChapterEqualizer(audio: audio, waveform: waveform).frame(height: 23)
                } else {
                    Image(systemName: icon).font(.title3).frame(height: 23)
                }
                Text(title).font(.caption.weight(.medium)).monospacedDigit()
            }
            .foregroundStyle(active ? tint : Color.primary.opacity(0.86))
            .frame(maxWidth: .infinity, minHeight: 50).contentShape(.rect)
        }
    }
}

/// Only the waveform and its clock observe playback ticks.
private struct ChapterScrubber: View {
    let audio: AudioPlayer
    let total: Int
    let tint: Color
    let waveform: ChapterWaveform?
    @Binding var scrubbing: Bool
    let follow: () -> Void
    let open: () -> Void
    @Environment(\.layoutDirection) private var direction
    @GestureState private var target: Double?
    private var position: Double { target ?? audio.elapsed }
    private var reference: String {
        if audio.quietSeconds > 0 { return "Quiet · \(audio.quietSeconds)s" }
        if audio.chapterCompleted && !scrubbing { return "Replay chapter" }
        if audio.loopCompleted && !scrubbing { return "Loop complete" }
        if !audio.chapterTimingsReady(total) {
            return audio.timingFailed || (audio.duration > 0 && audio.chapterTimeline != nil) ? "Timing unavailable" : "Loading…"
        }
        if let n = audio.chapterTimeline?.verse(at: position) { return "Verse \(n) of \(total)" }
        return "Introduction"
    }

    private func seek(_ time: Double) {
        audio.seek(to: time)
        follow()
    }

    private func position(at x: CGFloat, width: CGFloat) -> Double {
        let fraction = min(1, max(0, x / max(1, width)))
        return audio.duration * (direction == .rightToLeft ? 1 - fraction : fraction)
    }

    private var slider: some View {
        Slider(value: Binding(get: { min(position, audio.duration) }, set: seek),
               in: 0...max(audio.duration, 1))
            .accessibilityLabel("Chapter position")
    }

    var body: some View {
        VStack(spacing: 0) {
            let length = audio.duration
            Group {
                if let waveform {
                    let times = audio.chapterTimingsReady(total) ? audio.chapterTimeline?.startsMs ?? [] : []
                    GeometryReader { proxy in
                        ChapterWaveformTrack(waveform: waveform, markers: times.map { Double($0) / 1000 / length },
                                             progress: length > 0 ? position / length : 0, tint: tint)
                            .contentShape(.rect)
                            .gesture(DragGesture(minimumDistance: 0)
                                .updating($target) { drag, value, _ in
                                    value = position(at: drag.location.x, width: proxy.size.width)
                                }
                                .onEnded { drag in
                                    seek(position(at: drag.location.x, width: proxy.size.width))
                                })
                    }
                    .onChange(of: target != nil) { _, dragging in scrubbing = dragging }
                    .accessibilityRepresentation { slider }
                    .padding(.horizontal, 12)
                } else {
                    slider
                }
            }
            .frame(height: 44)
            .disabled(length == 0)
            HStack {
                Text(PlaybackTime.format(position)).accessibilityIdentifier("chapter.elapsed")
                Spacer()
                Button(action: open) {
                    Text(reference).font(.caption.weight(.semibold)).foregroundStyle(tint)
                        .frame(minWidth: 120, minHeight: 44).contentShape(.rect)
                }
                .padding(.vertical, -9)
                .accessibilityIdentifier("chapter.verses")
                Spacer()
                Text(length > 0 ? PlaybackTime.format(length) : "–:––").accessibilityIdentifier("chapter.duration")
            }
            .frame(minHeight: 26)
            .padding(.horizontal, 12)
        }
        .font(.caption.monospacedDigit()).tint(tint)
    }
}
