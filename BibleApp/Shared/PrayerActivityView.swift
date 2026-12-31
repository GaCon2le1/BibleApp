import SwiftUI
import AppIntents
import WidgetKit

/// Used both by the Live Activity and by its interactive preview in Ribbon.
struct PrayerActivityView: View {
    let prayer: PrayerActivityState
    let line: String?
    let playing: Bool
    var island = false
    private let gold = Color(red: 1, green: 0.82, blue: 0.62)

    var body: some View {
        VStack(spacing: island ? 4 : 8) {
            if !island {
                HStack(spacing: 7) {
                    Label(prayer.phase, systemImage: prayer.symbol)
                        .fontWeight(.semibold)
                    if !prayer.reference.isEmpty {
                        Text("·").accessibilityHidden(true)
                        Text(prayer.reference)
                    }
                    Spacer(minLength: 0)
                    PrayerClock(prayer: prayer)
                }
                .lineLimit(1)
                .font(.caption)
                .foregroundStyle(gold)
            }
            Text(line ?? (prayer.resting ? "Rest in stillness" : "A moment of prayer"))
                .font(.system(island ? .subheadline : .body, design: .serif, weight: .medium))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.84)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .privacySensitive(line != nil && !prayer.resting)
            controls
        }
        .padding(.horizontal, island ? 10 : 16)
        .padding(.vertical, island ? 0 : 12)
    }

    private var controls: some View {
        HStack(spacing: 8) {
            if !prayer.resting { button(.back, "gobackward.5", "Back 5 seconds") }
            if playing { button(.pause, "pause.fill", "Pause prayer", primary: true) }
            else { button(.play, "play.fill", "Resume prayer", primary: true) }
            if !prayer.resting { button(.forward, "goforward.5", "Forward 5 seconds") }
            Spacer(minLength: 0)
            switch prayer.shortcut {
            case .pray: button(.pray, "forward.end.fill", "Jump to prayer", text: "Pray")
            case .nextLine: button(.nextLine, "forward.fill", "Continue after silence", text: "Continue")
            case .replay: button(.replay, "arrow.counterclockwise", "Replay prayer", text: "Replay")
            case nil:
                if prayer.remaining <= PrayerActivityState.extendThreshold {
                    button(.extend, "plus", "Add 10 minutes", text: "10 min")
                }
                button(.endSounds, "stop.fill", "End sounds", text: "End")
            default: EmptyView()
            }
        }
        .buttonStyle(.plain)
        .font(.subheadline.weight(.semibold))
    }

    private func button(_ action: PrayerActivityState.Action, _ icon: String, _ label: String,
                        text: String? = nil, primary: Bool = false) -> some View {
        let intent = PrayerPlaybackIntent(action, sessionID: prayer.sessionID)
        let face = HStack(spacing: 5) {
            Image(systemName: icon).font(text == nil ? .headline : .caption)
            if let text { Text(text).lineLimit(1).minimumScaleFactor(0.72) }
        }
        .foregroundStyle(primary ? Color.black : Color.white)
        .padding(.horizontal, text == nil ? 0 : 12)
        .frame(minWidth: 44, minHeight: 44)
        .background(primary ? gold : Color.white.opacity(0.14), in: Capsule())
        .contentShape(.capsule)
        return Group {
            #if WIDGET_EXTENSION
            Button(intent: intent) { face }
            #else
            Button { Task { _ = try? await intent.perform() } } label: { face }
            #endif
        }
        .accessibilityLabel(Text(label))
        .accessibilityIdentifier("live." + action.rawValue)
    }
}

struct PrayerClock: View {
    let prayer: PrayerActivityState
    var compact = false

    var body: some View {
        HStack(spacing: 4) {
            if prayer.sleeping && !compact { Image(systemName: "moon.zzz.fill") }
            if let deadline = prayer.deadline {
                let now = Date.now
                Text(timerInterval: now...max(now, deadline), countsDown: true)
                    .multilineTextAlignment(.trailing)
                    .frame(width: compact ? 41 : (prayer.remaining >= 3600 ? 60 : 43))
            } else {
                if !compact { Image(systemName: "pause.fill") }
                Text(verbatim: String(format: "%d:%02d", prayer.remaining / 60, prayer.remaining % 60))
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.76)
    }
}
