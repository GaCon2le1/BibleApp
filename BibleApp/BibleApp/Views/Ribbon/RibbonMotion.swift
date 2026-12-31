import SwiftUI

/// Full motion is reserved for the foreground. In reduced mode a state
/// change can still be acknowledged by color or opacity.
enum RibbonMotion: Equatable {
    case full, reduced, off

    var isFull: Bool { self == .full }
    var fade: Animation? {
        switch self {
        case .full: .easeOut(duration: 0.20)
        case .reduced: .easeOut(duration: 0.14)
        case .off: nil
        }
    }

    func animation(_ animation: Animation) -> Animation? { isFull ? animation : fade }
    var gentle: Animation? { animation(.easeOut(duration: 0.22)) }
    var spring: Animation? { animation(.spring(response: 0.34, dampingFraction: 0.82)) }
}

extension EnvironmentValues {
    @Entry var ribbonMotion: RibbonMotion = .full
}

struct RibbonMotionScope: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var motion: RibbonMotion {
        if phase == .background { return .off }
        #if DEBUG
        if BibleAppApp.isRunningUITests && ProcessInfo.processInfo.arguments.contains("-ribbonReduceMotion") {
            return .reduced
        }
        #endif
        return reduceMotion || lowPower || phase != .active ? .reduced : .full
    }

    func body(content: Content) -> some View {
        content
            .environment(\.ribbonMotion, motion)
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }
}

private struct RibbonEntrance: ViewModifier {
    @Environment(\.ribbonMotion) private var motion
    @State private var shown = false
    let order: Int

    func body(content: Content) -> some View {
        let hidden = !shown && motion.isFull
        content
            .opacity(hidden ? 0 : 1)
            .offset(y: hidden ? 8 : 0)
            .onAppear {
                guard !shown else { return }
                let timing = Animation.timingCurve(0.16, 1, 0.3, 1, duration: 0.32)
                    .delay(0.045 * Double(order))
                withAnimation(motion.isFull ? timing : nil) { shown = true }
            }
    }
}

extension View {
    func ribbonEntrance(_ order: Int = 0) -> some View {
        modifier(RibbonEntrance(order: order))
    }
}
