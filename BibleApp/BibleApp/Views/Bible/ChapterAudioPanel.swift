import SwiftUI
import BibleFeedKit

enum ChapterPanel: Identifiable, Equatable {
    case scene, sound, speed, verses, loop(Int)
    var id: String {
        switch self {
        case .scene: "Your scenery"
        case .sound: "Sound mix"
        case .speed: "Playback speed"
        case .verses: "Listen from verse"
        case .loop: "Verse loop"
        }
    }
}

struct ChapterAudioPanel: View {
    let panel: ChapterPanel
    let verses: [ScriptureVerse]
    let follow: () -> Void
    let state: UserState
    let editNote: (ScriptureVerse) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    private let audio = AudioPlayer.shared
    private var mix: PrayerMixer { audio.chapterMixer }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(panel.id).font(.ribbonSerif(24, weight: .semibold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Done", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly).frame(width: 44, height: 44)
                        .background(.white.opacity(0.09), in: Circle())
                        .accessibilityIdentifier("chapter.done")
                }
                switch panel {
                case .scene:
                    PrayerScenePicker(current: audio.chapterScene, choose: audio.setChapterScene)
                case .sound:
                    sound
                case .speed:
                    ForEach([0.75, 1, 1.25, 1.5, 1.75, 2] as [Float], id: \.self) { speed in
                        choice(speed == 1 ? "1×  ·  Normal" : speed.formatted() + "×",
                               "speedometer", selected: audio.chapterSpeed == speed) {
                            audio.setChapterSpeed(speed)
                            dismiss()
                        }
                        .accessibilityIdentifier("chapter.rate.\(Int(speed * 100))")
                    }
                case .verses:
                    verseList
                case .loop(let number):
                    LoopEditor(number: number, total: verses.count, follow: follow)
                    if let verse = verses.first(where: { $0.number == number }) {
                        Divider()
                        HStack {
                            Button(state.savedSet.contains(verse.id) ? "Remove bookmark" : "Save", systemImage: "bookmark") {
                                state.toggleSaved(verse.id)
                            }
                            Spacer()
                            Button(state.highlightIDs.contains(verse.id) ? "Remove highlight" : "Highlight", systemImage: "highlighter") {
                                state.toggleHighlight(verse.id)
                            }
                            Spacer()
                            Button("Note", systemImage: "square.and.pencil") {
                                editNote(verse)
                                dismiss()
                            }
                            Spacer()
                            ShareLink(item: verse.shareText)
                        }.font(.title3).labelStyle(.iconOnly).padding(.horizontal, 12).frame(minHeight: 44)
                    }
                }
            }
            .frame(maxWidth: 560)
            .padding(22)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(RibbonPressStyle())
        .foregroundStyle(Color.prayerIvory)
        .tint(Color.prayerGold)
        .presentationDetents(type.isAccessibilitySize ? [.large] : [.height(height), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(LinearGradient(colors: [Color(hex: 0x24364A), .prayerBlue],
                                               startPoint: .topLeading, endPoint: .bottomTrailing))
        .preferredColorScheme(.dark)
    }

    private var height: CGFloat {
        switch panel {
        case .scene: 478
        case .speed: 470
        case .sound: 610
        case .loop: 608
        case .verses: 540
        }
    }

    @ViewBuilder private var verseList: some View {
        Button("Play from the beginning", systemImage: "arrow.counterclockwise") {
            follow()
            audio.seek(to: 0)
            if !audio.isPlaying { audio.resume() }
            dismiss()
        }
        .frame(minHeight: 44).foregroundStyle(Color.prayerGold)
        .accessibilityIdentifier("chapter.restart")
        if audio.chapterTimingsReady(verses.count) {
            LazyVStack(spacing: 0) {
                ForEach(verses) { verse in
                    Button {
                        follow()
                        audio.playChapterVerse(verse.number, total: verses.count)
                        dismiss()
                    } label: {
                        HStack(spacing: 14) {
                            Text(verse.number.formatted()).bold().frame(minWidth: 22)
                            Text(verse.listeningText).lineLimit(2).multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "play.fill").font(.caption)
                        }
                        .frame(minHeight: 60).contentShape(.rect)
                        .foregroundStyle(verse.number == audio.spokenVerseNumber ? Color.prayerGold : .prayerIvory)
                    }
                    .accessibilityIdentifier("chapter.jump.\(verse.number)")
                    Divider()
                }
            }
        } else {
            Text(audio.timingFailed || audio.chapterTimeline != nil ? "Verse timing is unavailable for this chapter." : "Loading verse timing…")
        }
    }

    @ViewBuilder private var sound: some View {
        VStack(spacing: 4) {
            choice("Match the scene", "photo", selected: mix.matchesScene) {
                mix.choose(audio.chapterScene.sound, automatic: true)
            }.accessibilityIdentifier("chapter.sound.auto")
            ForEach(PrayerSound.allCases) { sound in
                choice(sound.title, sound.symbol, selected: !mix.matchesScene && mix.sound == sound) {
                    mix.choose(sound)
                }.accessibilityIdentifier("chapter.sound." + sound.rawValue)
            }
        }
        if mix.unavailable { Text("Couldn’t play this background. Choose another sound.").font(.footnote) }
        volume("Voice", value: Binding(get: { mix.voiceLevel }, set: mix.setVoice), minimum: 0.05)
        if mix.sound != .voice {
            volume(mix.sound.title, value: Binding(get: { mix.backgroundLevel }, set: mix.setBackground), minimum: 0)
        }
    }

    private func volume(_ name: String, value: Binding<Double>, minimum: Double) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(name)
                Spacer()
                Text(value.wrappedValue, format: .percent.precision(.fractionLength(0))).foregroundStyle(Color.prayerGold)
            }.font(.subheadline.weight(.medium))
            Slider(value: value, in: minimum...1, step: 0.01).accessibilityLabel(name)
        }
    }

    private func choice(_ title: String, _ symbol: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol).frame(width: 26)
                Text(title)
                Spacer()
                if selected { Image(systemName: "checkmark") }
            }
            .frame(minHeight: 46).contentShape(.rect)
            .foregroundStyle(selected ? Color.prayerGold : Color.prayerIvory)
            .overlay(alignment: .bottom) { Divider() }
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct LoopEditor: View {
    @Environment(\.dynamicTypeSize) private var type
    let total: Int
    let follow: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var first: Int
    @State private var last: Int
    @State private var count: Int
    @State private var gap: Int
    private let audio = AudioPlayer.shared

    init(number: Int, total: Int, follow: @escaping () -> Void) {
        self.total = total
        self.follow = follow
        let active = AudioPlayer.shared.verseLoop
        _first = State(initialValue: number)
        _last = State(initialValue: active?.verses.lowerBound == number ? active?.verses.upperBound ?? number : number)
        _count = State(initialValue: active.map { $0.count ?? 0 } ?? 3)
        _gap = State(initialValue: active?.gap ?? 0)
    }

    var body: some View {
        if audio.chapterTimingsReady(total) {
            verseSelector("From verse", field: "from", selection: Binding(get: { first }, set: {
                first = $0
                last = max(first, last)
            }))
            verseSelector("Through verse", field: "to", selection: Binding(get: { last }, set: {
                last = $0
                first = min(first, last)
            }))
            if audio.chapterSleep == .endOfChapter {
                Text("Starting a loop cancels the end-of-chapter timer.").font(.footnote)
            }
            choices("Repeat", field: "count", values: [3, 5, 0], selected: $count) { $0 == 0 ? "∞" : "\($0)×" }
            choices("Quiet between repeats", field: "gap", values: [0, 3, 5, 10], selected: $gap) { "\($0)s" }
            Button {
                follow()
                audio.startVerseLoop(first...last, total: total, count: count == 0 ? nil : count, gap: gap)
                dismiss()
            } label: {
                Label(first == last ? "Loop verse \(first)" : "Loop verses \(first)–\(last)", systemImage: "repeat")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(Color.prayerBlue).background(Color.prayerGold, in: Capsule())
            }.accessibilityIdentifier("chapter.loop.start")
            if audio.verseLoop != nil {
                Button("Turn off loop") { audio.stopVerseLoop(); dismiss() }
                    .frame(maxWidth: .infinity, minHeight: 44).foregroundStyle(Color.prayerGold)
                    .accessibilityIdentifier("chapter.loop.stop")
            }
        } else {
            Text("Verse timing is unavailable for this chapter.")
        }
    }

    @ViewBuilder private func verseSelector(_ title: String, field: String, selection: Binding<Int>) -> some View {
        if total <= 6 {
            choices(title, field: field, values: Array(1...total), selected: selection) { String($0) }
        } else {
            HStack {
                Text(title)
                Spacer()
                Picker(title, selection: selection) {
                    ForEach(1...total, id: \.self) { number in Text("Verse \(number)").tag(number) }
                }
                .labelsHidden().pickerStyle(.menu)
                .accessibilityIdentifier("chapter.loop." + field)
            }
            .frame(minHeight: 54)
        }
    }

    private func choices(_ title: String, field: String, values: [Int], selected: Binding<Int>,
                         label: @escaping (Int) -> String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title).font(.subheadline.weight(.medium))
            let columns = type.isAccessibilitySize ? min(2, values.count) : values.count
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: columns), spacing: 6) {
                ForEach(values, id: \.self) { n in
                    let chosen = selected.wrappedValue == n
                    Button { selected.wrappedValue = n } label: {
                        Text(label(n)).font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(chosen ? Color.prayerBlue : .prayerIvory)
                            .background(chosen ? Color.prayerGold : Color.white.opacity(0.09), in: .rect(cornerRadius: 14))
                    }
                    .accessibilityLabel(title + " " + (field == "count" && n == 0 ? "Forever" : label(n)))
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                    .accessibilityIdentifier("chapter.loop.\(field).\(n)")
                }
            }
        }
    }
}
