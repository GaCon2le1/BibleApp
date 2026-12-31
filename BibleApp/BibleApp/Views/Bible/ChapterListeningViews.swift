import SwiftUI
import BibleFeedKit

struct ListeningVerse: View {
    let verse: ScriptureVerse
    let active: Bool
    let accent: Color
    let night: Bool
    let size: CGFloat
    let saved: Bool
    let marked: Bool
    let annotated: Bool
    let play: () -> Void
    let repeatVerse: () -> Void
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(verse.number.formatted()).font(.footnote.weight(.semibold))
                .foregroundStyle(accent).frame(minWidth: 18)
            Text(verse.listeningText).font(.ribbonSerif(size))
                .lineSpacing(4).tracking(-0.3)
                .fixedSize(horizontal: false, vertical: true)
                .opacity(active || contrast == .increased ? 1 : 0.72)
                .frame(maxWidth: .infinity, alignment: .leading)
            if saved || annotated {
                Image(systemName: saved ? "bookmark.fill" : "square.and.pencil").foregroundStyle(accent).font(.caption)
            }
        }
        .padding(.vertical, 10).padding(.leading, 9).padding(.trailing, 12)
        .background {
            if active || marked {
                RoundedRectangle(cornerRadius: 14)
                    .fill(marked ? Color.ribbonGold.opacity(0.24) : accent.opacity(night ? 0.17 : 0.10))
            }
        }
        .overlay(alignment: .leading) {
            if active { Capsule().fill(accent).frame(width: 3).padding(.vertical, 7) }
        }
        .animation(motion.gentle, value: active)
        .contentShape(.rect)
        .verseActions(play: play, repeatVerse: repeatVerse)
        .accessibilityLabel("\(verse.reference). \(verse.text)")
        .accessibilityValue(active ? "Current verse" : "")
        .accessibilityAddTraits(active ? .isSelected : [])
        .accessibilityIdentifier("chapter.verse.\(verse.number)")
    }
}

private extension View {
    func verseActions(play: @escaping () -> Void, repeatVerse: @escaping () -> Void) -> some View {
        self.gesture(LongPressGesture(minimumDuration: 0.52)
            .exclusively(before: TapGesture())
            .onEnded { result in
                switch result {
                case .first: repeatVerse()
                case .second: play()
                }
            })
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Play from this verse. Hold for verse loop.")
        .accessibilityAction { play() }
        .accessibilityAction(named: "Loop verse", repeatVerse)
    }
}

struct ImmersiveChapter: View {
    let verses: [ScriptureVerse]
    let focused: Bool
    let play: (ScriptureVerse) -> Void
    let repeatVerse: (ScriptureVerse) -> Void
    private let audio = AudioPlayer.shared
    @Environment(\.ribbonMotion) private var motion

    private var current: Int? {
        guard audio.chapterTimingsReady(verses.count), let n = audio.spokenVerseNumber,
              verses.indices.contains(n - 1) else { return nil }
        return n - 1
    }

    var body: some View {
        GeometryReader { proxy in
            let minimum = proxy.size.height
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 12)
                    if let current {
                        lyrics(current)
                            .id(current)
                            .transition(motion.isFull ? .opacity.combined(with: .offset(y: 7)) : .opacity)
                    } else {
                        introduction
                    }
                    if focused { Spacer().frame(height: minimum * 0.28) }
                }
                .frame(maxWidth: 560, minHeight: minimum)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 22)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .animation(motion.animation(.easeOut(duration: 0.34)), value: current)
        }
        .multilineTextAlignment(.center)
        .shadow(color: .black.opacity(0.6), radius: 4, y: 1)
    }

    @ViewBuilder private var introduction: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkle").foregroundStyle(Color.prayerGold)
            if audio.isBuffering {
                Text("Loading chapter…")
            } else if audio.chapterCompleted {
                Text("Chapter complete")
                Button("Listen again", systemImage: "arrow.counterclockwise") { audio.resume() }
                    .font(.headline).foregroundStyle(Color.prayerGold)
            } else if audio.timingFailed || (audio.duration > 0 && audio.chapterTimeline != nil && !audio.chapterTimingsReady(verses.count)) {
                Text("Verse timing is unavailable.")
                Text("You can still listen or switch to Read Along.").font(.subheadline)
            } else {
                Text(verses.first?.psalmHeading ?? verses.first?.chapterTitle ?? "")
            }
        }
        .font(.ribbonSerif(24, weight: .medium))
        .padding(.bottom, 75)
    }

    private func lyrics(_ index: Int) -> some View {
        let verse = verses[index]
        let text = verse.listeningText
        let size: CGFloat = text.count > 190 ? 17 : text.count > 120 ? 19 : text.count > 88 ? 21 : 24
        return VStack(spacing: 7) {
            neighbor(index - 1)
            HStack(spacing: 10) {
                Rectangle().fill(.linearGradient(colors: [.clear, .prayerGold.opacity(0.7)],
                                                startPoint: .leading, endPoint: .trailing)).frame(width: 46, height: 1)
                Text("VERSE \(verse.number)")
                    .font(.caption.weight(.bold)).tracking(1.4)
                Rectangle().fill(.linearGradient(colors: [.prayerGold.opacity(0.7), .clear],
                                                startPoint: .leading, endPoint: .trailing)).frame(width: 46, height: 1)
            }
            .foregroundStyle(Color.prayerGold)
            Text(text)
                .font(.ribbonSerif(size, weight: .medium)).tracking(-0.45)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .contentShape(.rect)
                .verseActions(play: { play(verse) }, repeatVerse: { repeatVerse(verse) })
                .accessibilityLabel("\(verse.reference). \(text)")
                .accessibilityIdentifier("chapter.current")
            neighbor(index + 1)
        }
        .padding(.bottom, 7)
    }

    @ViewBuilder private func neighbor(_ index: Int) -> some View {
        if verses.indices.contains(index) {
            let verse = verses[index]
            Text(verse.listeningText)
                .font(.ribbonSerif(15)).foregroundStyle(Color.prayerIvory.opacity(focused ? 0.55 : 0.74))
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 44).contentShape(.rect)
                .verseActions(play: { play(verse) }, repeatVerse: { repeatVerse(verse) })
                .accessibilityLabel("\(verse.reference). \(verse.listeningText)")
        } else {
            Color.clear.frame(height: 44).accessibilityHidden(true)
        }
    }
}
