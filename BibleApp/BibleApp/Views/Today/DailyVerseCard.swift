import SwiftUI
import BibleFeedKit

struct DailyVerseCard: View {
    let verse: ScriptureVerse
    let headline: String
    let saved: Bool
    let toggleSave: () -> Void
    let another: () -> Void
    let read: () -> Void
    let continueChapter: (ScriptureVerse) -> Void
    @Environment(ScriptureStore.self) private var library
    private let audio = AudioPlayer.shared
    private var clip: AudioPlayer.VerseClip? {
        audio.playlist == nil && audio.clip?.verse.id == verse.id ? audio.clip : nil
    }
    private var speaking: Bool {
        clip?.ready == true && audio.isPlaying && !audio.isBuffering && audio.spokenVerseNumber == verse.number
    }
    let about: () -> Void
    let reflect: (() -> Void)?
    let hasReflection: Bool
    @Environment(\.ribbonMotion) private var motion
    @State private var saveCount = 0
    @State private var rotations = 0

    // Keep two different passages from being legible in the same place.
    private var passageTransition: AnyTransition {
        guard motion.isFull else { return .opacity }
        return .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: 0.14).delay(0.08)),
            removal: .opacity.animation(.easeIn(duration: 0.08))
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                passage
                    .id(verse)
                    .transition(passageTransition)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(motion.fade, value: verse)
            actions
            if let reflect {
                Button(hasReflection ? "View reflection" : "Write a reflection",
                       systemImage: "square.and.pencil", action: reflect)
                    .font(.subheadline.weight(.medium)).foregroundStyle(Color.ribbonSage)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("reflection.write")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 18)
        .background {
            RoundedRectangle(cornerRadius: 21)
                .fill(Color.ribbonPaper)
                .shadow(color: .black.opacity(0.12), radius: 10, y: 6)
        }
        .overlay(alignment: .topTrailing) {
            let animatePull = motion.isFull
            AnimatedBookmark()
                .scaleEffect(x: 1, y: 1.35)
                .frame(width: 24, height: 55)
                .id(verse.id)
                .keyframeAnimator(initialValue: CGFloat(1), trigger: saveCount) { content, length in
                    content.scaleEffect(x: 1, y: animatePull ? length : 1, anchor: .top)
                } keyframes: { _ in
                    CubicKeyframe(1.14, duration: 0.12)
                    SpringKeyframe(1, duration: 0.28, spring: .bouncy)
                }
                .offset(x: -25, y: -3)
                .allowsHitTesting(false)
        }
    }

    private var passage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(headline.uppercased())
                .font(.caption.bold()).tracking(1.45)
                .foregroundStyle(Color.ribbonRed)
                .padding(.trailing, 38)
                .padding(.bottom, 14)
            Text(verse.text)
                .font(.ribbonSerif(verse.text.count > 110 ? 21.5 : 25))
                .tracking(-0.6)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 104, alignment: .leading)
                .background {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.ribbonGold.opacity(speaking ? 0.24 : 0))
                        .padding(-6)
                }
                .animation(motion.fade, value: speaking)
                .accessibilityIdentifier("daily.text")
                .accessibilityValue(speaking ? "Current verse" : "")
            Button(action: about) {
                HStack(spacing: 7) {
                    Text("\(verse.reference) · \(verse.translation.rawValue)")
                        .font(.subheadline.weight(.medium))
                    RibbonIcon("circle", size: 17)
                }
                .foregroundStyle(Color.ribbonMuted)
                .frame(minWidth: 45, minHeight: 45)
                .contentShape(.rect)
            }
            .accessibilityIdentifier("daily.reference")
            .accessibilityHint("About this verse")
        }
    }

    private var actions: some View {
        VStack(spacing: 0) {
            if clip != nil, audio.chapterFailed {
                Text("Couldn’t load this KJV verse. Check your connection and try again.")
                    .font(.footnote).foregroundStyle(Color.ribbonRed)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if clip != nil, audio.slowConnection || audio.reconnecting {
                Text(audio.reconnecting ? "Reconnecting to audio…" : "Slow connection. Still loading this verse…")
                    .font(.footnote).foregroundStyle(Color.ribbonMuted)
            } else if let range = clip?.range {
                HStack {
                    ClipProgress(range: range)
                    if clip?.ended == false { ListeningTimerButton() }
                }
            } else {
                Divider()
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    listenButton.fixedSize()
                    Spacer(minLength: 0)
                    controls
                }
                VStack(spacing: 8) {
                    listenButton
                    HStack(spacing: 12) { controls }
                }
            }
            .padding(.vertical, 12)
            HStack(spacing: 10) {
                if let clip, clip.ready, !audio.chapterFailed {
                    Button { continueChapter(clip.verse) } label: {
                        chapterLabel(clip.ended && clip.verse.number == clip.count ? "Play chapter" : "Continue chapter")
                    }
                    .accessibilityIdentifier("daily.continue")
                } else {
                    Button(action: read) { chapterLabel("Read chapter") }
                        .accessibilityIdentifier("daily.read")
                }
                if clip != nil {
                    Button { audio.stopClip() } label: {
                        RibbonIcon("close", size: 18)
                            .frame(width: 45, height: 45)
                            .background(Color.ribbonCream, in: Circle())
                    }
                    .accessibilityLabel("Close verse audio")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 5)
    }

    private var listenLabel: String {
        guard let clip else { return "Listen · KJV" }
        if audio.chapterFailed { return "Retry · KJV" }
        if clip.ended { return "Replay · KJV" }
        if audio.isBuffering { return "Cancel" }
        return audio.isPlaying ? "Pause" : "Resume"
    }

    private var listenButton: some View {
        Button {
            if clip != nil {
                if audio.isBuffering { audio.stopClip() } else { audio.togglePlayPause() }
            } else if let kjv = library.verse(verse.id, translation: .kjv), kjv.translation == .kjv {
                let count = library.chapter(book: kjv.book, number: kjv.chapter, translation: .kjv).count
                audio.playVerse(kjv, count: count)
            }
        } label: {
            HStack(spacing: 7) {
                if clip != nil && audio.isBuffering {
                    ProgressView().controlSize(.small).tint(.ribbonRed)
                } else {
                    Image(systemName: clip != nil && audio.isPlaying ? "pause.fill" : "play.fill")
                        .font(.caption.bold())
                }
                Text(listenLabel).font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(Color.ribbonRed)
            .padding(.horizontal, 13)
            .frame(minHeight: 45)
            .background(Color(hex: 0xF5E7DF), in: Capsule())
        }
        .accessibilityIdentifier("daily.listen")
    }

    @ViewBuilder private var controls: some View {
        let animateSave = motion.isFull
        Button {
            if motion.isFull && !saved { saveCount += 1 }
            toggleSave()
        } label: {
            Group {
                if saved {
                    Image(systemName: "bookmark.fill").foregroundStyle(Color.ribbonRed)
                } else {
                    RibbonIcon("save")
                }
            }
            .frame(width: 45, height: 45)
            .background(Color.ribbonCream, in: Circle())
            .animation(motion.fade, value: saved)
            .keyframeAnimator(initialValue: CGFloat(1), trigger: saveCount) { content, scale in
                content.scaleEffect(animateSave ? scale : 1)
            } keyframes: { _ in
                CubicKeyframe(1.10, duration: 0.11)
                SpringKeyframe(1, duration: 0.22, spring: .snappy)
            }
            .overlay {
                if animateSave {
                    Circle()
                        .strokeBorder(Color.ribbonRed, lineWidth: 1.6)
                        .keyframeAnimator(initialValue: CGFloat(1), trigger: saveCount) { ring, progress in
                            ring.scaleEffect(0.58 + 0.64 * progress)
                                .opacity(0.52 * (1 - progress))
                        } keyframes: { _ in
                            MoveKeyframe(0)
                            CubicKeyframe(1, duration: 0.44)
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityLabel(saved ? "Remove bookmark" : "Save verse")
        .accessibilityIdentifier("daily.save")
        ShareLink(item: verse.shareText) {
            RibbonIcon("share").frame(width: 45, height: 45)
                .background(Color.ribbonCream, in: Circle())
        }
        .accessibilityLabel("Share verse")
        Button {
            if motion.isFull { rotations += 1 }
            another()
        } label: {
            RibbonIcon("sync")
                .rotationEffect(.degrees(360 * Double(rotations)))
                .animation(motion.isFull ? .easeOut(duration: 0.38) : nil, value: rotations)
                .frame(width: 45, height: 45)
                .background(Color.ribbonCream, in: Circle())
        }
        .accessibilityLabel("Another verse")
    }

    private func chapterLabel(_ title: String) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold))
            RibbonIcon("next", size: 16)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .frame(minHeight: 47)
        .background(Color.ribbonRed, in: Capsule())
    }
}

private struct ClipProgress: View {
    let range: Range<Double>
    private let audio = AudioPlayer.shared

    var body: some View {
        let length = range.upperBound - range.lowerBound
        ProgressView(value: min(length, max(0, audio.elapsed - range.lowerBound)), total: length)
            .tint(.ribbonRed)
            .accessibilityLabel("Verse progress")
    }
}
