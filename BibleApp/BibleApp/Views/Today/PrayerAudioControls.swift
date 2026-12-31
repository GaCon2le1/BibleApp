import SwiftUI
import ActivityKit
import BibleFeedKit

enum PrayerPanel: String, Identifiable {
    case scene = "Your scenery", sounds = "Sound mix", sleep = "Sleep timer"
    case eyes = "Eyes closed", verse = "Scripture"
    var id: Self { self }
}

struct PrayerAudioControls: View {
    @Binding var panel: PrayerPanel?
    private let audio = AudioPlayer.shared
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let mix = audio.mixer
        let time = PlaybackTime.format(Double(mix.secondsLeft))
        let layout = type.isAccessibilitySize ? 2 : 4
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: layout), spacing: 4) {
            tool(.scene, "Scene", "photo")
                .accessibilityValue(audio.prayer?.scene.title ?? "")
                .accessibilityIdentifier("prayer.scene")
            tool(.sounds, "Sound", "waveform", active: mix.sound != .voice)
                .accessibilityValue(mix.sound.title)
                .accessibilityIdentifier("prayer.sounds")
            tool(.sleep, mix.secondsLeft > 0 ? time : "Timer", "moon.zzz", active: mix.secondsLeft > 0)
                .accessibilityLabel("Sleep timer")
                .accessibilityValue(mix.secondsLeft > 0 ? time : "Off")
                .accessibilityIdentifier("prayer.timer")
            if FeatureFlags.compactLayout {
                Menu {
                    Button("Eyes closed", systemImage: "eye.closed") { panel = .eyes }
                        .accessibilityIdentifier("prayer.eyes")
                    Button("Scripture", systemImage: "book") { panel = .verse }
                } label: {
                    VStack(spacing: 7) {
                        Image(systemName: "ellipsis.circle").font(.system(size: 21)).frame(height: 24)
                        Text("More").font(.caption.weight(.medium))
                    }
                    .foregroundStyle(Color(hex: 0xD5E1EB))
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .accessibilityIdentifier("prayer.more")
            } else {
                tool(.eyes, "Eyes closed", "eye.closed")
                    .accessibilityIdentifier("prayer.eyes")
            }
        }
    }

    private func tool(_ target: PrayerPanel, _ title: String, _ icon: String, active: Bool = false) -> some View {
        Button { panel = target } label: {
            VStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 21)).frame(height: 24)
                Text(title).font(.caption.weight(.medium)).monospacedDigit()
                    .lineLimit(2).minimumScaleFactor(0.85)
            }
            .foregroundStyle(active ? Color.prayerGold : Color(hex: 0xD5E1EB))
            .frame(maxWidth: .infinity, minHeight: 50)
            .contentShape(.rect)
        }
    }
}

struct PrayerAudioSheet: View {
    let session: PrayerSession
    let panel: PrayerPanel
    let startEyes: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(ScriptureStore.self) private var scripture
    private let audio = AudioPlayer.shared
    @State private var showingLockScreen = false
    private var mix: PrayerMixer { audio.mixer }
    private let ink = Color.prayerIvory
    private let accent = Color.prayerGold
    private let paper = Color.prayerBlue
    private let tile = Color.white.opacity(0.075)

    private var height: CGFloat {
        switch panel {
        case .scene: 478
        case .sounds: 638
        case .sleep: 552
        case .eyes: 465
        case .verse: 406
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    if showingLockScreen {
                        Button("Back", systemImage: "chevron.left") { showingLockScreen = false }
                            .labelStyle(.iconOnly).foregroundStyle(accent)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    Text(showingLockScreen ? "Lock Screen" : panel == .verse ? session.recording.episode.subtitle : panel.rawValue)
                        .font(.ribbonSerif(24, weight: .semibold)).tracking(-0.6)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Done", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .frame(width: 44, height: 44)
                        .background(tile, in: Circle())
                }
                switch panel {
                case .scene: PrayerScenePicker(current: session.scene, choose: audio.choosePrayerScene,
                                               disableVoice: audio.resting && mix.matchesScene)
                case .sounds:
                    if showingLockScreen { lockScreen } else { soundChoices }
                case .sleep: sleepChoices
                case .eyes: instructions
                case .verse: passage
                }
                if mix.unavailable {
                    Text("Couldn’t play this sound. Choose another background.")
                        .font(.footnote).foregroundStyle(accent)
                }
            }
            .frame(maxWidth: 560)
            .foregroundStyle(ink).tint(accent)
            .padding(22)
        }
        .buttonStyle(RibbonPressStyle())
        .presentationBackground(LinearGradient(colors: [Color(hex: 0x24364A), paper], startPoint: .topLeading, endPoint: .bottomTrailing))
        .presentationDetents(type.isAccessibilitySize ? [.large] : [.height(height), .large])
        .presentationCornerRadius(32)
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .onChange(of: audio.prayerEnded) { _, ended in if ended { dismiss() } }
    }

    @ViewBuilder private var instructions: some View {
        Text("Let the screen go dark and listen without looking.")
            .font(.subheadline).foregroundStyle(ink.opacity(0.8))
        VStack(alignment: .leading, spacing: 12) {
            Label("Tap once to play or pause", systemImage: "play")
            Divider()
            Label("Double-tap the left side to go back 5 seconds", systemImage: "gobackward.5")
            Divider()
            Label("Double-tap the right side to skip 5 seconds", systemImage: "goforward.5")
            Divider()
            Label("Press and hold to return", systemImage: "hand.tap")
        }
        .font(.body).fixedSize(horizontal: false, vertical: true)
        primary("Start eyes closed mode") {
            startEyes()
            dismiss()
        }
        .accessibilityIdentifier("eyes.start")
    }

    @ViewBuilder private var passage: some View {
        if let psalm = session.recording.psalm {
            ForEach(psalm.lines, id: \.start) { line in Text(line.text).font(.ribbonSerif(19)) }
        } else if let library = scripture.library {
            let verses = session.timeline.passageIDs.compactMap { library.verse($0, translation: .kjv)?.text }
            if verses.count == session.timeline.passageIDs.count {
                Text("“" + verses.joined(separator: " ") + "”").font(.ribbonSerif(21)).lineSpacing(5)
            } else {
                Text("The text is unavailable. You can still listen to the recording.")
            }
        } else if scripture.loadFailed {
            Text("The text is unavailable. You can still listen to the recording.")
        } else {
            ProgressView()
        }
        Text("King James Version").font(.footnote).foregroundStyle(ink.opacity(0.7))
        if !audio.resting {
            primary(session.quick ? "Listen again" : "Listen from this verse") {
                audio.seek(to: session.quick ? session.range.lowerBound : session.timeline.verseStart)
                if !audio.isPlaying { audio.resume() }
                dismiss()
            }
            .accessibilityIdentifier("prayer.fromVerse")
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.headline)
                .frame(maxWidth: .infinity, minHeight: 54)
                .foregroundStyle(paper).background(accent, in: Capsule())
        }
    }

    @ViewBuilder private var soundChoices: some View {
        VStack(spacing: 9) {
            if !audio.resting {
                Button {
                    audio.choosePrayerSound(session.scene.sound, automatic: true)
                } label: {
                    HStack {
                        Label("Match the scene", systemImage: "photo")
                        Spacer()
                        Text(session.scene.sound.title).font(.footnote)
                        if mix.matchesScene { Image(systemName: "checkmark") }
                    }
                    .foregroundStyle(mix.matchesScene ? accent : ink)
                    .padding(.horizontal, 12).frame(minHeight: 44)
                    .background(tile, in: .rect(cornerRadius: 14))
                }
                .accessibilityIdentifier("sound.automatic")
                .accessibilityAddTraits(mix.matchesScene ? .isSelected : [])
                soundButton(.voice)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9),
                                     count: type.isAccessibilitySize ? 1 : 2), spacing: 9) {
                ForEach(PrayerSound.allCases.filter { $0 != .voice }) { sound in
                    soundButton(sound)
                }
            }
        }
        if !audio.resting {
            level("Voice", value: Binding(get: { mix.voiceLevel }, set: mix.setVoice), minimum: 0.05)
        }
        if mix.sound != .voice {
            level("Background", value: Binding(get: { mix.backgroundLevel }, set: mix.setBackground),
                  minimum: audio.resting ? 0.05 : 0)
            if !audio.resting && !session.quick {
                Text("The background rises gently in quiet moments.").font(.footnote).foregroundStyle(ink.opacity(0.8))
            }
        }
        if audio.resting {
            Button("End sounds") { audio.sleepTimer(seconds: 0) }
                .font(.headline).foregroundStyle(accent).frame(minHeight: 44)
        }
        Button { showingLockScreen = true } label: {
            HStack {
                Label("Lock Screen", systemImage: "lock.iphone")
                Spacer()
                Text("Live Activity").font(.footnote)
                Image(systemName: "chevron.right").font(.caption.bold())
            }
            .font(.subheadline.weight(.semibold))
            .frame(minHeight: 48)
            .padding(.horizontal, 14)
            .background(tile, in: .rect(cornerRadius: 15))
        }
        .accessibilityIdentifier("prayer.lockScreen")
    }

    @ViewBuilder private var lockScreen: some View {
        if let state = LyricsActivityController.shared.lastState,
           let prayer = state.prayer, prayer.sessionID == session.id.uuidString {
            PrayerActivityView(prayer: prayer, line: state.current, playing: state.isPlaying)
                .background(Color(hex: 0x122433), in: .rect(cornerRadius: 24))
                .environment(\.colorScheme, .dark)
        }
        Text("Try the controls above. Tap the Live Activity on your Lock Screen to return to this prayer.")
            .font(.subheadline)
            .fixedSize(horizontal: false, vertical: true)
        Toggle("Show prayer words", isOn: Binding(get: { audio.showPrayerWords }, set: audio.setShowPrayerWords))
            .font(.headline)
            .accessibilityIdentifier("live.words")
        Text("Turn off to hide the words, prayer title and Scripture reference outside Ribbon.")
            .font(.footnote).foregroundStyle(ink.opacity(0.8))
        if !ActivityAuthorizationInfo().areActivitiesEnabled {
            Text("Live Activities are off. Enable them in Settings for Ribbon. Audio controls still work.")
                .font(.subheadline).foregroundStyle(accent)
        }
    }

    private func soundButton(_ sound: PrayerSound) -> some View {
        let selected = mix.sound == sound && !mix.unavailable && (!mix.matchesScene || audio.resting)
        return Button {
            audio.choosePrayerSound(sound)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: sound.symbol).frame(width: 22)
                Text(sound.title).font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if selected { Image(systemName: "checkmark").font(.caption.bold()) }
            }
            .padding(.horizontal, 11).padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 51)
            .foregroundStyle(selected ? paper : ink)
            .background(selected ? accent : tile, in: .rect(cornerRadius: 15))
        }
        .accessibilityLabel(sound.title)
        .accessibilityIdentifier("sound." + sound.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func level(_ title: String, value: Binding<Double>, minimum: Double) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Text(value.wrappedValue, format: .percent.precision(.fractionLength(0)))
                    .font(.subheadline.monospacedDigit())
            }
            Slider(value: value, in: minimum...1, step: 0.01)
                .accessibilityLabel(title)
                .accessibilityValue(value.wrappedValue.formatted(.percent.precision(.fractionLength(0))))
        }
    }

    @State private var advancedTimer = false
    @ViewBuilder private var sleepChoices: some View {
        if mix.secondsLeft > 0 {
            Label("\(PlaybackTime.format(Double(mix.secondsLeft))) remaining", systemImage: "moon.zzz")
                .font(.headline.monospacedDigit())
        }
        if !audio.resting {
            Toggle("Stop at end of prayer",
                   isOn: Binding(get: { mix.stopAtPrayerEnd }, set: audio.setStopAtPrayerEnd))
                .accessibilityIdentifier("sleep.stopAtEnd")
        }
        Text(timerExplanation)
            .font(.subheadline).fixedSize(horizontal: false, vertical: true)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10),
                                 count: type.isAccessibilitySize ? 1 : 2), spacing: 10) {
            ForEach([1, 5, 10, 20, 30, 60], id: \.self) { minutes in
                let selected = mix.timerLength == minutes * 60
                Button {
                    audio.sleepTimer(seconds: minutes * 60)
                    dismiss()
                } label: {
                    HStack {
                        if selected { Image(systemName: "checkmark") }
                        Text("\(minutes) min").font(.headline)
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(selected ? paper : ink)
                    .background(selected ? accent : tile, in: .rect(cornerRadius: 16))
                }
                .accessibilityIdentifier("sleep.\(minutes)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        Button("Custom time & fade options") { advancedTimer = true }
            .frame(minHeight: 44)
            .sheet(isPresented: $advancedTimer, onDismiss: { dismiss() }) { ListeningTimer() }
        if mix.timerLength > 0 {
            Button(audio.resting ? "End sounds" : "Cancel timer") {
                audio.sleepTimer(seconds: 0)
                dismiss()
            }
            .font(.headline).foregroundStyle(accent)
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityIdentifier("sleep.cancel")
        }
    }

    private var timerExplanation: String {
        if audio.resting { return "Keep listening to \(mix.sound.title.lowercased()). Choose a duration to restart the timer." }
        if mix.stopAtPrayerEnd {
            return "Playback stops when the prayer or timer ends, whichever comes first."
        }
        if mix.sound == .voice || mix.backgroundLevel == 0 {
            return "The prayer will repeat in night mode. Pick a background sound to hear the prayer only once."
        }
        return "The prayer plays once in night mode. \(mix.sound.title) continues until the timer ends."
    }
}
