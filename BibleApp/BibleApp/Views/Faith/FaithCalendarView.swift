import SwiftUI
import BibleFeedKit

struct FaithCalendarView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.dismiss) private var dismiss
    @Environment(ScriptureStore.self) private var library
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: UserState
    let openReader: (String) -> Void
    @State private var selection: Date

    init(state: UserState, date: Date, openReader: @escaping (String) -> Void) {
        self.state = state
        self.openReader = openReader
        _selection = State(initialValue: date)
    }

    private var today: Date { calendar.startOfDay(for: .now) }

    private var monthStart: Date {
        calendar.dateInterval(of: .month, for: selection)?.start ?? selection
    }

    private var dates: [Date] {
        let days = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 0
        return (0..<days).compactMap { calendar.date(byAdding: .day, value: $0, to: monthStart) }
    }

    private var title: String {
        selection.formatted(.dateTime.month(.wide).year())
    }

    private func changeMonth(by offset: Int) {
        guard let date = calendar.date(byAdding: .month, value: offset, to: monthStart) else { return }
        selection = calendar.isDate(date, equalTo: today, toGranularity: .month) ? today : date
    }

    var body: some View {
        let active = Set(state.activeDays.map { calendar.startOfDay(for: $0) })
        let days = dates
        let count = days.filter { active.contains($0) }.count
        FaithSheet(title: title) {
            VStack(spacing: 9) {
                HStack {
                    monthButton("Previous month", icon: "back", offset: -1)
                    Text("\(state.streak)-day streak · ^[\(count) day](inflect: true) active")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.ribbonRed)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .contentTransition(motion.isFull ? .numericText() : .opacity)
                        .animation(motion.gentle, value: count)
                        .animation(motion.gentle, value: state.streak)
                    monthButton("Next month", icon: "next", offset: 1)
                        .disabled(calendar.isDate(selection, equalTo: today, toGranularity: .month))
                }
                if typeSize.ribbonStacked { selectedDay(active: active.contains(selection)) }
                grid(days: days, active: active)
                if !typeSize.ribbonStacked { selectedDay(active: active.contains(selection)) }
                Button { dismiss() } label: {
                    HStack {
                        Text("Done")
                        RibbonIcon("check", size: 18)
                    }
                }
                .buttonStyle(RibbonActionStyle())
            }
        }
    }

    private func selectedDay(active: Bool) -> some View {
        let mood = state.mood(on: selection)
        let status = mood?.name ?? (active ? "Active" : "No check-in")
        return typeSize.ribbonRow() {
            Text("\(selection.formatted(.dateTime.month().day())) · \(status)")
                .font(.subheadline)
                .foregroundStyle(Color.ribbonMuted)
                .contentTransition(.opacity)
                .animation(motion.fade, value: selection)
            // Older check-ins only stored a mood.
            if let mood, let id = state.recordedVerse(on: selection) ?? mood.verseIDs.first,
               let verse = library.verse(id, translation: state.preferredTranslation) {
                Spacer()
                Button { openReader(id) } label: {
                    HStack(spacing: 4) {
                        Text("Read \(verse.reference)")
                        RibbonIcon("next", size: 14)
                    }
                    .foregroundStyle(Color.ribbonRed)
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                }
            }
        }
    }

    private func grid(days: [Date], active: Set<Date>) -> some View {
        let start = calendar.firstWeekday - 1
        let blanks = (calendar.component(.weekday, from: monthStart) - 1 - start + 7) % 7
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: typeSize.ribbonStacked ? 1 : 7), spacing: 6) {
            if !typeSize.ribbonStacked {
                ForEach(0..<7, id: \.self) { i in
                    Text(symbols[(start + i) % 7])
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.ribbonMuted)
                        .accessibilityHidden(true)
                }
                ForEach(0..<blanks, id: \.self) { _ in
                    Color.clear.accessibilityHidden(true)
                }
            }
            ForEach(days, id: \.self) { date in
                Button { selection = date } label: {
                    FaithDayStamp(date: date, today: today, active: active.contains(date),
                                  mood: state.mood(on: date), selected: selection == date)
                        .background {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.ribbonRed.opacity(selection == date ? 0.09 : 0))
                                .animation(motion.fade, value: selection == date)
                        }
                }
                .disabled(date > today)
                .accessibilityAddTraits(date == selection ? .isSelected : [])
            }
        }
        .padding(.vertical, 15)
        .padding(.horizontal, 10)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
    }

    private func monthButton(_ label: String, icon: String, offset: Int) -> some View {
        Button { changeMonth(by: offset) } label: {
            RibbonIcon(icon, size: 18)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel(label)
    }
}
