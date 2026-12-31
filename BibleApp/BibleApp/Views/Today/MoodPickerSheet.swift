import SwiftUI

/// All twelve moods, opened from "More" in the check-in card. Two columns of
/// tiles, each with an icon, the mood and a few words on what it means; the
/// sheet is sized to fit them so nothing needs scrolling.
struct MoodPickerSheet: View {
    let selected: Mood?
    let onPick: (Mood) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var contentHeight: CGFloat = 560

    private let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.s, alignment: .top), count: 2)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.ml) {
                header
                LazyVGrid(columns: columns, spacing: Spacing.s) {
                    ForEach(Mood.allCases) { mood in
                        MoodTile(mood: mood, isOn: mood == selected) { onPick(mood) }
                    }
                }
            }
            .padding(.horizontal, Spacing.ml)
            .padding(.top, Spacing.l)
            .padding(.bottom, Spacing.l)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .background { AppBackground(style: .dawn) }
        .presentationDetents([.height(contentHeight), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Radius.hero)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("How are you today?")
                    .font(.system(.title2, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.theme.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Pick a feeling and we'll find a verse for it")
                    .font(.subheadline)
                    .foregroundStyle(Color.theme.textSecondary)
            }
            Spacer(minLength: Spacing.s)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.theme.textPrimary)
                    .chromeGlassCircle()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
    }
}

/// One mood in the "More" sheet: icon on the left, name and hint on the right.
private struct MoodTile: View {
    let mood: Mood
    let isOn: Bool
    let action: () -> Void

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 34

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.sm - 2) {
                Image(mood.face)
                    .resizable()
                    .scaledToFit()
                    .frame(width: iconSize, height: iconSize)
                    .scaleEffect(isOn ? 1.08 : 1)
                    .animation(.snappy(duration: 0.2), value: isOn)

                VStack(alignment: .leading, spacing: 1) {
                    Text(mood.title)
                        .font(.system(.body, design: .serif).weight(.semibold))
                        .foregroundStyle(isOn ? Color.theme.onAccent : Color.theme.textPrimary)
                    Text(mood.hint)
                        .font(.caption)
                        .foregroundStyle(isOn ? Color.theme.onAccent.opacity(0.8) : Color.theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.sm - 2)
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            .background(isOn ? Color.theme.accent : Color.theme.surface.opacity(0.92),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(mood.title), \(mood.hint)")
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}
