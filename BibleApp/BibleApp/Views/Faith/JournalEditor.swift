import SwiftUI
import SwiftData

struct JournalEditor: View {
    let entry: JournalEntry
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var confirmDiscard = false
    @State private var confirmDelete = false
    @State private var saveFailed = false
    @FocusState private var writing: Bool

    init(entry: JournalEntry) {
        self.entry = entry
        _text = State(initialValue: entry.response)
    }

    private var existing: Bool { entry.modelContext != nil }
    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var changed: Bool { trimmed != entry.response }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text(entry.createdAt, format: .dateTime.month(.wide).day().year())
                        Spacer()
                        if let mood = entry.mood { Text(mood) }
                    }
                    .font(.subheadline.weight(.medium)).foregroundStyle(Color.ribbonMuted)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(entry.passage).font(.ribbonSerif(18)).lineSpacing(2)
                        Text(entry.reference).font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ribbonRed)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color.ribbonPaper, in: .rect(cornerRadius: 16))
                    Text(entry.prompt)
                        .font(.ribbonSerif(22, weight: .semibold)).tracking(-0.5)
                        .foregroundStyle(Color.ribbonSage)
                    TextField("Write your thoughts here…", text: $text, axis: .vertical)
                        .lineLimit(5...)
                        .font(.body).lineSpacing(4)
                        .focused($writing)
                        .padding(16)
                        .background(Color.ribbonPaper, in: .rect(cornerRadius: 16))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(writing ? Color.ribbonSage : Color.ribbonLine)
                                .allowsHitTesting(false)
                        }
                        .accessibilityLabel("Your reflection")
                        .accessibilityIdentifier("journal.text")
                    if existing {
                        Button("Delete entry", systemImage: "trash", role: .destructive) {
                            confirmDelete = true
                        }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("journal.delete")
                    }
                }
                .padding(21)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.ribbonCream)
            .navigationTitle(existing ? "Journal entry" : "Daily reflection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(changed ? "Cancel" : "Close") {
                        if changed { confirmDiscard = true } else { dismiss() }
                    }
                    .accessibilityIdentifier("journal.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .foregroundStyle(trimmed.isEmpty || !changed ? Color.secondary : Color.ribbonRed)
                        .disabled(trimmed.isEmpty || !changed)
                        .accessibilityIdentifier("journal.save")
                }
            }
            .alert("Discard changes?", isPresented: $confirmDiscard) {
                Button("Keep writing", role: .cancel) {}
                Button("Discard", role: .destructive) { dismiss() }
            }
            .alert("Delete this entry?", isPresented: $confirmDelete) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive, action: remove)
            } message: {
                Text("Your reflection will be permanently deleted.")
            }
            .alert("Couldn’t update your journal", isPresented: $saveFailed) {
                Button("OK") {}
            } message: {
                Text("Please try again before closing this page.")
            }
        }
        .foregroundStyle(Color.ribbonInk)
        .tint(.ribbonRed)
        .interactiveDismissDisabled(changed)
    }

    private func save() {
        let previous = entry.response
        let isNew = !existing
        entry.response = trimmed
        if isNew { context.insert(entry) }
        do {
            try context.save()
            dismiss()
        } catch {
            if isNew { context.delete(entry) }
            entry.response = previous
            saveFailed = true
        }
    }

    private func remove() {
        context.delete(entry)
        do {
            try context.save()
            dismiss()
        } catch {
            context.insert(entry)
            saveFailed = true
        }
    }
}
