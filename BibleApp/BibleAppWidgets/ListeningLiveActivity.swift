import ActivityKit
import SwiftUI
import WidgetKit

struct ListeningLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ListeningAttributes.self) { context in
            if let prayer = context.state.prayer {
                PrayerActivityView(prayer: prayer, line: context.state.current, playing: context.state.isPlaying)
                    .activityBackgroundTint(Color(red: 0.07, green: 0.14, blue: 0.20))
                    .activitySystemActionForegroundColor(.white)
                    .widgetURL(prayer.url)
            } else {
                LyricsLockScreenView(context: context)
                    .widgetURL(Self.listenURL)
            }
        } dynamicIsland: { context in
            let state = context.state
            let prayer = state.prayer
            let symbol = prayer?.symbol ?? "quote.bubble.fill"
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(prayer?.phase ?? context.attributes.episodeTitle, systemImage: symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .padding(.leading, prayer == nil ? 0 : 10)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let prayer {
                        PrayerClock(prayer: prayer).font(.caption.weight(.medium))
                            .padding(.trailing, 12)
                    } else {
                        PlaybackIndicator(isPlaying: state.isPlaying).font(.caption.weight(.semibold))
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let prayer {
                        PrayerActivityView(prayer: prayer, line: state.current,
                                           playing: state.isPlaying, island: true)
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(state.current ?? context.attributes.episodeTitle)
                                .font(.system(.body, design: .serif).weight(.semibold))
                                .lineLimit(2)
                            if let next = state.next {
                                Text(next).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                    }
                }
            } compactLeading: {
                Image(systemName: symbol)
            } compactTrailing: {
                if let prayer, state.isPlaying {
                    PrayerClock(prayer: prayer, compact: true).font(.caption2).frame(maxWidth: 45)
                } else {
                    PlaybackIndicator(isPlaying: state.isPlaying)
                }
            } minimal: {
                Image(systemName: state.isPlaying ? symbol : "pause.fill")
            }
            .widgetURL(prayer?.url ?? Self.listenURL)
        }
    }

    private static let listenURL = URL(string: "bibleapp://listen")
}

private struct LyricsLockScreenView: View {
    let context: ActivityViewContext<ListeningAttributes>

    var body: some View {
        let state = context.state
        VStack(spacing: 6) {
            Text(state.previous ?? " ")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(state.current ?? context.attributes.episodeTitle)
                .font(.system(.body, design: .serif).weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            Text(state.next ?? " ")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

private struct PlaybackIndicator: View {
    let isPlaying: Bool

    var body: some View {
        Image(systemName: isPlaying ? "waveform" : "pause.fill")
            .accessibilityLabel(isPlaying ? "Playing" : "Paused")
    }
}

private extension ListeningAttributes {
    static let preview = ListeningAttributes(episodeID: "test", episodeTitle: "Test Episode")
}

private extension ListeningAttributes.ContentState {
    static let playing = Self(previous: "and just get in a comfortable spot",
                              current: "and just take a moment in the quiet.",
                              next: "Just kind of shut everything else out.",
                              isPlaying: true)
    static let long = Self(previous: "I'm gonna read through some scripture.",
                           current: "But right now, just focus on getting your mind quiet and let everything else fall away",
                           next: nil,
                           isPlaying: false)
    static let beforeFirstLine = Self(previous: nil, current: nil,
                                      next: "I'm going to invite you to close your eyes",
                                      isPlaying: true)
}

#Preview("Lock Screen", as: .content, using: ListeningAttributes.preview) {
    ListeningLiveActivity()
} contentStates: {
    ListeningAttributes.ContentState.playing
    ListeningAttributes.ContentState.long
    ListeningAttributes.ContentState.beforeFirstLine
}

#Preview("Expanded", as: .dynamicIsland(.expanded), using: ListeningAttributes.preview) {
    ListeningLiveActivity()
} contentStates: {
    ListeningAttributes.ContentState.playing
    ListeningAttributes.ContentState.long
}

#Preview("Compact", as: .dynamicIsland(.compact), using: ListeningAttributes.preview) {
    ListeningLiveActivity()
} contentStates: {
    ListeningAttributes.ContentState.playing
    ListeningAttributes.ContentState.long
}

#Preview("Minimal", as: .dynamicIsland(.minimal), using: ListeningAttributes.preview) {
    ListeningLiveActivity()
} contentStates: {
    ListeningAttributes.ContentState.playing
}
