import SwiftUI

struct RibbonPressStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(RibbonPressFeedback(pressed: configuration.isPressed, scale: scale))
    }
}

struct RibbonPressFeedback: ViewModifier {
    @Environment(\.ribbonMotion) private var motion
    let pressed: Bool
    let scale: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed && motion.isFull ? scale : 1)
            .opacity(pressed ? 0.82 : 1)
            .animation(motion.animation(.easeOut(duration: 0.10)), value: pressed)
    }
}
