import SwiftUI

/// Keep each device attached to its theme as it moves between the side
/// positions and the foreground. Only the preview moves, never the export.
struct WallpaperCarousel: View {
    let width: CGFloat
    let current: VerseTheme
    let themes: [VerseTheme]
    let wallpaper: (VerseTheme) -> VerseWallpaper
    let choose: (VerseTheme) -> Void
    let openPreview: () -> Void

    @Environment(\.ribbonMotion) private var motion
    @GestureState private var dragging = false
    @State private var displacement: CGFloat = 0

    private struct Slot: Identifiable {
        let id: VerseTheme
        let index: Int
    }

    private var spacing: CGFloat { width * 0.278 }

    // Use one immutable selection for the entire drag, including the frame
    // where AppStorage changes and the drag displacement returns to zero.
    private func neighbor(_ offset: Int) -> VerseTheme {
        guard let index = themes.firstIndex(of: current) else { return current }
        return themes[(index + offset + themes.count) % themes.count]
    }

    private var slots: [Slot] {
        let first = displacement > 0 ? -2 : -1
        let last = displacement < 0 ? 2 : 1
        return (first...last).map { Slot(id: neighbor($0), index: $0) }
    }

    var body: some View {
        ZStack {
            ForEach(slots) { slot in
                device(slot)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
        .simultaneousGesture(pan)
        .onChange(of: dragging) { _, active in
            // A system interruption can end the gesture without onEnded.
            if !active && displacement != 0 {
                withAnimation(motion.spring) { displacement = 0 }
            }
        }
    }

    private func device(_ slot: Slot) -> some View {
        let position = CGFloat(slot.index) + displacement
        let depth = min(1, abs(position))
        let center = slot.index == 0
        let side = min(1, max(-1, position))
        let direction: CGFloat = slot.index < 0 ? -1 : 1
        return Button {
            if center { openPreview() } else { choose(slot.id) }
        } label: {
            WallpaperDevice(wallpaper: wallpaper(slot.id), width: width * 0.42, emphasis: 1 - depth)
        }
        .scaleEffect(1 - depth * 0.21)
        .rotation3DEffect(.degrees(motion.isFull ? Double(-side * 11) : 0),
                          axis: (x: 0, y: 1, z: 0), perspective: 0.42)
        .rotationEffect(.degrees(Double(side * 7)))
        .offset(x: position * spacing, y: depth * 3)
        .opacity(Double(min(1, max(0, 2 - abs(position)))))
        .zIndex(2 - Double(abs(position)))
        .transition(motion.isFull ? AnyTransition.offset(x: direction * spacing * 0.7).combined(with: .opacity) : .opacity)
        .accessibilityLabel(slot.id.title)
        .accessibilityHidden(abs(slot.index) > 1)
        .accessibilitySortPriority(center ? 1 : 0)
        .accessibilityAddTraits(center ? .isSelected : [])
        .accessibilityHint(center ? "Open full wallpaper preview" : "Select wallpaper")
    }

    private var pan: some Gesture {
        DragGesture(minimumDistance: 24)
            .updating($dragging) { _, active, _ in active = true }
            .onChanged { gesture in
                guard motion.isFull else { return }
                let delta = gesture.translation
                guard abs(delta.width) > abs(delta.height) * 1.25 else { return }
                displacement = min(1, max(-1, delta.width / max(spacing, 1)))
            }
            .onEnded { gesture in
                let delta = gesture.translation
                let horizontal = abs(delta.width) > abs(delta.height) * 1.25
                let flick = abs(gesture.predictedEndTranslation.width) > spacing * 0.65
                let commit = horizontal && (abs(delta.width) > spacing * 0.36 || flick)
                withAnimation(motion.spring) {
                    displacement = 0
                    if commit { choose(neighbor(delta.width < 0 ? 1 : -1)) }
                }
            }
    }
}
