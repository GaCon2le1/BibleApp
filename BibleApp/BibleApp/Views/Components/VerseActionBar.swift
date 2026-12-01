import SwiftUI

/// Save · Share · Context under a verse. Every control is at least 44pt tall.
struct VerseActionBar: View {
    let isSaved: Bool
    let shareText: String
    let onSave: () -> Void
    let onContext: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onSave) {
                Label(isSaved ? "Saved" : "Save",
                      systemImage: isSaved ? "bookmark.fill" : "bookmark")
                    .symbolEffect(.bounce, value: isSaved)
                    .foregroundStyle(isSaved ? Color.theme.accent : Color.theme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(isSaved ? "Remove from saved" : "Save verse")
            .sensoryFeedback(.success, trigger: isSaved) { _, new in new }

            ShareLink(item: shareText) {
                Label("Share", systemImage: "square.and.arrow.up")
                    .foregroundStyle(Color.theme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }

            Button(action: onContext) {
                Label("Context", systemImage: "text.book.closed")
                    .foregroundStyle(Color.theme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("About this verse")
        }
        .font(.subheadline.weight(.semibold))
        .labelStyle(.titleAndIcon)
        .buttonStyle(.plain)
    }
}
