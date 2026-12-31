import SwiftUI

struct DailyLandscape: View {
    let art: String
    var mood: RibbonMood?
    var statusBarHeight: CGFloat?
    @Environment(\.ribbonMotion) private var motion
    private var night: Bool { art == "RibbonNight" }
    // Today has a shorter header. Place the crescent below its period switch.
    private var moonHeight: CGFloat { statusBarHeight == nil ? 0.48 : 0.64 }

    var body: some View {
        ZStack {
            ZStack {
                if night {
                    GeometryReader { proxy in
                        Image(art)
                            .resizable()
                            .frame(width: proxy.size.width, height: proxy.size.height * 2.51)
                            .offset(y: proxy.size.height * (moonHeight - 0.71))
                    }
                } else {
                    DawnArtwork(scene: .today)
                }
                if motion.isFull {
                    DailySkyLight(night: night, moonHeight: moonHeight)
                }
            }
            .id(art)
            .transition(.opacity)
            let tint = mood?.skyTint ?? .clear
            LinearGradient(colors: [tint.opacity(night ? 0.18 : 0.48), tint.opacity(0.12), .clear],
                           startPoint: .top, endPoint: .bottom)
                .animation(motion.animation(.easeInOut(duration: 0.55)), value: tint)
        }
        .animation(motion.animation(.easeInOut(duration: 0.46)), value: art)
        .clipped()
        .overlay(alignment: .top) {
            if let statusBarHeight, statusBarHeight > 0 {
                LinearGradient(colors: [.ribbonCream.opacity(0.85), .ribbonCream.opacity(0.58), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: statusBarHeight + 12)
                    .opacity(night ? 1 : 0)
                    .animation(motion.gentle, value: night)
            }
        }
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [.ribbonCream.opacity(0), .ribbonCream], startPoint: .top, endPoint: .bottom)
                .frame(height: 55)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// Changing the mood updates only the tint. The flock flies past once per sky.
private struct DailySkyLight: View {
    let night: Bool
    let moonHeight: CGFloat
    @State private var appeared = false

    var body: some View {
        KeyframeAnimator(initialValue: 0.0, trigger: appeared) { seconds in
            if night {
                nightLight(seconds)
            } else {
                DawnLight(time: seconds, scene: .today)
            }
        } keyframes: { _ in
            LinearKeyframe(6.5, duration: 6.5)
        }
        .onAppear { appeared = true }
    }

    private func nightLight(_ time: Double) -> some View {
        Canvas { context, size in
            let moon = CGPoint(x: size.width * 0.67, y: size.height * moonHeight)
            let halo = sin(.pi * dawnRamp(time, 0, 3.6))
            let radius = size.height * (0.24 + 0.15 * halo)
            let gold = Color(hex: 0xFFEFBD)
            let disk = CGRect(x: moon.x - radius, y: moon.y - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: disk), with: .radialGradient(
                Gradient(colors: [gold.opacity(0.46 * halo), .clear]), center: moon, startRadius: 0, endRadius: radius
            ))

            // Keep the brightest stars and their trails away from the date and controls.
            for index in 0..<9 {
                let i = Double(index)
                let pulse = sin(.pi * dawnRamp(time, i * 0.55, i * 0.55 + 1.9))
                let x = size.width * (0.35 + Double((index * 7) % 11) * 0.057)
                let y = size.height * (0.55 + Double((index * 3) % 5) * 0.042)
                let r = pulse * (index.isMultiple(of: 2) ? 5 : 3)
                context.opacity = 0.9 * pulse
                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.16, width: 2 * r, height: r * 0.32)), with: .color(gold))
                context.fill(Path(ellipseIn: CGRect(x: x - r * 0.16, y: y - r, width: r * 0.32, height: 2 * r)), with: .color(.white))
            }
            let travel = dawnRamp(time, 0.45, 2.1)
            guard travel > 0, travel < 1 else { return }
            let head = CGPoint(x: size.width * (0.99 - 0.27 * travel), y: size.height * (0.48 + 0.25 * travel))
            let tail = CGPoint(x: head.x + 49, y: head.y - 26)
            var streak = Path()
            streak.move(to: head)
            streak.addLine(to: tail)
            context.opacity = sin(.pi * travel)
            context.stroke(streak, with: .linearGradient(Gradient(colors: [.white, .clear]),
                                                         startPoint: head, endPoint: tail), lineWidth: 1.5)
        }
    }
}

