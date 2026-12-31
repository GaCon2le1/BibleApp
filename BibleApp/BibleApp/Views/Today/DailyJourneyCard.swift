import SwiftUI
import BibleFeedKit

/// Shortcut on the landscape. The detailed checklist stays below the devotional.
struct DailyJourneyButton: View {
    let day: DailyJourney.Day
    let action: () -> Void
    @Environment(\.ribbonMotion) private var motion

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: day.complete ? "checkmark.circle.fill" : "leaf.fill")
                    .accessibilityHidden(true)
                Text(day.complete ? "Journey complete" : "Daily journey")
                Text("\(day.count)/3")
                    .monospacedDigit()
                    .contentTransition(motion.isFull ? .numericText() : .opacity)
                Image(systemName: "chevron.down").font(.caption2.bold())
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.ribbonSage)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Color.ribbonPaper.opacity(0.92), in: Capsule())
            .frame(minHeight: 44)
            .contentShape(.rect)
            .animation(motion.gentle, value: day.count)
        }
        .accessibilityLabel("Daily journey")
        .accessibilityValue("\(day.count) of 3 complete")
        .accessibilityHint("Show today’s steps and the last seven days")
        .accessibilityIdentifier("daily.journey")
    }
}

struct DailyJourneyCard: View {
    let journey: DailyJourney
    let markRead: () -> Void
    let pray: () -> Void
    let reflect: () -> Void
    @Environment(\.ribbonMotion) private var motion
    private var today: DailyJourney.Day { journey.today }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("Your daily journey")
                    .font(.ribbonSerif(21, weight: .semibold)).tracking(-0.6)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Text("\(today.count)/3")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(Color.ribbonSage)
                    .contentTransition(motion.isFull ? .numericText() : .opacity)
                    .accessibilityLabel("\(today.count) of 3 complete")
                    .accessibilityIdentifier("journey.progress")
            }
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { step in
                    Capsule()
                        .fill(step < today.count ? Color.ribbonSage : Color(hex: 0xE6E6DC))
                        .frame(height: 6)
                }
            }
            .accessibilityHidden(true)
            .padding(.top, 12).padding(.bottom, 9)

            row("Read today’s verse", id: "read", done: today.read, action: markRead)
            row("Take a moment to pray", id: "pray", done: today.prayed, action: pray)
            row("Reflect on your day", id: "reflect", done: today.reflected, action: reflect)

            if today.complete {
                Label("You made time for all three today. Carry that peace with you.",
                      systemImage: "leaf.fill")
                    .font(.subheadline)
                    .foregroundStyle(Color.ribbonSage)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: 0xE8EEE5), in: .rect(cornerRadius: 14))
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("journey.complete")
                    .transition(.opacity)
            }
            Divider().padding(.vertical, 12)
            Text("Last 7 days")
                .font(.caption.weight(.semibold)).foregroundStyle(Color.ribbonMuted)
                .padding(.bottom, 9)
            HStack(spacing: 0) {
                ForEach(journey.week) { day in
                    stamp(day)
                }
            }
        }
        .padding(18)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.ribbonLine.opacity(0.7))
                .allowsHitTesting(false)
        }
        .animation(motion.gentle, value: today.count)
        .sensoryFeedback(.success, trigger: today) { before, after in
            before.id == after.id && !before.complete && after.complete
        }
    }

    private func row(_ title: String, id: String, done: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(done ? Color.ribbonSage : Color.ribbonMuted)
                    .contentTransition(.opacity)
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !done {
                    if id == "read" {
                        Text("Mark read")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.ribbonRed)
                            .padding(.horizontal, 9).padding(.vertical, 6)
                            .background(Color.ribbonCream, in: Capsule())
                    } else {
                        RibbonIcon("next", size: 15).foregroundStyle(Color.ribbonRed)
                    }
                }
            }
            .foregroundStyle(done ? Color.ribbonSage : Color.ribbonInk)
            .frame(minHeight: 46)
            .contentShape(.rect)
        }
        .disabled(done)
        .accessibilityLabel(id == "read" && !done ? "Mark today’s verse as read" : title)
        .accessibilityValue(done ? "Complete" : "Not completed")
        .accessibilityIdentifier("journey." + id)
    }

    private func stamp(_ day: DailyJourney.Day) -> some View {
        let current = day.id == today.id
        return VStack(spacing: 6) {
            Text(day.id, format: .dateTime.weekday(.narrow))
                .font(.caption.weight(current ? .bold : .regular))
                .foregroundStyle(current ? Color.ribbonRed : Color.ribbonMuted)
            ZStack {
                Circle().stroke(Color.ribbonLine, lineWidth: 2)
                Circle()
                    .trim(from: 0, to: CGFloat(day.count) / 3)
                    .stroke(Color.ribbonSage, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                if day.complete {
                    Circle().fill(Color.ribbonSage)
                    Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(.white)
                } else {
                    Text(day.id, format: .dateTime.day())
                        .font(.caption.weight(current ? .bold : .regular))
                        .foregroundStyle(current ? Color.ribbonRed : Color.ribbonMuted)
                        .lineLimit(1).minimumScaleFactor(0.5)
                }
            }
            .frame(maxWidth: 29).aspectRatio(1, contentMode: .fit)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(day.id.formatted(.dateTime.weekday(.wide).month().day()))
        .accessibilityValue("\(day.count) of 3 complete")
    }
}
