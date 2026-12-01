import SwiftUI

struct MoodChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, Spacing.m)
                .frame(minHeight: 44)
                .foregroundStyle(isOn ? Color.theme.onAccent : Color.theme.textPrimary)
                .background(isOn ? Color.theme.accent : Color.theme.surface,
                            in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
