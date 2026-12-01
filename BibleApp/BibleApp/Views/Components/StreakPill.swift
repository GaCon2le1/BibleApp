import SwiftUI

struct StreakPill: View {
    let days: Int

    var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "flame.fill")
                .foregroundStyle(days > 0 ? Color.orange : Color.theme.textSecondary)
            Text("\(days)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Color.theme.textPrimary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(days == 1 ? "1 day streak" : "\(days) day streak")
    }
}
