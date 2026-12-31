import BibleFeedKit
import SwiftUI

private extension ListeningRoutine {
    var clock: Date {
        Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    }
    var frequency: String {
        if days.count == 7 { return "Every day" }
        if days == Set(2...6) { return "Weekdays" }
        if days == [1,7] { return "Weekends" }
        return [2,3,4,5,6,7,1].filter(days.contains).map { Calendar.current.shortWeekdaySymbols[$0-1] }.joined(separator: ", ")
    }
}

struct ListeningRoutineView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var edit: ListeningRoutine?
    @State private var preview: ListeningRoutine?
    private let reminders = ListeningReminders.shared
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Choose when to listen. Tap a reminder to open its collection.")
                        .font(.subheadline).foregroundStyle(Color.prayerIvory.opacity(0.8))
                    if reminders.denied { NotificationSettingsLink() }
                    if let error = reminders.error { Text(error).foregroundStyle(Color.prayerGold) }
                    ForEach(reminders.routines) { row in card(row) }
                    Button {
                        reminders.error = nil
                        edit = ListeningRoutine(name: "", hour: 7, minute: 0, collectionID: "blessings", enabled: true)
                    } label: {
                        Label("Add routine", systemImage: "plus").font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 52).background(.white.opacity(0.09), in: Capsule())
                    }.accessibilityIdentifier("routine.add")
                }.padding(20).frame(maxWidth: 580).disabled(reminders.busy)
            }
            .background(Color.prayerBlue)
            .navigationTitle("My Listening Routine").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("routines.done") }
        }
        .buttonStyle(.plain).environment(\.colorScheme, .dark).preferredColorScheme(.dark).tint(Color.prayerGold).foregroundStyle(Color.prayerIvory)
        .task(id: phase) { if phase == .active { await reminders.refresh() } }
        .sheet(item: $edit) { item in
            RoutineEditor(item: item, original: reminders.routines.contains { $0.id == item.id })
        }
        .fullScreenCover(item: $preview) { row in
            ReminderPreview(item: row)
        }
    }

    private func card(_ row: ListeningRoutine) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(row.clock.formatted(date: .omitted, time: .shortened), systemImage: row.hour < 12 ? "sunrise" : row.hour >= 18 ? "moon.stars" : "sun.max")
                    .font(.subheadline.bold()).foregroundStyle(Color.prayerGold)
                Spacer()
                Toggle(row.name, isOn: Binding(get: { row.enabled }, set: { enabled in
                    var updated = row
                    updated.enabled = enabled
                    Task { _ = await reminders.save(updated) }
                }))
                .labelsHidden().accessibilityIdentifier("routine.toggle." + row.name)
            }
            Text(row.name).font(.ribbonSerif(20, weight: .semibold))
            if let group = AudioCollection.find(row.collectionID) {
                Text(row.frequency + " · " + group.title).font(.subheadline).foregroundStyle(Color.prayerIvory.opacity(0.8))
            }
            Divider()
            HStack {
                Button("Edit") { reminders.error = nil; edit = row }
                    .accessibilityIdentifier("routine.edit." + row.name)
                Spacer()
                Button("Preview reminder", systemImage: "bell") { preview = row }
                    .accessibilityIdentifier("routine.preview." + row.name)
            }.frame(minHeight: 40).font(.subheadline.weight(.semibold)).foregroundStyle(Color.prayerGold)
        }
        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 6)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 22))
    }
}

private struct NotificationSettingsLink: View {
    var body: some View {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            Link("Notifications are off · Open Settings", destination: url).font(.subheadline.bold())
        }
    }
}

private struct RoutineEditor: View {
    @State var item: ListeningRoutine
    let original: Bool
    @State private var deleting = false
    @Environment(\.dismiss) private var dismiss
    private let store = ListeningReminders.shared

    var body: some View {
        NavigationStack {
            Form {
                Section("Routine name") {
                    TextField("Morning prayer", text: $item.name).accessibilityIdentifier("routine.name")
                    DatePicker("Time", selection: Binding(get: { item.clock }, set: { time in
                        item.hour = Calendar.current.component(.hour, from: time)
                        item.minute = Calendar.current.component(.minute, from: time)
                    }), displayedComponents: .hourAndMinute)
                }
                Section("Repeat · " + item.frequency) {
                    HStack(spacing: 3) {
                        ForEach([2,3,4,5,6,7,1], id: \.self) { day in
                            let chosen = item.days.contains(day)
                            Button {
                                if chosen { item.days.remove(day) } else { item.days.insert(day) }
                            } label: {
                                Text(Calendar.current.veryShortWeekdaySymbols[day - 1]).font(.subheadline.bold())
                                    .frame(maxWidth: .infinity, minHeight: 40)
                                    .foregroundStyle(chosen ? Color.prayerBlue : .prayerIvory)
                                    .background(chosen ? Color.prayerGold : .white.opacity(0.12), in: Capsule())
                            }.buttonStyle(.plain).accessibilityAddTraits(chosen ? .isSelected : [])
                                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                                .accessibilityIdentifier("routine.day.\(day)")
                        }
                    }
                }
                Section {
                    Picker("Listen to", selection: $item.collectionID) {
                        ForEach(AudioCollection.routineChoices) { collection in Text(collection.title).tag(collection.id) }
                    }.accessibilityIdentifier("routine.collection")
                    Toggle("Enable reminder", isOn: $item.enabled).accessibilityIdentifier("routine.enabled")
                } footer: {
                    Text("Only enabled routines schedule local notifications. Playback starts when you tap the notification.")
                }
                if store.denied { NotificationSettingsLink() }
                if let error = store.error { Text(error).foregroundStyle(Color.prayerGold) }
                if original {
                    Button("Delete routine", role: .destructive) { deleting = true }
                        .foregroundStyle(Color.red).accessibilityIdentifier("routine.delete")
                }
            }
            .foregroundStyle(Color.prayerIvory)
            .scrollContentBackground(.hidden).background(Color.prayerBlue)
            .navigationTitle(original ? "Edit routine" : "New routine").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { store.error = nil; dismiss() }.foregroundStyle(Color.prayerIvory)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        item.name = String(item.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
                        if item.name.isEmpty { item.name = AudioCollection.find(item.collectionID)?.title ?? "Listen" }
                        commit()
                    }.foregroundStyle(Color.prayerGold).disabled(item.days.isEmpty).accessibilityIdentifier("routine.save")
                }
            }
            .disabled(store.busy)
            .confirmationDialog("Delete this routine?", isPresented: $deleting) {
                Button("Delete", role: .destructive) { commit(delete: true) }
            }
        }
        .foregroundStyle(Color.prayerIvory).buttonStyle(.automatic)
        .environment(\.colorScheme, .dark).preferredColorScheme(.dark)
        .tint(Color.prayerGold).interactiveDismissDisabled(store.busy)
    }

    private func commit(delete: Bool = false) {
        Task { if await store.save(item, delete: delete) { dismiss() } }
    }
}

private struct ReminderPreview: View {
    let item: ListeningRoutine
    @State private var playing = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 24) {
            Text("REMINDER PREVIEW").font(.caption.bold()).tracking(2)
            Text(item.clock, style: .time).font(.system(size: 68, weight: .semibold)).minimumScaleFactor(0.6)
            Spacer()
            if let collection = AudioCollection.find(item.collectionID) {
                Button { collection.start(); playing = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "book.fill").font(.title).foregroundStyle(Color.prayerGold)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Ribbon").bold()
                            Text(item.name)
                            Text(collection.title + " · Tap to listen").font(.subheadline)
                        }
                        Spacer()
                    }.padding(20).background(.ultraThinMaterial, in: .rect(cornerRadius: 24))
                }.accessibilityIdentifier("routine.listen")
            }
            Spacer()
            Button("Back to routine") { dismiss() }.buttonStyle(.bordered)
        }
        .foregroundStyle(Color.prayerIvory).preferredColorScheme(.dark)
        .padding(24).background { PrayerLandscape(scene: .night, dimmed: false, active: false).ignoresSafeArea() }
        .fullScreenCover(isPresented: $playing, onDismiss: { dismiss() }) { PlaylistScreen() }
    }
}
