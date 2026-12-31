import SwiftUI

struct RibbonDrawnCheck: View {
    let size: CGFloat
    @Environment(\.ribbonMotion) private var motion
    @State private var drawn = false

    var body: some View {
        Path { path in
            path.move(to: CGPoint(x: size * 0.14, y: size * 0.53))
            path.addLine(to: CGPoint(x: size * 0.39, y: size * 0.77))
            path.addLine(to: CGPoint(x: size * 0.87, y: size * 0.24))
        }
        .trim(from: 0, to: drawn || !motion.isFull ? 1 : 0)
        .stroke(style: StrokeStyle(lineWidth: size * 0.103, lineCap: .round, lineJoin: .round))
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .onAppear {
            guard !drawn else { return }
            withAnimation(motion.isFull ? .easeOut(duration: 0.34) : nil) { drawn = true }
        }
    }
}
