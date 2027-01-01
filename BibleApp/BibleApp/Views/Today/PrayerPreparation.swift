import SwiftUI
import AVFoundation
import BibleFeedKit

struct PrayerPreparation: View {
    enum Kind: String, CaseIterable { case short = "Short", guided = "Guided", sleep = "Sleep" }
    let recording: PrayerRecording
    let evening: Bool
    let suggestion: String
    let play: (PrayerChoice, PrayerSound, Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scene
    @State private var kind: Kind
    @State private var sound: PrayerSound
    @State private var breathe = true
    @State private var preparing = false
    @State private var minutes = 20
    @State private var started = false
    @State private var ambient: AVAudioPlayer?

    init(recording: PrayerRecording, mood: RibbonMood?, evening: Bool,
         play: @escaping (PrayerChoice, PrayerSound, Int) -> Void) {
        self.recording = recording
        self.evening = evening
        suggestion = mood?.headline ?? (evening ? "For a quiet evening" : "To begin your day")
        self.play = play
        let restless = mood?.topic == .peace
        _kind = State(initialValue: restless && evening ? .sleep : .short)
        let suggested: PrayerSound = mood?.topic == .anxiety ? .rain :
            (restless ? .ocean : AudioPlayer.shared.mixer.sound)
        _sound = State(initialValue: suggested)
    }

    var body: some View {
        NavigationStack {
            Group {
                if preparing {
                    BreathingHalo(skip: begin)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            PrayerSky(scene: .preferred(evening: evening))
                                .overlay(Color.black.opacity(kind == .sleep ? 0.24 : 0))
                                .frame(height: 142)
                                .overlay {
                                    LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                                }
                                .overlay(alignment: .bottomLeading) {
                                    Text(suggestion).font(.ribbonSerif(21, weight: .medium))
                                        .foregroundStyle(.white).padding(16)
                                }
                                .clipShape(.rect(cornerRadius: 20))
                            HStack(spacing: 14) {
                                Image("Mood" + recording.mood.name).resizable().scaledToFit().frame(width: 58, height: 58)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(recording.mood.prayerTitle).font(.ribbonSerif(22, weight: .semibold))
                                    Text(recording.episode.subtitle).font(.subheadline).foregroundStyle(Color.ribbonMuted)
                                }
                            }
                            VStack(alignment: .leading, spacing: 10) {
                                Text("How much time do you have?").font(.headline)
                                Picker("Prayer length", selection: $kind) {
                                    ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                                }.pickerStyle(.segmented)
                                if kind == .sleep {
                                    Picker("Sleep timer", selection: $minutes) {
                                        ForEach([10, 20, 30, 60], id: \.self) { Text("\($0) min").tag($0) }
                                    }.pickerStyle(.segmented)
                                    Text(sound == .voice ? "The voice repeats until the timer ends." :
                                         "After the guided prayer, the sound continues and gently fades.")
                                        .font(.footnote).foregroundStyle(Color.ribbonMuted)
                                }
                            }
                            VStack(spacing: 0) {
                                HStack {
                                    Text("Sound")
                                    Spacer()
                                    Picker("Sound", selection: $sound) {
                                        ForEach(PrayerSound.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                                    }.labelsHidden()
                                }.frame(minHeight: 54)
                                Divider()
                                Toggle(isOn: $breathe) {
                                    Text("Breathe first")
                                    Text("Two slow breaths · 16 sec").font(.footnote).foregroundStyle(Color.ribbonMuted)
                                }.frame(minHeight: 70)
                                .accessibilityIdentifier("prepare.breathe")
                            }
                            .padding(.horizontal, 16).padding(.vertical, 4)
                            .background(Color.ribbonPaper, in: .rect(cornerRadius: 20))
                            Button {
                                if breathe {
                                    AudioPlayer.shared.pause()
                                    preparing = true
                                    startAmbient()
                                } else { begin() }
                            } label: {
                                Label("Begin · " + duration, systemImage: breathe ? "wind" : "play.fill")
                            }
                            .buttonStyle(RibbonActionStyle())
                            .accessibilityIdentifier("prepare.begin")
                        }.padding(.horizontal, 22).padding(.vertical, 14).frame(maxWidth: 560)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.ribbonCream)
            .navigationTitle(preparing ? "" : "Personalize prayer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .tint(.ribbonRed)
        .foregroundStyle(Color.ribbonInk)
        .onChange(of: scene) { _, phase in
            if phase != .active && preparing {
                preparing = false
                ambient?.stop()
            }
        }
        .onChange(of: AudioPlayer.shared.isPlaying) { _, playing in
            if playing && preparing { preparing = false; ambient?.stop() }
        }
        .onDisappear { ambient?.stop() }
    }

    private var duration: String {
        if kind == .sleep { return "\(minutes) min" }
        return PlaybackTime.format(kind == .short ? recording.quickDuration : recording.episode.durationSeconds)
    }

    private func startAmbient() {
        guard sound != .voice, let url = Bundle.main.url(forResource: "ambience-" + sound.rawValue, withExtension: "caf"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.volume = 0
        player.numberOfLoops = -1
        AudioPlayer.shared.beginPreview(player)
        player.play()
        player.setVolume(Float(AudioPlayer.shared.mixer.backgroundLevel), fadeDuration: 1.6)
        ambient = player
    }

    private func begin() {
        guard !started, scene == .active else { return }
        started = true
        ambient?.setVolume(0, fadeDuration: 0.25)
        play(PrayerChoice(recording, quick: kind == .short), sound, kind == .sleep ? minutes * 60 : 0)
    }
}

private struct BreathingHalo: View {
    let skip: () -> Void
    @Environment(\.ribbonMotion) private var motion
    @State private var inhale = false
    @State private var step = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("A MOMENT OF STILLNESS").font(.caption.bold()).tracking(1.4)
                    .foregroundStyle(Color.ribbonSage)
                ZStack {
                    ForEach(1...3, id: \.self) { ring in
                        Circle().fill(Color.ribbonSage.opacity(0.09))
                            .padding(CGFloat(ring * 15))
                    }
                    .scaleEffect(!motion.isFull || inhale ? 1 : 0.73)
                    .animation(motion.isFull ? .easeInOut(duration: 4) : nil, value: inhale)
                    VStack(spacing: 10) {
                        Image(systemName: "wind").font(.title).foregroundStyle(Color.ribbonSage)
                        Text(inhale ? "Breathe in" : "Breathe out").font(.ribbonSerif(25, weight: .medium))
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                }.frame(maxWidth: 350).aspectRatio(1, contentMode: .fit)
                Text("Breath \(step / 2 + 1) of 2").foregroundStyle(Color.ribbonMuted)
                Button("Skip to prayer", action: skip).font(.headline).frame(minHeight: 48)
                    .accessibilityIdentifier("prepare.skip")
            }.padding(.vertical, 28)
        }
        .task {
            for index in 0..<4 {
                step = index
                inhale = index.isMultiple(of: 2)
                if UIAccessibility.isVoiceOverRunning {
                    UIAccessibility.post(notification: .announcement, argument: inhale ? "Breathe in" : "Breathe out")
                }
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
            }
            guard !Task.isCancelled else { return }
            skip()
        }
    }
}
