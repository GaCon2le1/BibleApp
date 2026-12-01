import SwiftUI

/// The large verse card at the top of Today. Shows a skeleton while the verse
/// text loads.
struct VerseHeroCard: View {
    let eyebrow: String
    let text: String?
    let reference: String
    let translation: String
    let isSaved: Bool
    var onAnother: (() -> Void)?
    let onSave: () -> Void
    let onContext: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(eyebrow)
                    .font(.eyebrow)
                    .kerning(1)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.theme.accent)
                Spacer(minLength: Spacing.s)
                if let onAnother {
                    Button(action: onAnother) {
                        Image(systemName: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.theme.textSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, -Spacing.sm)
                    .padding(.trailing, -Spacing.sm)
                    .accessibilityLabel("Show another verse")
                }
            }
            .frame(minHeight: 20)

            Group {
                if let text {
                    Text(text)
                        .font(.verseHero)
                        .lineSpacing(4)
                        .foregroundStyle(Color.theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                        .id(reference)
                } else {
                    Text("Come to Me, all you who are weary and burdened, and I will give you rest.")
                        .font(.verseHero)
                        .lineSpacing(4)
                        .redacted(reason: .placeholder)
                }
            }
            .padding(.top, Spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.smooth(duration: 0.25), value: reference)

            Text("\(reference) · \(translation)")
                .font(.reference)
                .foregroundStyle(Color.theme.textSecondary)
                .padding(.top, Spacing.sm)

            Rectangle()
                .fill(Color.theme.separator)
                .frame(height: 0.5)
                .padding(.top, Spacing.m)

            VerseActionBar(isSaved: isSaved,
                           shareText: "“\(text ?? "")” — \(reference) (\(translation))",
                           onSave: onSave,
                           onContext: onContext)
                .padding(.top, Spacing.xs)
                .disabled(text == nil)
        }
        .padding(.horizontal, Spacing.ml)
        .padding(.top, Spacing.ml)
        .padding(.bottom, Spacing.xs)
        .background(Color.theme.surface,
                    in: RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}
