import SwiftUI

/// All twelve moods, opened from "More" on Today.
struct MoodPickerSheet: View {
    let selected: Mood?
    let onPick: (Mood) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                FlowLayout(spacing: Spacing.s) {
                    ForEach(Mood.allCases) { mood in
                        MoodChip(title: mood.title, isOn: mood == selected) {
                            onPick(mood)
                        }
                    }
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.top, Spacing.s)
            }
            .background(Color.theme.background.ignoresSafeArea())
            .navigationTitle("How are you today?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color.theme.background)
    }
}
