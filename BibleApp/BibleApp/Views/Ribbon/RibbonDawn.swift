import SwiftUI

func dawnRamp(_ time: Double, _ from: Double, _ to: Double) -> Double {
    let x = min(1, max(0, (time - from) / (to - from)))
    return x * x * (3 - 2 * x)
}

enum DawnScene { case splash, onboarding, today }

/// The sun and shoreline in the 800 × 1680 illustration are at 31% and
/// 39.4% of its height. Use the same crop for the still image and its light.
private struct DawnLayout {
    let artwork: CGSize
    let origin: CGPoint
    let sun: CGPoint
    var shore: CGFloat { origin.y + 0.394 * artwork.height }

    init(_ size: CGSize, scene: DawnScene) {
        if scene == .today {
            // Match the short, panoramic crop behind the Today greeting.
            artwork = CGSize(width: size.width, height: size.height * 2.51)
            origin = CGPoint(x: 0, y: -size.height * 0.084)
            sun = CGPoint(x: size.width * 0.667, y: origin.y + artwork.height * 0.31)
            return
        }
        let width = max(size.width, size.height / 2.1)
        artwork = CGSize(width: width, height: width * 2.1)
        let sunHeight = size.height * (scene == .onboarding ? 0.55 : 0.46)
        origin = CGPoint(x: (size.width - width) / 2, y: min(0, sunHeight - artwork.height * 0.31))
        sun = CGPoint(x: origin.x + width * 0.667, y: origin.y + artwork.height * 0.31)
    }
}

struct DawnArtwork: View {
    var scene: DawnScene = .splash
    var body: some View {
        GeometryReader { proxy in
            let layout = DawnLayout(proxy.size, scene: scene)
            Image("RibbonDawn")
                .resizable()
                .frame(width: layout.artwork.width, height: layout.artwork.height)
                .offset(x: layout.origin.x, y: layout.origin.y)
        }
        .clipped()
    }
}

/// Only the light, reflections and birds redraw over the static landscape.
struct DawnLight: View {
    let time: Double
    var scene: DawnScene = .splash

    var body: some View {
        Canvas { context, size in
            let layout = DawnLayout(size, scene: scene)
            let sun = layout.sun
            let unit = min(1.6, size.width / 390)
            let gold = Color(hex: 0xFFDE83)
            let rise = dawnRamp(time, 0.16, 0.94)
            let radius = (45 + 94 * rise) * unit
            let intensity = rise * (1 - 0.54 * dawnRamp(time, 0.85, 1.5))
                + (scene != .splash ? 0.12 * sin(time * 1.8) : 0)
            let glow = Gradient(colors: [.white.opacity(0.8), gold.opacity(0.42), .clear])
            context.opacity = intensity
            context.fill(Path(ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius,
                                                 width: 2 * radius, height: 2 * radius)),
                         with: .radialGradient(glow, center: sun, startRadius: 0, endRadius: radius))

            // Surface highlights travel out from the sun along the painted reflection.
            for i in 0..<36 {
                let n = Double(i)
                let depth = (n + 0.5) / 36
                let wave = time * 6 - n * 0.36
                let sparkle = 0.5 + 0.5 * cos(wave + n * 2.4)
                let x = sun.x - depth * layout.artwork.width * 0.095
                    + unit * ((10 + 24 * depth) * sin(n * 7.2) + 5 * sin(wave))
                let y = layout.shore + depth * (size.height - layout.shore) + unit * 2 * sin(wave)
                let width = unit * (4 + 21 * sparkle)
                context.opacity = dawnRamp(time, 0.15 + depth * 0.42, 0.58 + depth * 0.42) * sparkle * 0.86
                let glint = CGRect(x: x - width / 2, y: y, width: width, height: unit * (1.1 + depth))
                context.fill(Path(ellipseIn: glint), with: .color(Color(hex: 0xFFF6CE)))
            }

            // Continue the flock across the sky once. Keep it below the wordmark.
            let flight = scene == .splash ? 0.085 + time * 0.17 : 0.34 + time * 0.12
            guard flight < 1.1 else { return }
            for i in 0..<3 {
                let n = Double(i)
                let x = size.width * flight + n * 23 * unit
                let altitude: Double
                switch scene {
                case .splash: altitude = size.height * 0.33 - unit * time * 32
                case .onboarding: altitude = size.height * (0.43 - time * 0.016)
                case .today: altitude = size.height * (0.69 - time * 0.022)
                }
                let y = altitude - unit * (12 * sin(n * 2.6) + 3 * sin(time * 3 + n))
                var bird = context
                bird.translateBy(x: x, y: y)
                let scale = unit * (1 - n * 0.17)
                bird.scaleBy(x: scale, y: scale)
                let clearOfControls = scene == .onboarding ? 1 - dawnRamp(x / max(1, size.width), 0.69, 0.81) : 1
                bird.opacity = 0.74 * dawnRamp(time, 0.12, 0.52) * clearOfControls
                let tip = -2.5 + 4.5 * sin(time * 9 + n * 1.8)
                var wings = Path()
                wings.move(to: CGPoint(x: -11, y: tip))
                wings.addQuadCurve(to: .zero, control: CGPoint(x: -5, y: tip * 0.76 - 2))
                wings.addQuadCurve(to: CGPoint(x: 10, y: tip - 2), control: CGPoint(x: 4, y: tip * 0.76 - 3))
                wings.addQuadCurve(to: CGPoint(x: 0, y: 2.2), control: CGPoint(x: 4, y: tip * 0.76 - 1))
                wings.addQuadCurve(to: CGPoint(x: -11, y: tip), control: CGPoint(x: -5, y: tip * 0.76))
                bird.fill(wings, with: .color(Color.ribbonSage))
            }
        }
    }
}
