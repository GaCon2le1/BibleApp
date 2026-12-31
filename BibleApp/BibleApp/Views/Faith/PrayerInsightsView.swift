import SwiftUI
import BibleFeedKit

struct PrayerInsightsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    private let insights = PrayerInsights.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    let now = Date.now
                    let week = insights.history.week(ending: now, calendar: calendar)
                    let total = week.reduce(0) { $0 + $1.seconds }
                    let peak = max(1, week.map(\.seconds).max() ?? 0)
                    VStack(alignment: .leading, spacing: 18) {
                        Label("LAST 7 DAYS", systemImage: "headphones").font(.caption.bold()).tracking(1.1)
                        Text(duration(total)).font(.ribbonSerif(36, weight: .semibold))
                            .accessibilityIdentifier("insights.duration")
                        HStack(spacing: 8) {
                            ForEach(week.indices, id: \.self) { i in
                                let date = calendar.date(byAdding: .day, value: i - 6, to: now) ?? now
                                let seconds = week[i].seconds
                                VStack {
                                    Capsule().fill(Color.ribbonSage.opacity(0.08))
                                        .frame(width: 20, height: 96)
                                        .overlay(alignment: .bottom) {
                                            Capsule().fill(i == 6 ? Color.ribbonRed : .ribbonSage)
                                                .frame(height: seconds > 0 ? max(5, 96 * seconds / peak) : 0)
                                        }
                                    Text(date, format: .dateTime.weekday(.abbreviated)).font(.caption)
                                }
                                .frame(maxWidth: .infinity)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(date.formatted(.dateTime.weekday(.wide)))
                                .accessibilityValue(duration(seconds))
                            }
                        }
                        Divider()
                        LabeledContent("Days listening", value: "\(week.filter { $0.seconds >= 1 }.count) of 7")
                            .accessibilityIdentifier("insights.days")
                        LabeledContent("Prayers ended with Amen", value: "\(week.reduce(0) { $0 + $1.completed })")
                        if let topic = favorite(week) {
                            LabeledContent("Top theme", value: topic.rawValue.capitalized)
                        }
                        if let feeling = week.compactMap(\.feeling).last {
                            LabeledContent("Last check-in", value: feeling.rawValue)
                                .accessibilityIdentifier("insights.feeling")
                        }
                    }
                    .padding(20).background(Color.ribbonPaper, in: .rect(cornerRadius: 22))
                    Text("Only spoken prayer time counts. These insights stay on this device.")
                        .font(.footnote).foregroundStyle(Color.ribbonMuted)
                    NavigationLink { PrayerReminderView() } label: {
                        HStack {
                            Label("Prayer reminder", systemImage: "bell")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.padding(18).background(Color.ribbonPaper, in: .rect(cornerRadius: 18)).contentShape(.rect)
                    }
                    .accessibilityIdentifier("insights.reminder")
                }.padding(20).frame(maxWidth: 560)
            }
            .frame(maxWidth: .infinity)
            .background(Color.ribbonCream)
            .navigationTitle("Listening insights")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
        .foregroundStyle(Color.ribbonInk)
        .tint(.ribbonRed)
    }

    private func duration(_ seconds: Double) -> String {
        Duration.seconds(Int(seconds)).formatted(.units(allowed: [.hours, .minutes, .seconds],
                                                         width: .abbreviated, maximumUnitCount: 2))
    }

    private func favorite(_ week: [PrayerHistory.Day]) -> Topic? {
        var totals: [Topic: Double] = [:]
        for day in week {
            for (topic, seconds) in day.topics { totals[topic, default: 0] += seconds }
        }
        return totals.max { $0.value < $1.value }?.key
    }
}

struct PrayerReminderView: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var openURL
    @State private var date = Date.now
    @State private var loaded = false
    private let reminder = PrayerReminder.shared
    private var suggestion: Int? { PrayerInsights.shared.history.suggestedHour(at: .now) }

    var body: some View {
        Form {
            Section {
                if let time = reminder.time, !reminder.denied {
                    Label("Every day at \(time.formatted(date: .omitted, time: .shortened))", systemImage: "bell.fill")
                        .accessibilityIdentifier("reminder.enabled")
                } else {
                    Label("Reminders are off", systemImage: "bell.slash")
                }
                DatePicker("Remind me at", selection: $date, displayedComponents: .hourAndMinute)
                Button("Morning", systemImage: "sunrise") { setHour(7) }
                Button("Before bed", systemImage: "moon.stars") { setHour(21) }
                if let suggestion {
                    Button("Use my usual listening hour", systemImage: "clock") { setHour(suggestion) }
                }
            } footer: {
                Text(suggestion == nil ? "Listen at a similar time on two days this week to get a suggested hour." :
                     "Your suggestion uses the hour you listened on the most days this week.")
            }
            Section {
                if reminder.denied {
                    Button("Allow notifications in Settings") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                } else {
                    Button(reminder.time == nil ? "Enable daily reminder" : "Update time") {
                        Task { await reminder.schedule(date) }
                    }.accessibilityIdentifier("reminder.enable")
                }
                if reminder.time != nil {
                    Button("Turn off reminder", role: .destructive) { reminder.disable() }
                        .accessibilityIdentifier("reminder.disable")
                }
                if let error = reminder.error { Text(error).foregroundStyle(.red) }
            } footer: {
                Text("A private daily invitation. Tap it to open Today. Audio starts when you press play.")
            }
        }
        .disabled(!loaded || reminder.busy)
        .scrollContentBackground(.hidden)
        .background(Color.ribbonCream)
        .navigationTitle("Prayer reminder")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: phase) {
            guard phase == .active else { return }
            await reminder.refresh()
            if !loaded {
                if let time = reminder.time { date = time } else { setHour(suggestion ?? 7) }
                loaded = true
            }
        }
    }

    private func setHour(_ hour: Int) {
        date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? date
    }
}
