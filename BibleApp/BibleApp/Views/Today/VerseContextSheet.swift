import SwiftUI

/// The verse with its short background note, opened from Context on Today.
struct VerseContextSheet: View {
    let reference: String
    let text: String
    let translation: String
    let context: String
    /// Opens the verse's chapter in the Bible tab.
    var onReadChapter: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    Text(text)
                        .font(.verseHero)
                        .lineSpacing(4)
                        .foregroundStyle(Color.theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(reference) · \(translation)")
                        .font(.reference)
                        .foregroundStyle(Color.theme.textSecondary)

                    if !context.isEmpty {
                        VStack(alignment: .leading, spacing: Spacing.s) {
                            Text("About this verse")
                                .font(.sectionTitle)
                                .foregroundStyle(Color.theme.textPrimary)
                                .accessibilityAddTraits(.isHeader)
                            Text(context)
                                .font(.body)
                                .lineSpacing(3)
                                .foregroundStyle(Color.theme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(Spacing.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.theme.surface,
                                    in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                        .padding(.top, Spacing.s)
                    }

                    if let onReadChapter {
                        Button {
                            dismiss()
                            onReadChapter()
                        } label: {
                            Label("Read the whole chapter", systemImage: "book.pages")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .foregroundStyle(Color.theme.accent)
                                .background(Color.theme.accentSoft, in: Capsule())
                        }
                        .buttonStyle(PressableStyle())
                        .padding(.top, Spacing.s)
                    }
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.vertical, Spacing.s)
            }
            .background(Color.theme.background.ignoresSafeArea())
            .navigationTitle(reference)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color.theme.background)
    }
}
