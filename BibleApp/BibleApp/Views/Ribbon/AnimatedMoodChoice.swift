import SwiftUI
import BibleFeedKit

extension RibbonMood {
    var skyTint: Color {
        switch topic {
        case .anxiety: Color(hex: 0x9C94C3)
        case .strength: Color(hex: 0xDE9C78)
        case .peace: Color(hex: 0x78B6AD)
        case .gratitude: Color(hex: 0xF6C26B)
        case .grief: Color(hex: 0x8EA5BD)
        case .doubt: Color(hex: 0xAF9ECA)
        case .guidance: Color(hex: 0x88B7D1)
        case .hope: Color(hex: 0xFFB18A)
        case .love: Color(hex: 0xDA91A3)
        case .forgiveness: Color(hex: 0xA2C4A7)
        case .purpose: Color(hex: 0xEDBE7D)
        case .worth: Color(hex: 0xDFA0C0)
        }
    }
}

struct AnimatedMoodChoice: View {
    let mood: RibbonMood
    let order: Int
    let selected: Bool
    let choose: () -> Void
    @Environment(\.ribbonMotion) private var motion
    @State private var shown = false
    @State private var pulse = 0

    var body: some View {
        let hidden = !shown && motion.isFull
        RibbonMoodButton(mood: mood, selected: selected) {
            if motion.isFull && !selected { pulse += 1 }
            choose()
        }
        .overlay {
            if motion.isFull {
                Circle().stroke(Color.ribbonGold, lineWidth: 1.4)
                    .frame(width: 50, height: 50)
                    .keyframeAnimator(initialValue: CGFloat(1), trigger: pulse) { ring, t in
                        ring.scaleEffect(0.78 + 0.95 * t).opacity(0.8 * (1 - t))
                    } keyframes: { _ in
                        MoveKeyframe(0)
                        CubicKeyframe(1, duration: 0.55)
                    }
                    .offset(y: -10)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .offset(y: hidden ? 18 : 0)
        .opacity(hidden ? 0 : 1)
        .onAppear {
            withAnimation(motion.isFull ? .spring(duration: 0.5, bounce: 0.27)
                .delay(0.18 + Double(order) * 0.075) : nil) { shown = true }
        }
    }
}
