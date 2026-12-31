import SwiftUI
import BibleFeedKit

struct ListeningTimerButton: View {
    var mini = false
    @State private var presented = false
    private let audio = AudioPlayer.shared
    var body: some View {
        let status = audio.timerText
        Button { presented = true } label: {
            VStack(spacing: 1) {
                Image(systemName: status == nil ? "timer" : "moon.zzz.fill")
                if let status {
                    Text(status.hasPrefix("End") ? "End" : status)
                        .font(.caption2.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.75)
                }
            }
            .frame(width: 44, height: 44).contentShape(.rect)
        }
        .accessibilityLabel("Sleep timer")
        .accessibilityValue(status ?? "Off")
        .accessibilityIdentifier(mini ? "mini.timer" : "listening.timer")
        .sheet(isPresented: $presented) { ListeningTimer() }
    }
}

struct ListeningTimer: View {
    private enum Selection: Equatable { case minutes(Int), custom, track, playlist }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @State private var selection: Selection = .minutes(20)
    @State private var custom = 12
    @State private var fade = SmartListening.shared.fade
    private let audio = AudioPlayer.shared
    private let presets = [5, 10, 15, 20, 30, 45, 60]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let status = audio.timerText {
                        HStack {
                            Text(audio.isPlaying ? "Active timer" : "Timer paused")
                            Spacer()
                            Text(status).monospacedDigit().foregroundStyle(Color.prayerGold)
                        }
                    } else { Text("Stop playback after").foregroundStyle(Color.prayerIvory.opacity(0.8)) }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: size.isAccessibilitySize ? 2 : 4)) {
                        ForEach(presets, id: \.self) { n in choice("\(n) min", .minutes(n), "\(n)") }
                        choice("Custom", .custom, "custom")
                    }
                    if selection == .custom {
                        Stepper("\(custom) minutes", value: $custom, in: 1...180)
                        Slider(value: Binding(get: { Double(custom) }, set: { custom = Int($0) }), in: 1...180, step: 1)
                            .accessibilityLabel("Minutes")
                    }
                    if !audio.resting && !audio.smartRest {
                        option("End of current track", "forward.end.fill", .track, "track")
                        if audio.playlist != nil { option("End of playlist", "list.bullet", .playlist, "playlist") }
                    }
                    Toggle("Fade out", isOn: $fade).font(.headline)
                    Text("Fade over the final 30 seconds. Pausing playback also pauses the countdown.")
                        .font(.subheadline).foregroundStyle(Color.prayerIvory.opacity(0.8))
                    Button { apply() } label: {
                        Label(audio.isPlaying ? "Set timer" : "Set timer & play", systemImage: "timer")
                            .font(.headline).foregroundStyle(Color.prayerBlue)
                            .frame(maxWidth: .infinity, minHeight: 52).background(Color.prayerGold, in: Capsule())
                    }
                    .accessibilityIdentifier("timer.set")
                    if audio.timerText != nil {
                        Button(audio.smartRest || audio.resting ? "End sounds" : "Cancel timer") {
                            audio.configureSleep(fade: fade)
                            dismiss()
                        }.frame(maxWidth: .infinity, minHeight: 44).accessibilityIdentifier("timer.cancel")
                    }
                }
                .padding(22)
            }
            .background(Color.prayerBlue)
            .navigationTitle("Sleep Timer").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done", systemImage: "xmark") { dismiss() } }
        }
        .onAppear {
            if audio.chapterSleep == .endOfChapter || audio.sleepBoundary == .track { selection = .track }
            else if audio.sleepBoundary == .playlist { selection = .playlist }
            else if audio.activeMix.timerLength > 0 {
                custom = max(1, audio.activeMix.timerLength / 60)
                selection = presets.contains(custom) ? .minutes(custom) : .custom
            }
        }
        .foregroundStyle(Color.prayerIvory).environment(\.colorScheme, .dark)
        .tint(Color.prayerGold).preferredColorScheme(.dark)
        .presentationDetents(size.isAccessibilitySize ? [.large] : [.height(selection == .custom ? 675 : 594), .large])
        .presentationCornerRadius(32).presentationDragIndicator(.visible)
    }

    private func choice(_ text: String, _ value: Selection, _ key: String) -> some View {
        let selected = selection == value
        return Button { selection = value } label: {
            Text(text).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                .foregroundStyle(selected ? Color.prayerGold : .prayerIvory)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background((selected ? Color.prayerGold : .white).opacity(0.09), in: .rect(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(selected ? Color.prayerGold : .white.opacity(0.15)))
        }
        .accessibilityAddTraits(selected ? .isSelected : []).accessibilityIdentifier("timer." + key)
    }

    private func option(_ name: String, _ icon: String, _ value: Selection, _ key: String) -> some View {
        Button { selection = value } label: {
            HStack {
                Label(name, systemImage: icon)
                Spacer()
                if selection == value { Image(systemName: "checkmark").foregroundStyle(Color.prayerGold) }
            }
            .frame(minHeight: 44).contentShape(.rect)
        }
        .foregroundStyle(Color.prayerIvory)
        .accessibilityAddTraits(selection == value ? .isSelected : []).accessibilityIdentifier("timer." + key)
    }

    private func apply() {
        switch selection {
        case .minutes(let n): audio.configureSleep(minutes: n, fade: fade)
        case .custom: audio.configureSleep(minutes: custom, fade: fade)
        case .track: audio.configureSleep(boundary: .track, fade: fade)
        case .playlist: audio.configureSleep(boundary: .playlist, fade: fade)
        }
        if !audio.isPlaying { audio.resume() }
        dismiss()
    }
}
