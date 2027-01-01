import SwiftUI

/// One cold launch, concurrent with the local library load. The system launch
/// screen and the first frame share the same solid cream background.
struct RibbonLaunchView: View {
    @Binding var finished: Bool
    let returning: Bool
    private var duration: Double { voiceOver ? 0.5 : (returning ? 0.7 : 1.5) }
    @Environment(\.scenePhase) private var phase
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var start: Date?
    private var animate: Bool { motion.isFull && !voiceOver }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let unit = min(1.3, min(size.width / 390, size.height / 820))
            ZStack {
                Color.ribbonCream
                DawnArtwork()
                    .mask(LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.48)
                    ], startPoint: .top, endPoint: .bottom))
                    .frame(height: size.height * 0.62)
                    .frame(height: size.height, alignment: .bottom)
                    .opacity(start == nil ? 0 : 1)
                    .animation(animate ? .easeOut(duration: 0.58) : motion.fade, value: start)
                TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !animate || finished)) { tick in
                    let elapsed = start.map { tick.date.timeIntervalSince($0) } ?? 0
                    let time = animate ? max(0, min(1.5, elapsed * 1.5 / duration)) : 1.5
                    ZStack {
                        if animate {
                            DawnLight(time: time)
                                .frame(height: size.height * 0.62)
                                .frame(height: size.height, alignment: .bottom)
                        }
                        VStack(spacing: 12 * unit) {
                            Color.clear.frame(width: unit * 70, height: unit * 118)
                                .overlay {
                                    LaunchBookmark(time: time)
                                        .frame(width: 266 * unit, height: 210 * unit)
                                }
                            Text("Ribbon")
                                .font(.ribbonSerif(51 * unit, weight: .semibold))
                                .tracking(-2 * unit)
                                .foregroundStyle(Color.ribbonInk)
                                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                                .offset(y: 12 * unit * (1 - dawnRamp(time, 0.22, 0.66)))
                                .opacity(dawnRamp(time, 0.22, 0.60))
                        }
                        .position(x: size.width / 2, y: size.height * 0.32)
                    }
                    .onChange(of: tick.date) { _, frame in
                        // Don't spend the unfurl animation on first-frame setup.
                        if phase == .active, start == nil { start = frame }
                    }
                }
                .opacity(start == nil ? 0 : 1)
                if finished {
                    ProgressView().tint(Color.ribbonRed)
                        .position(x: size.width / 2, y: size.height * 0.52)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Opening Ribbon")
        .accessibilityIdentifier("launch.splash")
        .task(id: phase) {
            guard phase == .active, start == nil, !finished else { return }
            // Reduced motion uses a static composition. The timeout is a fallback
            // for a throttled display that doesn't issue a timeline tick.
            if animate {
                do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            }
            if start == nil { start = .now }
        }
        .task(id: start) {
            guard let start, !finished else { return }
            let remaining = max(0, duration + start.timeIntervalSinceNow)
            do { try await Task.sleep(for: .seconds(remaining)) } catch { return }
            withAnimation(motion.animation(.easeInOut(duration: 0.26))) { finished = true }
        }
        .onChange(of: phase) { _, next in
            if next == .background { finished = true }
        }
    }
}

/// A satin bookmark unfurls from its fixed top edge. The bottom point
/// settles with a slight sideways sway as light crosses the fabric.
struct LaunchBookmark: View {
    let time: Double

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 266
            context.translateBy(x: size.width / 2, y: size.height / 2 - scale * 59)
            context.scaleBy(x: scale, y: scale)
            let reveal = dawnRamp(time, 0, 0.43)
            let height = 118 * reveal + 6 * sin(.pi * dawnRamp(time, 0.25, 0.66))
            let sway = sin(time * 9 - 1) * 15 * exp(-time * 2.9) * reveal * (1 - dawnRamp(time, 0.9, 1.5))
            let light = sin(.pi * dawnRamp(time, 0.25, 1.35))
            let amber = Color(hex: 0xD5A045)
            context.opacity = dawnRamp(time, 0, 0.12)

            let rayColors = Gradient(colors: [.clear, amber, .clear])
            for i in 0..<32 {
                let angle = Double(i) * .pi / 16
                let r = (i.isMultiple(of: 2) ? 106.0 : 88.0) * (0.72 + 0.28 * dawnRamp(time, 0.14, 0.86))
                var ray = context
                ray.translateBy(x: 0, y: 44)
                ray.rotate(by: .radians(angle))
                ray.opacity = light * 0.55
                let line = CGRect(x: 39, y: -0.68, width: r - 39, height: 1.36)
                ray.fill(Path(ellipseIn: line), with: .linearGradient(rayColors, startPoint: CGPoint(x: 39, y: 0),
                                                                       endPoint: CGPoint(x: r, y: 0)))
            }

            var ribbon = Path()
            ribbon.move(to: CGPoint(x: -35, y: 0))
            ribbon.addLine(to: CGPoint(x: 35, y: 0))
            ribbon.addQuadCurve(to: CGPoint(x: 35 + sway, y: height), control: CGPoint(x: 35 - sway, y: height * 0.48))
            ribbon.addLine(to: CGPoint(x: sway, y: height * 0.81))
            ribbon.addLine(to: CGPoint(x: -35 + sway, y: height))
            ribbon.addQuadCurve(to: CGPoint(x: -35, y: 0), control: CGPoint(x: -35 - sway, y: height * 0.48))
            ribbon.closeSubpath()
            var fabric = context
            fabric.clip(to: ribbon)
            fabric.fill(ribbon, with: .linearGradient(RibbonBookmark.satin,
                                                      startPoint: CGPoint(x: -35, y: 0),
                                                      endPoint: CGPoint(x: 35, y: 0)))
            fabric.opacity *= dawnRamp(time, 0.12, 0.42)
            let cream = GraphicsContext.Shading.color(Color(hex: 0xFFF2D5))
            fabric.fill(Path(CGRect(x: -5.5, y: 24.5, width: 11, height: 55)), with: cream)
            fabric.fill(Path(CGRect(x: -20, y: 36.5, width: 40, height: 11)), with: cream)
            let sweep = 220 * dawnRamp(time, 0.32, 1.12) - 52
            let sheen = Gradient(colors: [.clear, .white.opacity(0.32), .clear])
            fabric.fill(ribbon, with: .linearGradient(sheen, startPoint: CGPoint(x: -10, y: sweep - 29),
                                                     endPoint: CGPoint(x: 10, y: sweep + 29)))
        }
        .shadow(color: Color.ribbonRed.opacity(0.12), radius: 8, y: 6)
    }
}

/// A small version of the launch mark for the wordmark and daily verse.
struct AnimatedBookmark: View {
    @Environment(\.ribbonMotion) private var motion
    @State private var appeared = false

    var body: some View {
        Group {
            if motion.isFull {
                KeyframeAnimator(initialValue: 1.5, trigger: appeared) { time in
                    LaunchBookmark(time: time)
                } keyframes: { _ in
                    MoveKeyframe(0.0)
                    LinearKeyframe(1.5, duration: 1.05)
                }
            } else {
                LaunchBookmark(time: 1.5)
            }
        }
        .frame(width: 91, height: 72)
        .onAppear { appeared = true }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
