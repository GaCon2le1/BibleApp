import SwiftUI

/// Draw the waveform as one layer. The native slider underneath handles
/// gestures and VoiceOver, including while the audio clock is paused.
struct ChapterWaveformTrack: View {
    let waveform: ChapterWaveform
    var markers: [Double] = []
    let progress: CGFloat
    let tint: Color
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let animated = motion.isFull
        let color = tint
        let bars = waveform.bars
        let fraction = min(1, max(0, progress))
        Canvas { context, size in
            let step = size.width / CGFloat(bars.count)
            let width = min(3, step * 0.67)
            let playhead = fraction * size.width
            var played = Path()
            var upcoming = Path()
            for (i, value) in bars.enumerated() {
                let x = (CGFloat(i) + 0.5) * step
                let lift = animated ? max(0, 1 - abs(x - playhead) / (step * 3)) : 0
                let height = (4 + CGFloat(value) / 255 * 22) * (1 + lift * 0.32)
                let rect = CGRect(x: x - width / 2, y: (size.height - height) / 2,
                                  width: width, height: height)
                let bar = Path(roundedRect: rect, cornerRadius: width / 2)
                if x <= playhead { played.addPath(bar) } else { upcoming.addPath(bar) }
            }
            context.fill(upcoming, with: .color(color.opacity(0.28)))
            context.fill(played, with: .color(color))
            var lastMarker: CGFloat = -6
            for fraction in markers {
                let x = size.width * fraction
                guard x > lastMarker + 4 else { continue }
                lastMarker = x
                let tick = CGRect(x: x - 0.6, y: 3, width: 1.2, height: size.height - 6)
                context.fill(Path(tick), with: .color(color.opacity(0.72)))
            }
            let cursor = CGRect(x: playhead - 1.5, y: 4, width: 3, height: size.height - 8)
            context.fill(Path(roundedRect: cursor, cornerRadius: 1.5), with: .color(color))
        }
        .scaleEffect(x: direction == .rightToLeft ? -1 : 1)
        .accessibilityHidden(true)
    }
}

/// Only this small header view observes the playhead. Each bar samples the
/// speech envelope at a slightly different point around the current time.
struct ChapterEqualizer: View {
    let audio: AudioPlayer
    let waveform: ChapterWaveform?
    @Environment(\.ribbonMotion) private var motion

    var body: some View {
        let active = audio.isPlaying && !audio.isBuffering
        let moving = active && motion.isFull && waveform != nil
        let time = moving ? audio.elapsed : 0
        HStack(spacing: 2) {
            ForEach(0..<5) { bar in
                let base = CGFloat(18 - abs(bar - 2) * 4)
                let energy = moving ? waveform?.level(at: time + Double(bar - 2) * 0.11) ?? 0 : 0
                Capsule()
                    .frame(width: 2.5, height: active && !moving ? base : 4 + base * energy)
                    .animation(motion.isFull ? .easeInOut(duration: 0.13) : nil, value: energy)
            }
        }
        .frame(width: 42, height: 24)
        .accessibilityHidden(true)
    }
}

struct ChapterPlayHalo: View {
    @Environment(\.scenePhase) private var phase
    let tint: Color

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: phase != .active)) { frame in
            let phase = frame.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3.8) / 3.8
            let pulse = (1 - cos(phase * 2 * .pi)) / 2
            Circle()
                .fill(tint.opacity(0.09 + 0.08 * pulse))
                .scaleEffect(1.09 + 0.20 * pulse)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
