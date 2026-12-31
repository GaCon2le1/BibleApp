import SwiftUI
import BibleFeedKit

struct IntroPrayerPlayer: View {
    let session: PrayerSession
    let availableHeight: CGFloat
    let finish: () -> Void
    @State private var scrubbing = false
    private let audio = AudioPlayer.shared

    var body: some View {
        VStack(spacing: 6) {
            Text(session.recording.title)
                .font(.ribbonSerif(28, weight: .semibold)).tracking(-1)
                .accessibilityAddTraits(.isHeader)
            Text(session.recording.episode.subtitle)
                .font(.subheadline).foregroundStyle(Color.ribbonSage)
        }
        .multilineTextAlignment(.center)
        .ribbonEntrance()
        Spacer(minLength: 22)
        if audio.prayerFailed {
            Text("This prayer couldn’t play.").font(.headline)
            Button("Try again", systemImage: "arrow.clockwise") { audio.playPrayer(session) }
                .frame(minHeight: 44)
            Spacer(minLength: 24)
        } else {
            IntroCaptions(session: session, availableHeight: availableHeight)
                .ribbonEntrance(2)
            Spacer(minLength: 22)
            PrayerTransport(session: session, scrubbing: $scrubbing, introductory: true)
                .foregroundStyle(Color.ribbonRed)
                .disabled(!audio.prayerReady)
                .ribbonEntrance(3)
            Button("Finish prayer", action: finish)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ribbonRed)
                .frame(minHeight: 44)
                .accessibilityIdentifier("intro.finish")
        }
    }
}

private struct IntroCaptions: View {
    let session: PrayerSession
    let availableHeight: CGFloat
    @ScaledMetric private var lineHeight: CGFloat = 30
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.dynamicTypeSize) private var typeSize
    private let audio = AudioPlayer.shared

    var body: some View {
        // Never preview lines from the guided reflection outside the short recording.
        let range = session.range
        let lines = session.timeline.transcript.lines.filter { range.contains($0.start) }
        let time = audio.prayer?.id == session.id ? audio.elapsed : session.range.upperBound.nextDown
        let current = lines.lastIndex { $0.start <= time } ?? 0
        // Keep the same typesetting as a line moves up. Interpolating font
        // sizes would rewrap the words midway through the transition.
        let room = availableHeight * 0.75 - 325
        let next = !typeSize.isAccessibilitySize && room >= 7 * lineHeight ? 1 : 0
        let previous = next == 1 && room >= 10 * lineHeight ? 1 : 0
        IntroCaptionLayout(focus: current, previous: previous, next: next) {
            ForEach(lines.indices, id: \.self) { index in
                let active = index == current
                Text(lines[index].text)
                    .font(.ribbonSerif(21, weight: .medium))
                    .scaleEffect(active ? 1 : 0.80)
                    .foregroundStyle(active ? Color.ribbonRed : Color.ribbonMuted)
                    .accessibilityHidden(!active)
                    .accessibilityIdentifier(active ? "intro.caption" : "intro.neighbor")
                    .opacity((current - previous...current + next).contains(index) ? 1 : 0)
            }
        }
        .clipped()
        .multilineTextAlignment(.center)
        .animation(motion.isFull ? .easeInOut(duration: 0.33) : nil, value: current)
    }
}

/// The short clip has only a handful of lines. Keep them in a single column
/// and pan it as a unit so outgoing text never crosses the incoming line.
private struct IntroCaptionLayout: Layout {
    let focus: Int
    let previous: Int
    let next: Int
    private let spacing: CGFloat = 9

    private func window(_ index: Int, heights: [CGFloat]) -> Range<Int> {
        max(0, index - previous)..<min(heights.count, index + next + 1)
    }

    private func height(_ rows: ArraySlice<CGFloat>) -> CGFloat {
        rows.reduce(0, +) + CGFloat(max(0, rows.count - 1)) * spacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let heights = subviews.map { $0.sizeThatFits(.init(width: width, height: nil)).height }
        // Reserve the tallest group even when the current sentence is short.
        let tallest = heights.indices.map { height(heights[window($0, heights: heights)]) }.max() ?? 0
        return CGSize(width: width, height: tallest)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let row = ProposedViewSize(width: bounds.width, height: nil)
        let heights = subviews.map { $0.sizeThatFits(row).height }
        let visible = window(focus, heights: heights)
        var y = bounds.midY - height(heights[visible]) / 2
        for h in heights.prefix(visible.lowerBound) { y -= h + spacing }
        for (view, h) in zip(subviews, heights) {
            view.place(at: CGPoint(x: bounds.midX, y: y), anchor: .top, proposal: row)
            y += h + spacing
        }
    }
}

struct FirstPrayerReminder: View {
    let recording: PrayerRecording
    @Binding var date: Date
    let done: () -> Void
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var typeSize
    private let reminder = PrayerReminder.shared

    var body: some View {
        VStack(spacing: 12) {
            Text("Amen.")
                .font(.ribbonSerif(32, weight: .semibold))
                .overlay { if !typeSize.isAccessibilitySize { AmenRays() } }
                .accessibilityAddTraits(.isHeader)
            Text("\(recording.title) · \(recording.episode.subtitle)")
                .font(.subheadline).foregroundStyle(Color.ribbonMuted)
            Text("Pray again tomorrow?")
                .font(.ribbonSerif(23, weight: .semibold))
                .padding(.top, 18)
            Text("Pick a time for a daily reminder.")
                .font(.subheadline).foregroundStyle(Color.ribbonMuted)
            DatePicker(selection: $date, displayedComponents: .hourAndMinute) {
                Label {
                    Text("Every day at")
                } icon: {
                    Image(systemName: TodayClock.evening(at: date) ? "moon.stars.fill" : "sun.max.fill")
                        .foregroundStyle(TodayClock.evening(at: date) ? Color.ribbonSage : Color.ribbonGold)
                        .contentTransition(motion.isFull ? .symbolEffect(.replace) : .opacity)
                        .accessibilityHidden(true)
                }
            }
            .datePickerStyle(.compact)
            .padding(16)
            .background(Color.ribbonPaper, in: .rect(cornerRadius: 20))
            .accessibilityIdentifier("intro.time")
            .ribbonEntrance(3)
            if reminder.denied {
                Text("Notifications are off. You can also set a reminder later in My Faith.")
                    .font(.footnote).foregroundStyle(Color.ribbonMuted)
            } else if let error = reminder.error {
                Text(error).font(.footnote).foregroundStyle(Color.ribbonRed)
            }
        }
        .multilineTextAlignment(.center)
        .disabled(reminder.busy)
        .ribbonEntrance()
        Spacer(minLength: 24)
        VStack(spacing: 6) {
            if reminder.denied {
                Button("Open notification settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
                .buttonStyle(RibbonActionStyle())
            } else {
                Button("Set daily reminder") {
                    Task {
                        await reminder.schedule(date)
                        if reminder.time != nil, !reminder.denied, reminder.error == nil { done() }
                    }
                }
                .buttonStyle(RibbonActionStyle())
                .accessibilityIdentifier("intro.reminder")
            }
            Button("Maybe later", action: done)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ribbonRed)
                .frame(minHeight: 44)
                .accessibilityIdentifier("intro.later")
        }
        .disabled(reminder.busy)
        .ribbonEntrance(5)
        .task(id: phase) {
            if phase == .active { await reminder.refresh() }
        }
    }
}
