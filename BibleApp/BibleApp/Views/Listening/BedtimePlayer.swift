import SwiftUI
import BibleFeedKit

struct BedtimePlayer: View {
    private enum Panel: Int, Identifiable {
        case sound, mix, timer, order
        var id: Self { self }
    }
    private let audio = AudioPlayer.shared
    private let smart = SmartListening.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var panel: Panel?
    @State private var dim = false
    @State private var interaction = 0

    private var fading: Bool { motion.isFull && audio.isPlaying && !voiceOver && panel == nil }

    var body: some View {
        GeometryReader { proxy in
            if let run = audio.playlist {
                ScrollView {
                    VStack(spacing: 0) {
                        header(run).opacity(dim ? 0.3 : 1)
                        Spacer(minLength: max(70, proxy.size.height * 0.31 - 18))
                        Button { panel = .order } label: {
                            Label("\(run.title.uppercased())  ·  \(run.index + 1) OF \(run.tracks.count)", systemImage: "list.bullet")
                                .font(.caption.bold()).tracking(1).foregroundStyle(Color.prayerGold)
                                .frame(minHeight: 40)
                        }
                        .accessibilityIdentifier("bedtime.order")
                        BedtimeTitle(run: run)
                        PlaylistCaption(bedtime: true).padding(.top, 8)
                        Spacer(minLength: 12)
                        VStack(spacing: 18) {
                            BedtimeProgress(track: run.current).id(run.current)
                            transport(run)
                            HStack(spacing: 10) {
                                let sound = audio.listeningMixer.sound
                                tool(.sound, sound == .voice ? "Sound" : sound.rawValue.capitalized,
                                     sound.symbol, active: sound != .voice)
                                tool(.mix, "Mix", "slider.horizontal.3")
                                tool(.timer, audio.timerText ?? "Timer", "timer", active: audio.timerText != nil)
                            }
                            .disabled(audio.playlistEnded || audio.playlistFailed)
                        }
                        .opacity(dim ? 0.3 : 1)
                    }
                    .padding(.horizontal, 24).padding(.bottom, 12)
                    .frame(maxWidth: 560).frame(minHeight: proxy.size.height).frame(maxWidth: .infinity)
                    .contentShape(.rect)
                }
                .scrollIndicators(.hidden)
            }
        }
        .simultaneousGesture(TapGesture().onEnded { interaction += 1 })
        .simultaneousGesture(DragGesture(minimumDistance: 8).onEnded { _ in interaction += 1 })
        .onChange(of: fading) { interaction += 1 }
        .task(id: interaction) {
            dim = false
            guard fading else { return }
            do { try await Task.sleep(for: .seconds(9)) } catch { return }
            if fading { dim = true }
        }
        .animation(motion.animation(.easeInOut(duration: 0.75)), value: dim)
        .multilineTextAlignment(.center).buttonStyle(.plain)
        .foregroundStyle(Color.prayerIvory)
        .background { PrayerLandscape(scene: .night, dimmed: false, active: audio.isPlaying).ignoresSafeArea() }
        .preferredColorScheme(.dark)
        .sheet(item: $panel) { value in
            switch value {
            case .timer: ListeningTimer()
            case .mix, .sound: NightSoundSheet(showMix: value == .mix)
            case .order:
                NavigationStack {
                    List {
                        if let run = audio.playlist {
                            ForEach(run.tracks) { track in
                                Button {
                                    if let i = run.tracks.firstIndex(of: track), let chosen = run.selecting(i) {
                                        audio.playPlaylist(chosen)
                                        panel = nil
                                    }
                                } label: {
                                    HStack {
                                        Image(systemName: track == run.current ? "waveform" : "play.fill")
                                        PlaylistTrackLabel(track: track)
                                    }
                                }.accessibilityIdentifier("bedtime.jump." + track.id)
                            }
                            Button("Open standard player", systemImage: "rectangle.stack") {
                                panel = nil
                                smart.bedtime = false
                                audio.flushListeningTime()
                            }
                            Button("Stop playlist", role: .destructive) {
                                panel = nil
                                audio.closeMiniPlayer()
                            }
                        }
                    }
                    .navigationTitle("Play order").navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Done") { panel = nil } }
                }.tint(Color.ribbonRed).environment(\.colorScheme, .light)
            }
        }
    }

    private func header(_ run: PlaylistRun) -> some View {
        let saved = smart.isFavorite(run.current)
        return HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down").frame(width: 44, height: 44)
            }.accessibilityLabel("Minimize").accessibilityIdentifier("bedtime.minimize")
            Spacer()
            Label("BEDTIME MODE", systemImage: "moon.stars").font(.caption.bold()).tracking(1.5)
            Spacer()
            Button { smart.toggle(run.current) } label: {
                Image(systemName: saved ? "heart.fill" : "heart")
                    .foregroundStyle(saved ? Color.prayerGold : .prayerIvory).frame(width: 44, height: 44)
            }
            .accessibilityLabel(saved ? "Remove favorite" : "Save favorite")
            .accessibilityIdentifier("bedtime.heart")
        }.font(.title3)
    }

    private func transport(_ run: PlaylistRun) -> some View {
        HStack(spacing: 0) {
            Button { if let previous = run.previous { audio.playPlaylist(previous) } } label: {
                Image(systemName: "backward.end.fill").frame(width: 44, height: 50)
            }.disabled(run.previous == nil).accessibilityLabel("Previous track").accessibilityIdentifier("bedtime.previous")
            Spacer(minLength: 1)
            skip(-15)
            Spacer(minLength: 1)
            Button { audio.togglePlayPause() } label: {
                let icon = audio.playlistFailed || audio.playlistEnded ? "arrow.counterclockwise" :
                    audio.isPlaying ? "pause.fill" : "play.fill"
                Image(systemName: icon).font(.title).foregroundStyle(Color.prayerBlue)
                    .frame(width: 72, height: 72).background(Color.prayerGold, in: Circle())
                    .shadow(color: .prayerGold.opacity(0.24), radius: 18)
            }
            .accessibilityIdentifier("bedtime.toggle")
            .accessibilityLabel(audio.playlistFailed ? "Retry" : audio.isPlaying ? "Pause" : "Play")
            Spacer(minLength: 1)
            skip(15)
            Spacer(minLength: 1)
            Button { if let next = run.next { audio.playPlaylist(next) } } label: {
                Image(systemName: "forward.end.fill").frame(width: 44, height: 50)
            }.disabled(run.next == nil).accessibilityLabel("Next track").accessibilityIdentifier("bedtime.next")
        }.font(.title2)
    }

    private func skip(_ amount: Double) -> some View {
        Button { audio.skip(by: amount) } label: {
            Image(systemName: amount < 0 ? "gobackward.15" : "goforward.15").frame(width: 44, height: 50)
        }.accessibilityLabel(amount < 0 ? "Back 15 seconds" : "Forward 15 seconds")
            .disabled(audio.playlistFailed || audio.playlistEnded || audio.smartRest || audio.isBuffering)
    }

    private func tool(_ target: Panel, _ name: String, _ symbol: String, active: Bool = false) -> some View {
        Button { panel = target } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.title3)
                Text(name).monospacedDigit().font(.caption.weight(.medium)).lineLimit(2)
            }
            .foregroundStyle(active ? Color.prayerGold : .prayerIvory)
            .frame(maxWidth: .infinity, minHeight: 70)
            .background((active ? Color.prayerGold : .white).opacity(0.09), in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke((active ? Color.prayerGold : .white).opacity(0.16)))
        }.accessibilityIdentifier("bedtime.\(target)")
    }
}

private struct BedtimeTitle: View {
    let run: PlaylistRun
    @Environment(ScriptureStore.self) private var library
    private let audio = AudioPlayer.shared
    private var title: String {
        if audio.smartRest { return "Rest" }
        if let psalm = audio.prayer?.recording.psalm {
            let parts = psalm.verseID.split(separator: ".")
            if parts.count == 3, let start = Int(parts[2]) {
                let index = psalm.lines.lastIndex { $0.start <= audio.elapsed } ?? 0
                return "Psalm \(parts[1]):\(start + index)"
            }
        }
        if let chapter = audio.chapter, let number = audio.spokenVerseNumber { return "\(chapter.title):\(number)" }
        return run.current.metadata(library).title
    }
    var body: some View {
        Text(title).font(.ribbonSerif(29, weight: .semibold)).accessibilityIdentifier("bedtime.title")
    }
}

private struct BedtimeProgress: View {
    let track: PlaylistTrack
    private let audio = AudioPlayer.shared
    @State private var waveform: ChapterWaveform?
    @State private var scrub: Double?
    var body: some View {
        let duration = max(0.01, audio.playlistDuration)
        let position = min(duration, scrub ?? audio.playlistPosition)
        VStack(spacing: 0) {
            Slider(value: Binding(get: { position }, set: { scrub = $0 }), in: 0...duration) { editing in
                if !editing, let target = scrub {
                    audio.seek(to: target + (audio.prayer?.range.lowerBound ?? audio.clip?.range?.lowerBound ?? 0))
                    scrub = nil
                }
            }
            .accessibilityLabel("Track position")
            .opacity(waveform == nil ? 1 : 0.03)
            .overlay {
                if let waveform {
                    ChapterWaveformTrack(waveform: waveform, progress: position / duration, tint: .prayerGold)
                        .allowsHitTesting(false)
                }
            }
            .tint(Color.prayerGold).frame(height: 44)
            .disabled(audio.playlistFailed || audio.playlistEnded || audio.smartRest || audio.isBuffering)
            HStack { Text(PlaybackTime.format(position)).accessibilityIdentifier("bedtime.elapsed")
                Spacer(); Text(PlaybackTime.format(duration)) }
                .font(.caption.monospacedDigit())
        }
        .task(id: track) {
            if track.kind == .chapter, let id = audio.chapter?.id {
                waveform = await ChapterWaveform.load(id)
            } else if track.kind != .daily {
                let short = track.kind == .prayer ? ChapterWaveform.reading("short." + track.key) : nil
                waveform = short ?? ChapterWaveform.reading(track.key)
            }
        }
    }
}

private struct NightSoundSheet: View {
    @State var showMix: Bool
    @Environment(\.dismiss) private var dismiss
    private let audio = AudioPlayer.shared
    private let mix = AudioPlayer.shared.listeningMixer
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if showMix {
                        level("Voice", value: Binding(get: { mix.voiceLevel }, set: mix.setVoice), minimum: 0.05)
                        level("Background", value: Binding(get: { mix.backgroundLevel }, set: mix.setBackground),
                              minimum: audio.smartRest ? 0.01 : 0)
                        HStack {
                            Button(mix.sound.title, systemImage: mix.sound.symbol) { showMix = false }
                            Spacer()
                            Button(audio.isPlaying ? "Pause" : "Play", systemImage: audio.isPlaying ? "pause.fill" : "play.fill") {
                                audio.togglePlayPause()
                            }
                        }.buttonStyle(.bordered)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 138))], spacing: 12) {
                            ForEach(PrayerSound.allCases) { sound in
                                Button {
                                    mix.choose(sound)
                                    if !mix.unavailable { dismiss() }
                                } label: {
                                    Label(sound.title, systemImage: sound.symbol)
                                        .frame(maxWidth: .infinity, minHeight: 58)
                                        .background(.white.opacity(0.09), in: .rect(cornerRadius: 16))
                                }
                                .disabled(audio.smartRest && sound == .voice)
                                .foregroundStyle(mix.sound == sound ? Color.prayerGold : .prayerIvory)
                                .accessibilityIdentifier("bedtime.sound." + sound.rawValue)
                            }
                            Button("Mix", systemImage: "slider.horizontal.3") { showMix = true }.frame(minHeight: 50)
                        }
                    }
                    if mix.unavailable { Text("This sound is unavailable. Choose another sound.") }
                }.padding(24)
            }
            .background(Color.prayerBlue)
            .navigationTitle(showMix ? "Audio mix" : "Background sounds").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("mix.done") }
        }
        .foregroundStyle(Color.prayerIvory).environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark).tint(Color.prayerGold)
        .presentationDetents([.height(370), .large]).presentationCornerRadius(32)
    }

    private func level(_ name: String, value: Binding<Double>, minimum: Double) -> some View {
        VStack {
            HStack { Text(name); Spacer(); Text(value.wrappedValue, format: .percent.precision(.fractionLength(0))) }
            Slider(value: value, in: minimum...1).accessibilityLabel(name)
        }
    }
}
