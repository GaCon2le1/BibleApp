import SwiftUI
import BibleFeedKit

/// Use the same lake and light as Splash. The foreground crop leaves the
/// upper sky clear for the wordmark and the lower edge clear for text.
struct IntroHorizon: View {
    let mood: RibbonMood?
    let listening: Bool
    let night: Bool
    @Environment(\.ribbonMotion) private var motion

    private var sky: Color { mood?.skyTint ?? .clear }

    var body: some View {
        ZStack {
            if night {
                DailyLandscape(art: "RibbonNight")
                    .overlay(LinearGradient(colors: [.ribbonCream.opacity(0.88), .clear, .clear],
                                            startPoint: .top, endPoint: .bottom))
            } else {
                DawnArtwork(scene: .onboarding)
                    .overlay {
                        LinearGradient(colors: [sky.opacity(0.48), sky.opacity(0.16), .clear],
                                       startPoint: .top, endPoint: .bottom)
                            .animation(motion.animation(.easeInOut(duration: 0.55)), value: sky)
                    }
                if motion.isFull {
                    IntroSunlight(listening: listening)
                }
            }
        }
        .mask(LinearGradient(stops: [.init(color: .black, location: 0.78),
                                     .init(color: .clear, location: 1)],
                             startPoint: .top, endPoint: .bottom))
        .animation(motion.animation(.easeInOut(duration: 0.65)), value: night)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Run once on idle pages. While listening, freeze the scene with the audio
/// and resume at the same position, without restarting the flock.
private struct IntroSunlight: View {
    let listening: Bool
    @State private var elapsed: TimeInterval = 0
    @State private var since: Date?
    @State private var settled = false
    private var running: Bool {
        listening ? AudioPlayer.shared.isPlaying && !AudioPlayer.shared.isBuffering : !settled
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: since == nil)) { frame in
            let seconds = elapsed + (since.map { max(0, frame.date.timeIntervalSince($0)) } ?? 0)
            DawnLight(time: seconds, scene: .onboarding)
        }
        .onChange(of: running, initial: true) { _, active in
            if let since { elapsed += max(0, -since.timeIntervalSinceNow) }
            since = active ? .now : nil
        }
        .task(id: listening) {
            settled = false
            guard !listening else { return }
            do { try await Task.sleep(for: .seconds(7)) } catch { return }
            settled = true
        }
    }
}

/// Short outward rays echo the bookmark's golden halo, without obscuring
/// the title or reserving space in the layout.
struct AmenRays: View {
    @Environment(\.ribbonMotion) private var motion
    @State private var appeared = false

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                rays.scaleEffect(x: -1, y: 1)
                Spacer(minLength: proxy.size.width + 24)
                rays
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            withAnimation(motion.animation(.easeOut(duration: 0.75).delay(0.12))) { appeared = true }
        }
    }

    private var rays: some View {
        ZStack(alignment: .leading) {
            ForEach(-2...2, id: \.self) { index in
                Capsule()
                    .fill(LinearGradient(colors: [.ribbonGold.opacity(0.2), .ribbonGold, .ribbonGold.opacity(0.1)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: CGFloat(33 - 5 * abs(index)), height: 1.5)
                    .offset(x: 7)
                    .rotationEffect(.degrees(14 * Double(index)), anchor: .leading)
            }
        }
        .fixedSize()
        .opacity(appeared ? 0.85 : 0)
        .scaleEffect(appeared || !motion.isFull ? 1 : 0.2, anchor: .leading)
    }
}

