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
    let downloads: () -> Void
    let follow: () -> Void
    let preferences: () -> Void
    let readWithVoice: () -> Void
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.dynamicTypeSize) private var type
    private var tint: Color { immersive ? .prayerGold : night ? Color(hex: 0xF2B09A) : .ribbonRed }
    private var light: Color { immersive ? .prayerBlue : night ? .ribbonInk : .white }
    private var number: Int { audio.spokenVerseNumber ?? 1 }
    private var timed: Bool { !audio.chapterSeekUnavailable && audio.chapterTimingsReady(total) }

    var body: some View {
        VStack(spacing: 6) {
            if audio.chapterFailed {
                Label("Can’t load KJV audio. Check your connection.", systemImage: "wifi.exclamationmark")
                    .font(.subheadline.weight(.semibold))
                type.ribbonRow(spacing: 16) {
                    Button("Retry", systemImage: "arrow.clockwise") { audio.resume() }
                        .frame(minHeight: 44).accessibilityIdentifier("chapter.retry")
                    Button("Use iOS voice", systemImage: "speaker.wave.2", action: readWithVoice)
                }.foregroundStyle(tint).frame(minHeight: 46)
            } else {
                if !immersive { Divider() }
                ChapterScrubber(audio: audio, total: total, tint: tint, waveform: waveform,
                                scrubbing: $scrubbing, follow: follow) {
                    if audio.chapterCompleted { follow(); audio.resume() } else { panel = .verses }
                }
                transport.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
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
                .disabled(audio.chapterSeekUnavailable)
            Spacer(minLength: 0)
            Button { audio.togglePlayPause() } label: {
                ZStack {
                    if motion.isFull && audio.isPlaying && !audio.isBuffering && audio.quietSeconds == 0 { ChapterPlayHalo(tint: tint) }
                    Circle().fill(tint.gradient)
                    if audio.isBuffering {
                        ProgressView().tint(light).accessibilityHidden(true).allowsHitTesting(false)
                    }
                    else {
                        Image(systemName: audio.chapterCompleted ? "arrow.counterclockwise" : audio.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title2.weight(.semibold)).foregroundStyle(light)
                            .contentTransition(motion.isFull ? .symbolEffect(.replace) : .opacity)
                            .animation(motion.gentle, value: audio.isPlaying)
                    }
                }
                .frame(width: 64, height: 64).padding(4)
                .background(tint.opacity(0.10), in: Circle()).contentShape(.rect)
            }
            .accessibilityLabel(audio.isPlaying ? "Pause chapter" : "Play chapter")
            .accessibilityValue(audio.isBuffering ? "Loading" : "")
            Spacer(minLength: 0)
            control("goforward.15", "Forward 15 seconds") { follow(); audio.skip(by: 15) }
                .disabled(audio.chapterSeekUnavailable)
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
                                         count: type.ribbonStacked && !type.isAccessibilitySize ? 3 : 6), spacing: 4) {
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
                if let id = audio.chapter?.firstVerseID {
                    ChapterSaveButton(id: id, tint: tint, iconOnly: type.isAccessibilitySize, manage: downloads)
                }
                Menu {
                    Button("Audio queue", systemImage: "list.bullet", action: queue)
                        .accessibilityIdentifier("chapter.queue")
                    Button("Verse loop", systemImage: "repeat") {
                        panel = .loop(loop?.verses.lowerBound ?? number)
                    }
                    .disabled(!timed).accessibilityIdentifier("chapter.loop")
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: "ellipsis.circle").font(.title3).dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(height: 23)
                        if !type.isAccessibilitySize {
                            Text(loop == nil ? "More" : label).font(.caption.weight(.medium))
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(loop != nil || !audio.chapterQueue.ids.isEmpty ? tint : Color.primary.opacity(0.86))
                }
                .accessibilityLabel(loop == nil ? "More" : "More, " + label)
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
                    Image(systemName: icon).font(.title3).dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(height: 23)
                }
                if !type.isAccessibilitySize {
                    Text(title).font(.caption.weight(.medium)).monospacedDigit()
                }
            }
            .foregroundStyle(active ? tint : Color.primary.opacity(0.86))
            .frame(maxWidth: .infinity, minHeight: 50).contentShape(.rect)
        }
        .accessibilityLabel(title)
    }
}

struct ChapterSaveButton: View {
    let id: String
    let tint: Color
    let iconOnly: Bool
    let manage: () -> Void
    private let files = ChapterDownloads.shared

    var body: some View {
        let saved = files.saved[id] != nil
        let busy = files.pending.contains(id)
        let failed = files.scanFailed || files.failures[id] != nil
        let progress = (files.progress[id] ?? 0).formatted(.percent.precision(.fractionLength(0)))
        let title = saved ? "Saved" : busy ? progress : failed ? "Retry" : "Save"
        let symbol = saved ? "checkmark.circle.fill" :
            failed ? "arrow.clockwise.circle" : "arrow.down.circle"
        Button {
            if saved || busy { manage() }
            else if files.scanFailed { files.retryScan() }
            else { files.download([id]) }
        } label: {
            VStack(spacing: 5) {
                if busy {
                    ProgressView().controlSize(.small).frame(height: 23)
                } else {
                    Image(systemName: symbol).font(.title3).dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(height: 23)
                }
                if !iconOnly { Text(title).font(.caption.weight(.medium)).monospacedDigit() }
            }
            .foregroundStyle(saved || busy || failed ? tint : Color.primary.opacity(0.86))
            .frame(minWidth: 44, maxWidth: iconOnly ? 44 : .infinity, minHeight: iconOnly ? 44 : 50)
            .contentShape(.rect)
        }
        .accessibilityLabel(saved ? "Manage downloaded chapter" : busy ? "Downloading chapter" :
                            failed ? "Retry chapter download" : "Download chapter")
        .accessibilityValue(busy ? progress : files.failures[id] ?? "")
        .accessibilityIdentifier("chapter.save." + id)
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
    @Environment(\.dynamicTypeSize) private var type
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

    private var versePicker: some View {
        Button(action: open) {
            Text(reference).font(.caption.weight(.semibold)).foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 120, minHeight: 44).contentShape(.rect)
        }
        .accessibilityIdentifier("chapter.verses")
        .disabled(audio.chapterSeekUnavailable)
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
                if audio.reconnecting || audio.slowConnection {
                    Label(audio.reconnecting ? "Reconnecting to audio…" : "Slow connection. Still loading audio…", systemImage: "wifi")
                        .font(.footnote).accessibilityIdentifier("chapter.slow")
                } else if let waveform {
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
            .frame(minHeight: 44)
            .frame(height: audio.reconnecting || audio.slowConnection ? nil : 44)
            .disabled(audio.chapterSeekUnavailable && !audio.reconnecting && !audio.slowConnection)
            HStack {
                Text(PlaybackTime.format(position)).accessibilityIdentifier("chapter.elapsed")
                Spacer()
                if !type.isAccessibilitySize { versePicker; Spacer() }
                Text(length > 0 ? PlaybackTime.format(length) : "–:––").accessibilityIdentifier("chapter.duration")
            }
            .lineLimit(1).minimumScaleFactor(0.72)
            .frame(minHeight: 44)
            .padding(.horizontal, 12)
            if type.isAccessibilitySize { versePicker }
        }
        .font(.caption.monospacedDigit()).tint(tint)
    }
}
