import SwiftUI

/// The check-in card at the top of Today: "How are you today?" with the
/// streak, a row of mood bubbles, and the moodboard, this week's seven days
/// each showing the mood picked that day (a check when none was).
///
/// Picking a mood flies its icon down into today's slot, which pops, and
/// only then reports the pick, so the verse below changes as the icon lands.
struct CheckInCard: View {
    let streak: Int
    let activeDays: Set<Date>
    let moods: [Date: Mood]
    let selected: Mood?
    let bubbleMoods: [Mood]
    /// How much of today's ring is drawn while today is still open, 0...1.
    var todayRing: Double = 1
    let onSelect: (Mood?) -> Void
    let onMore: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var flight
    @State private var flyingMood: Mood?
    @State private var hasLanded = false
    @State private var pendingMood: Mood?
    @State private var landings = 0

    @ScaledMetric(relativeTo: .footnote) private var dot: CGFloat = 30

    private var calendar: Calendar { .current }

    private var week: [Date] {
        let today = calendar.startOfDay(for: .now)
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: today) else { return [today] }
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
    }

    private var shownMood: Mood? { pendingMood ?? selected }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, Spacing.m)

            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: Spacing.sm) {
                    ForEach(bubbleMoods) { item in
                        MoodBubble(title: item.title, symbol: item.symbol, face: item.face,
                                   isOn: shownMood == item, flight: flight) {
                            pick(item)
                        }
                    }
                    MoodBubble(title: "More", symbol: "square.grid.2x2", isOn: false, isOutlined: true, action: onMore)
                }
                .padding(.horizontal, Spacing.m)
                .padding(.vertical, Spacing.xs)
            }
            .scrollIndicators(.hidden)
            .padding(.top, Spacing.sm)

            Text("Moodboard")
                .font(.caption2.weight(.semibold))
                .kerning(0.9)
                .textCase(.uppercase)
                .foregroundStyle(Color.theme.textSecondary)
                .padding(.horizontal, Spacing.m)
                .padding(.top, Spacing.m + 2)

            HStack(spacing: 0) {
                ForEach(week, id: \.self) { day in
                    dayCell(day)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.top, Spacing.s)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(moodboardLabel)
        }
        .padding(.top, Spacing.m)
        .padding(.bottom, Spacing.m + 2)
        .background(Color.theme.surface.opacity(0.72),
                    in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay {
            if let flyingMood {
                flyer(flyingMood)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Text("How are you today?")
                .font(.system(.title3, design: .serif).weight(.semibold))
                .foregroundStyle(Color.theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Spacing.s)
            HStack(spacing: Spacing.xs) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(streak > 0 ? Color.orange : Color.theme.textSecondary)
                    .symbolEffect(.bounce, value: streak)
                Text(streak == 0 ? "Start your streak" : "\(streak)-day streak")
                    .contentTransition(.numericText(value: Double(streak)))
                    .foregroundStyle(Color.theme.textPrimary)
            }
            .font(.footnote.weight(.semibold))
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private func dayCell(_ day: Date) -> some View {
        let isToday = calendar.isDateInToday(day)
        let isActive = activeDays.contains(day)
        let isFuture = day > calendar.startOfDay(for: .now)

        VStack(spacing: Spacing.xs) {
            Text(day, format: .dateTime.weekday(.narrow))
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isToday ? Color.theme.accent : Color.theme.textSecondary)

            ZStack {
                if isActive, let mood = moods[day] {
                    Image(mood.face)
                        .resizable()
                        .scaledToFit()
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                        .id(mood)
                } else if isActive {
                    Circle().fill(Color.theme.accent)
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.theme.onAccent)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                } else if isToday {
                    Circle().stroke(Color.theme.accent.opacity(0.18), lineWidth: 2)
                    Circle()
                        .trim(from: 0, to: todayRing)
                        .stroke(Color.theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    dayNumber(day, color: Color.theme.accent)
                } else {
                    Circle().fill(Color.theme.surfaceSecondary.opacity(isFuture ? 0.8 : 0.5))
                    dayNumber(day, color: Color.theme.textSecondary.opacity(isFuture ? 1 : 0.7))
                }
            }
            .frame(width: dot, height: dot)
            .modifier(TodayLanding(isToday: isToday, trigger: landings))
            .modifier(FlightSource(id: isToday ? "today" : "day-\(day.timeIntervalSince1970)", namespace: flight))
        }
    }

    private func dayNumber(_ day: Date, color: Color) -> some View {
        Text(day, format: .dateTime.day())
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(color)
    }

    private func flyer(_ mood: Mood) -> some View {
        Image(mood.face)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .shadow(color: Color.theme.cardShadow.opacity(0.18), radius: 7, y: 6)
            .matchedGeometryEffect(id: hasLanded ? "today" : "bubble-\(mood.title)",
                                   in: flight, properties: .frame, isSource: false)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func pick(_ mood: Mood) {
        guard flyingMood == nil else { return }
        guard mood != selected, !reduceMotion else {
            onSelect(mood == selected ? nil : mood)
            return
        }
        pendingMood = mood
        hasLanded = false
        flyingMood = mood
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(.timingCurve(0.45, 0, 0.2, 1, duration: 0.55)) { hasLanded = true }
            try? await Task.sleep(for: .milliseconds(550))
            onSelect(mood)
            flyingMood = nil
            pendingMood = nil
            landings += 1
        }
    }

    private var moodboardLabel: String {
        let parts = week.map { day -> String in
            let name = day.formatted(.dateTime.weekday(.wide))
            if activeDays.contains(day) {
                return "\(name): \(moods[day]?.title ?? "read")"
            }
            return "\(name): \(day > calendar.startOfDay(for: .now) ? "upcoming" : "not read")"
        }
        return "Moodboard. " + parts.joined(separator: ", ")
    }
}

/// Today's slot pops and sends out a ring each time an icon lands in it.
private struct TodayLanding: ViewModifier {
    let isToday: Bool
    let trigger: Int

    private struct Ripple {
        var scale = 1.0
        var opacity = 0.0
    }

    func body(content: Content) -> some View {
        if isToday {
            content
                .keyframeAnimator(initialValue: 1.0, trigger: trigger) { view, scale in
                    view.scaleEffect(scale)
                } keyframes: { _ in
                    SpringKeyframe(1.22, duration: 0.15)
                    SpringKeyframe(0.94, duration: 0.12)
                    SpringKeyframe(1.0, duration: 0.2)
                }
                .background {
                    Circle()
                        .stroke(Color.theme.accent, lineWidth: 2)
                        .keyframeAnimator(initialValue: Ripple(), trigger: trigger) { view, ripple in
                            view.scaleEffect(ripple.scale).opacity(ripple.opacity)
                        } keyframes: { _ in
                            KeyframeTrack(\.scale) {
                                LinearKeyframe(1.0, duration: 0.01)
                                CubicKeyframe(1.9, duration: 0.6)
                            }
                            KeyframeTrack(\.opacity) {
                                LinearKeyframe(0.8, duration: 0.01)
                                CubicKeyframe(0, duration: 0.6)
                            }
                        }
                }
        } else {
            content
        }
    }
}
