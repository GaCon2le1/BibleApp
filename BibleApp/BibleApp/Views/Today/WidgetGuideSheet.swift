import SwiftUI

/// Steps for adding the Lock Screen widget. iOS has no API to add it for the
/// user, so the sheet only shows how.
struct WidgetGuideSheet: View {
    let reference: String
    let text: String

    @Environment(\.dismiss) private var dismiss

    private let steps = [
        "Touch and hold your Lock Screen, then tap Customize",
        "Tap Lock Screen, then the area under the clock",
        "Choose Bible from the list and tap the verse widget"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    preview
                    VStack(alignment: .leading, spacing: Spacing.m) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                                Text("\(index + 1)")
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.theme.textPrimary)
                                    .frame(width: 28, height: 28)
                                    .background(Color.theme.accentSoft, in: Circle())
                                Text(step)
                                    .font(.body)
                                    .foregroundStyle(Color.theme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    PrimaryButton(title: "Got it") { dismiss() }
                }
                .padding(.horizontal, Spacing.ml)
                .padding(.vertical, Spacing.s)
            }
            .background(Color.theme.background.ignoresSafeArea())
            .navigationTitle("Add to Lock Screen")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationBackground(Color.theme.background)
    }

    /// A stand-in Lock Screen with the rectangular widget under the clock.
    private var preview: some View {
        VStack(spacing: Spacing.s) {
            Text(Date.now, format: .dateTime.hour().minute())
                .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                .foregroundStyle(.white)
            VStack(alignment: .leading, spacing: 2) {
                Text(text.isEmpty ? "Today's verse" : text)
                    .font(.system(.footnote, design: .serif))
                    .lineLimit(2)
                Text(reference)
                    .font(.caption2.weight(.semibold))
                    .opacity(0.8)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Spacing.sm)
            .background(.white.opacity(0.16), in: RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
        }
        .padding(Spacing.ml)
        .frame(maxWidth: .infinity)
        .background(Color.black.opacity(0.85),
                    in: RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
        .accessibilityHidden(true)
    }
}
