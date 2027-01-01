import SwiftUI
import BibleFeedKit

/// Only the timer label observes the countdown. The same control is
/// available in the compact and full-screen players.
struct ChapterSleepButton: View {
    @Environment(\.dynamicTypeSize) private var type
    let compact: Bool
    let tint: Color
    let open: () -> Void
    private let audio = AudioPlayer.shared

    private var status: String {
        switch audio.chapterSleep {
        case .off: "Sleep"
        case .endOfChapter: "End"
        case .minutes: PlaybackTime.format(Double(audio.chapterMixer.secondsLeft))
        }
    }

    var body: some View {
        Button(action: open) {
            VStack(spacing: compact ? 2 : 5) {
                Image(systemName: audio.chapterSleep == .off ? "moon.zzz" : "moon.zzz.fill")
                    .font(compact ? .body : .title3).dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(height: 23)
                if compact ? audio.chapterSleep != .off : !type.isAccessibilitySize {
                    Text(status).monospacedDigit().font(compact ? .caption2 : .caption.weight(.medium))
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .frame(minWidth: 44, minHeight: compact ? 44 : 50)
            .contentShape(.rect)
            .foregroundStyle(audio.chapterSleep == .off ? (compact ? Color.prayerIvory : Color.primary.opacity(0.86)) : tint)
        }
        .accessibilityLabel("Sleep timer")
        .accessibilityValue(audio.chapterSleep == .off ? "Off" : audio.chapterSleep == .endOfChapter ? "End of chapter" : status)
        .accessibilityIdentifier(compact ? "mini.timer" : "chapter.timer")
    }
}

struct ChapterSleepView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    private let audio = AudioPlayer.shared

    @State private var more = false
    private var height: CGFloat {
        switch audio.chapterSleep {
        case .off: 438
        case .endOfChapter: 510
        case .minutes: 550
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Label("Sleep timer", systemImage: "moon.stars.fill")
                        .font(.ribbonSerif(24, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Done", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly).frame(width: 44, height: 44)
                        .background(.white.opacity(0.09), in: Circle())
                }
                if case .minutes = audio.chapterSleep {
                    HStack {
                        Text(audio.isPlaying ? "Time left" : "Timer paused")
                        Spacer()
                        Text(PlaybackTime.format(Double(audio.chapterMixer.secondsLeft)))
                            .monospacedDigit().bold()
                    }
                    .foregroundStyle(Color.prayerGold)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: type.isAccessibilitySize ? 1 : 2), spacing: 10) {
                    ForEach(ChapterSleep.presets, id: \.self) { minutes in
                        choice("\(minutes) min", .minutes(minutes), id: String(minutes))
                    }
                }
                Text("Keep playing across chapters, then fade out. Pausing the audio also pauses the countdown.")
                    .font(.subheadline).foregroundStyle(Color.prayerIvory.opacity(0.8))
                choice("End of chapter", .endOfChapter, id: "end")
                Text(audio.verseLoop != nil
                     ? "This stops verse repeat and turns off autoplay for this chapter."
                     : "Stop after this chapter, even when autoplay is on.")
                    .font(.subheadline).foregroundStyle(Color.prayerIvory.opacity(0.8))
                Button("More times & fade options") { more = true }.frame(minHeight: 44)
                if audio.chapterSleep != .off {
                    Button("Turn off timer") { select(.off) }
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(Color.prayerGold).accessibilityIdentifier("chapter.sleep.cancel")
                }
            }
            .frame(maxWidth: 520).padding(22).frame(maxWidth: .infinity)
        }
        .buttonStyle(RibbonPressStyle())
        .foregroundStyle(Color.prayerIvory)
        .presentationDetents(type.isAccessibilitySize ? [.large] : [.height(height), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(LinearGradient(colors: [Color(hex: 0x24364A), .prayerBlue],
                                               startPoint: .topLeading, endPoint: .bottomTrailing))
        .preferredColorScheme(.dark)
        .sheet(isPresented: $more, onDismiss: { dismiss() }) { ListeningTimer() }
        .onChange(of: audio.isFullChapter && !audio.chapterFailed) { _, available in
            if !available { dismiss() }
        }
    }

    private func choice(_ title: String, _ mode: ChapterSleep, id: String) -> some View {
        let selected = audio.chapterSleep == mode
        return Button { select(mode) } label: {
            HStack(spacing: 7) {
                if selected { Image(systemName: "checkmark") }
                Text(title).font(.headline)
            }
            .foregroundStyle(selected ? Color.prayerBlue : .prayerIvory)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(selected ? Color.prayerGold : .white.opacity(0.09), in: .rect(cornerRadius: 16))
            .contentShape(.rect)
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("chapter.sleep." + id)
    }

    private func select(_ mode: ChapterSleep) {
        audio.setChapterSleep(mode)
        dismiss()
    }
}
