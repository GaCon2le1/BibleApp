import SwiftUI

struct PrayerEyesClosed: View {
    let exit: () -> Void
    private let audio = AudioPlayer.shared
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.ribbonMotion) private var motion
    @State private var feedback = "Eyes closed"
    @State private var gestureCount = 0
    @State private var visible = true

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.ignoresSafeArea()
                    .contentShape(.rect)
                    .gesture(controls(width: proxy.size.width))
                    .accessibilityElement()
                    .accessibilityLabel("Eyes closed")
                    .accessibilityValue(audio.isPlaying ? "Playing" : "Paused")
                    .accessibilityIdentifier("eyes.screen")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { toggle() }
                    .accessibilityAction(named: "Back 5 seconds") { skip(-5) }
                    .accessibilityAction(named: "Forward 5 seconds") { skip(5) }
                    .accessibilityAction(.escape, exit)
                if visible || voiceOver {
                    VStack(spacing: 14) {
                        Image(systemName: "eye.closed").font(.largeTitle)
                        Text(feedback).font(.ribbonSerif(22, weight: .medium))
                        Text("Press and hold to return").font(.subheadline)
                    }
                    .foregroundStyle(Color.prayerIvory.opacity(0.75))
                    .allowsHitTesting(false).accessibilityHidden(true)
                    Button("Return to player", systemImage: "xmark", action: exit)
                        .labelStyle(.iconOnly).frame(width: 48, height: 48)
                        .background(.white.opacity(0.12), in: Circle())
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: gestureCount)
        .task(id: gestureCount) {
            visible = true
            do { try await Task.sleep(for: .seconds(gestureCount == 0 ? 3.6 : 1.25)) }
            catch { return }
            withAnimation(motion.fade) { visible = false }
        }
    }

    private func controls(width: CGFloat) -> some Gesture {
        LongPressGesture(minimumDuration: 0.7, maximumDistance: 50)
            .exclusively(before: SpatialTapGesture(count: 2).exclusively(before: SpatialTapGesture()))
            .onEnded { result in
                switch result {
                case .first: exit()
                case .second(.first(let tap)): skip(tap.location.x < width / 2 ? -5 : 5)
                case .second(.second): toggle()
                }
            }
    }

    private func toggle() {
        audio.togglePlayPause()
        feedback = audio.isPlaying ? "Playing" : "Paused"
        gestureCount += 1
    }

    private func skip(_ seconds: Double) {
        guard !audio.resting else { return }
        audio.skip(by: seconds)
        feedback = seconds < 0 ? "Back 5 seconds" : "Forward 5 seconds"
        gestureCount += 1
    }
}
