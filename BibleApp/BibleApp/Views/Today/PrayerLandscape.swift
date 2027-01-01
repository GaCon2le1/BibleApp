import SwiftUI

extension Color {
    static let prayerIvory = Color(hex: 0xFFF7E6)
    static let prayerGold = Color(hex: 0xFFDAA4)
    static let prayerBlue = Color(hex: 0x0A1828)
}

/// The illustration stays static. Only the transparent weather layer redraws.
struct PrayerLandscape: View {
    @Environment(\.scenePhase) private var phase
    let scene: PrayerScene
    let dimmed: Bool
    let active: Bool
    @Environment(\.ribbonMotion) private var motion

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Image(scene.artwork)
                    .resizable()
                    .frame(width: size.width, height: size.height)
                    .id(scene)
                    .transition(.opacity)
                if active && motion.isFull && phase == .active {
                    TimelineView(.animation(minimumInterval: scene == .rain ? 1.0 / 24 : 1.0 / 15)) { frame in
                        Canvas { canvas, bounds in
                            draw(&canvas, size: bounds, time: frame.date.timeIntervalSinceReferenceDate)
                        }
                    }
                }
                LinearGradient(stops: [
                    .init(color: .prayerBlue.opacity(0.58), location: 0),
                    .init(color: .prayerBlue.opacity(0.36), location: 0.15),
                    .init(color: .clear, location: 0.25),
                    .init(color: .clear, location: 0.36),
                    .init(color: .prayerBlue.opacity(0.68), location: 0.46),
                    .init(color: .prayerBlue.opacity(0.9), location: 0.61),
                    .init(color: .prayerBlue.opacity(0.95), location: 1)
                ], startPoint: .top, endPoint: .bottom)
                if dimmed { Color.black.opacity(scene == .night ? 0.05 : 0.24) }
            }
            .animation(motion.animation(.easeInOut(duration: 0.9)), value: scene)
            .animation(motion.fade, value: dimmed)
        }
        .clipped().allowsHitTesting(false).accessibilityHidden(true)
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize, time: Double) {
        let w = size.width, h = size.height
        guard w > 0, h > 0 else { return }
        let t = time.truncatingRemainder(dividingBy: 86400)
        let amber = Color(hex: 0xFFE6A9)
        if scene != .rain {
            let x = scene == .sky ? 0.5 : scene == .forest ? 0.58 : 0.67
            let y = scene == .sky ? 0.27 : scene == .forest ? 0.25 : 0.286
            let center = CGPoint(x: x * w, y: y * h)
            let r = w * (0.23 + 0.035 * sin(t * 0.85))
            context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2*r, height: 2*r)),
                         with: .radialGradient(Gradient(colors: [amber.opacity(0.37), .clear]),
                                               center: center, startRadius: 0, endRadius: r))
        }
        switch scene {
        case .night:
            for index in 1...64 {
                let p = Double(index)
                let x = w * (p * 0.618).truncatingRemainder(dividingBy: 1)
                let y = h * 0.285 * (p * 0.3271).truncatingRemainder(dividingBy: 1)
                let r = 0.9 + 0.35 * cos(p * 17)
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2*r, height: 2*r)),
                             with: .color(.prayerIvory.opacity(0.42 + 0.41 * sin(t * 1.1 + p * 3.71))))
            }
            let k = t.truncatingRemainder(dividingBy: 13)
            if k < 1.4 {
                let a = CGPoint(x: w * (0.66 - k * 0.27), y: h * (0.12 + k * 0.083))
                let b = CGPoint(x: a.x + 60, y: a.y - 42)
                var trail = Path()
                trail.move(to: a)
                trail.addLine(to: b)
                let gradient = Gradient(colors: [Color.prayerIvory.opacity(sin(k * .pi / 1.4)), .clear])
                context.stroke(trail, with: .linearGradient(gradient, startPoint: a, endPoint: b), lineWidth: 1.5)
            }
        case .rain:
            var rain = Path()
            for i in 1...128 {
                let p = Double(i)
                let y = (t * (310 + 120 * cos(p * 7)) + p * h * 0.317).truncatingRemainder(dividingBy: h)
                let x = (w * (1 + (p * 0.618).truncatingRemainder(dividingBy: 1)) - y * 0.08)
                    .truncatingRemainder(dividingBy: w)
                rain.move(to: CGPoint(x: x, y: y))
                rain.addLine(to: CGPoint(x: x - 1.4, y: y + 17 + 9 * sin(p)))
            }
            context.stroke(rain, with: .color(.white.opacity(0.28)), lineWidth: 0.85)
        case .forest:
            for i in 1...36 {
                let p = Double(i)
                let x = w * (p * 0.619).truncatingRemainder(dividingBy: 1) + 10 * sin(p + t * 0.7)
                let y = h * (0.32 + 0.17 * cos(p * 13)) + 16 * cos(t * 0.56 + p)
                let intensity = 0.5 + 0.48 * sin(t + p * 17)
                context.fill(Path(ellipseIn: CGRect(x: x - 7, y: y - 7, width: 14, height: 14)),
                             with: .radialGradient(Gradient(colors: [amber.opacity(intensity), .clear]),
                                                   center: CGPoint(x: x, y: y), startRadius: 1, endRadius: 7))
            }
        case .sea, .sky, .dawn:
            for i in 1...5 {
                let p = Double(i)
                let x = (t * (3 + p) + w * p * 0.773).truncatingRemainder(dividingBy: w * 1.8) - w * 0.4
                let y = h * (0.155 + 0.034 * p)
                let r = w * 0.32
                var cloud = context
                cloud.translateBy(x: x, y: y)
                cloud.scaleBy(x: 1, y: 0.1)
                cloud.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: 2*r, height: 2*r)),
                           with: .radialGradient(Gradient(colors: [.white.opacity(0.28), .clear]),
                                                 center: .zero, startRadius: 0, endRadius: r))
            }
        }
        if scene == .night || scene == .sea || scene == .dawn {
            for i in 1...44 {
                let p = Double(i), wave = t * 1.5 + p * 2.3
                let x = w * (0.58 + 0.18 * sin(8 * p) + 0.028 * sin(wave))
                let y = h * (0.411 + 0.14 * (p * 0.618).truncatingRemainder(dividingBy: 1))
                let width = 12 + 9 * cos(wave)
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: width, height: 1.4)),
                             with: .color(amber.opacity(0.23 + 0.21 * sin(wave))))
            }
        }
    }
}

struct PrayerScenePicker: View {
    let current: PrayerScene
    let choose: (PrayerScene) -> Void
    var disableVoice = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12),
                                 count: type.isAccessibilitySize ? 1 : 2), spacing: 12) {
            ForEach(PrayerScene.allCases) { scene in
                let selected = current == scene
                Button {
                    choose(scene)
                    dismiss()
                } label: {
                    Text(scene.title)
                        .font(.subheadline.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 86, alignment: .bottomLeading)
                        .padding(12)
                        .background {
                            PrayerSky(scene: scene)
                            .overlay(LinearGradient(colors: [.clear, .black.opacity(0.78)],
                                                    startPoint: .center, endPoint: .bottom))
                            .allowsHitTesting(false)
                        }
                        .clipShape(.rect(cornerRadius: 18))
                        .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(selected ? Color.prayerGold : .white.opacity(0.12), lineWidth: selected ? 2 : 1) }
                        .overlay(alignment: .topTrailing) {
                            if selected {
                                Image(systemName: "checkmark.circle.fill")
                                    .symbolRenderingMode(.palette).foregroundStyle(Color.prayerBlue, Color.prayerGold)
                                    .font(.title3).padding(9)
                            }
                        }
                        .contentShape(.rect(cornerRadius: 18))
                }
                .accessibilityIdentifier("scene." + scene.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .disabled(disableVoice && scene.sound == .voice)
            }
        }
    }
}
