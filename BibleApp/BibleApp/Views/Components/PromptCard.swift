import SwiftUI

/// A one-time suggestion, such as adding the widget, that the user can dismiss.
struct PromptCard: View {
    let title: String
    let message: String
    let actionTitle: String
    let action: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .top, spacing: Spacing.s) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(Color.theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.theme.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .padding(.top, -Spacing.sm)
                .padding(.trailing, -Spacing.sm)
                .accessibilityLabel("Dismiss")
            }
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(actionTitle, action: action)
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Color.theme.accent)
                .padding(.top, Spacing.s)
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.theme.accentSoft,
                    in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }
}
