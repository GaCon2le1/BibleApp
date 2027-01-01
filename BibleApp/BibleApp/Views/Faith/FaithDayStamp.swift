import SwiftUI

struct FaithDayStamp: View {
    @Environment(\.ribbonMotion) private var motion
    @State private var stamped = false
    @Environment(\.dynamicTypeSize) private var typeSize
    let date: Date
    let today: Date
    let active: Bool
    let mood: RibbonMood?
    var showWeekday = false
    var selected = false

    private var isToday: Bool { date == today }
    private var accent: Color { isToday ? .ribbonRed : .ribbonInk }

    private var stampScale: CGFloat {
        guard motion.isFull else { return 1 }
        guard stamped else { return 0.88 }
        return selected ? 1.04 : 1
    }

    var body: some View {
        if typeSize.ribbonStacked {
            VStack(alignment: .leading, spacing: 4) {
                Text(date, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                    .font(.headline)
                Text(mood?.name ?? (active ? "Active" : "No check-in"))
                    .font(.subheadline)
                    .foregroundStyle(Color.ribbonMuted)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .padding(8)
            .foregroundStyle(isToday ? Color.ribbonRed : Color.ribbonInk)
            .contentShape(.rect)
            .accessibilityElement(children: .combine)
        } else {
            stamp
        }
    }

    private var stamp: some View {
        VStack(spacing: 4) {
            if showWeekday {
                Text(date, format: .dateTime.weekday(.abbreviated))
                    .font(.caption.weight(isToday ? .bold : .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .frame(minHeight: 18)
            }
            ZStack {
                if date <= today {
                    if let mood {
                        Image("Mood" + mood.name)
                            .resizable()
                            .scaledToFit()
                            .contentTransition(.opacity)
                            .animation(motion.fade, value: mood.name)
                            .scaleEffect(stampScale)
                            .opacity(stamped || motion == .off ? 1 : 0.65)
                            .animation(motion.spring, value: selected)
                            .onAppear {
                                guard !stamped else { return }
                                withAnimation(motion.spring) { stamped = true }
                            }
                    } else if active {
                        Circle().fill(Color(hex: 0xD4E3D6))
                        RibbonIcon("check", size: 18)
                            .foregroundStyle(Color.ribbonSage)
                    } else {
                        Circle()
                            .fill(Color.ribbonCream)
                            .stroke(Color(hex: 0xBEAF9D), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            .padding(4)
                    }
                }
                if isToday {
                    Circle().stroke(Color.ribbonRed, lineWidth: 1.5)
                }
            }
            .frame(maxWidth: 40, maxHeight: 40)
            .aspectRatio(1, contentMode: .fit)
            .animation(motion.fade, value: active)
            Text(date, format: .dateTime.day())
                .font(.subheadline.weight(isToday || showWeekday ? .semibold : .regular))
                .frame(minHeight: 20)
        }
        .frame(maxWidth: .infinity)
        .foregroundStyle(accent)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityValue(mood?.name ?? (active ? "Active" : "No check-in"))
    }
}
