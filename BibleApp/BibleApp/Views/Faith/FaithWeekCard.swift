import SwiftUI

struct FaithWeekCard: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.dynamicTypeSize) private var typeSize
    let state: UserState
    let today: Date
    let openCalendar: (Date) -> Void

    var body: some View {
        let active = Set(state.activeDays.map { calendar.startOfDay(for: $0) })
        let week = (-6...0).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        VStack(spacing: 0) {
            typeSize.ribbonRow() {
                Text("This week")
                    .font(.ribbonSerif(19.2, weight: .semibold))
                    .tracking(-0.55)
                    .accessibilityAddTraits(.isHeader)
                if !typeSize.ribbonStacked { Spacer() }
                Button { openCalendar(today) } label: {
                    HStack(spacing: 5) {
                        Text("Calendar")
                        RibbonIcon("next", size: 14)
                    }
                    .foregroundStyle(Color.ribbonRed)
                    .font(.subheadline.weight(.semibold))
                    .frame(minWidth: 45, minHeight: 45).contentShape(.rect)
                }
            }
            .padding(.horizontal, 5)
            typeSize.ribbonRow(spacing: 0) {
                ForEach(week, id: \.self) { date in
                    Button { openCalendar(date) } label: {
                        FaithDayStamp(date: date, today: today, active: active.contains(date),
                                      mood: state.mood(on: date), showWeekday: true)
                    }
                }
            }
            .frame(minHeight: 85)
        }
        .padding(.horizontal, 9)
        .padding(.top, 8)
        .padding(.bottom, 16)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 20))
        .shadow(color: Color.ribbonInk.opacity(0.08), radius: 9, y: 7)
    }
}
