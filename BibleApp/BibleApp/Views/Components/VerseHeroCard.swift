import SwiftUI

/// The verse card on Today: a sheet of paper with a ribbon bookmark hanging
/// over its top edge and a small verse number, like a printed Bible. Shows a
/// skeleton while the verse text loads.
struct VerseHeroCard: View {
    let eyebrow: String
    let text: String?
    let reference: String
    let translation: String
    let isSaved: Bool
    var onAnother: (() -> Void)?
    let onSave: () -> Void
    let onRead: () -> Void
    /// Ribbon drop and text reveal, driven by Today's intro. 1 = shown.
    var ribbonDrop: Double = 1
    var textReveal: Double = 1

    @ScaledMetric(relativeTo: .title2) private var buttonSize: CGFloat = 44

    private let ribbonWidth: CGFloat = 22
    private let ribbonHeight: CGFloat = 72

    /// "Matthew 11:28" → "28", "Philippians 4:6-7" → "6".
    private var verseNumber: String? {
        guard let afterColon = reference.split(separator: ":").last, reference.contains(":") else { return nil }
        let digits = afterColon.prefix { $0.isNumber }
        return digits.isEmpty ? nil : String(digits)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(eyebrow)
                .font(.eyebrow)
                .kerning(1)
                .textCase(.uppercase)
                .foregroundStyle(Color.theme.accent)
                .padding(.trailing, ribbonWidth + Spacing.s)
                .contentTransition(.opacity)

            verse
                .padding(.top, Spacing.sm + 2)
                .padding(.trailing, Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("\(reference) · \(translation)")
                .font(.reference)
                .foregroundStyle(Color.theme.textSecondary)
                .padding(.top, Spacing.sm + 2)

            actions
                .padding(.top, Spacing.ml)
                .disabled(text == nil)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.top, Spacing.l)
        .padding(.bottom, Spacing.ml)
        .background {
            RoundedRectangle(cornerRadius: Radius.hero, style: .continuous)
                .fill(Color.theme.card)
                .shadow(color: Color.theme.cardShadow.opacity(0.12), radius: 12, y: 8)
        }
        .overlay(alignment: .topTrailing) {
            RibbonShape()
                .fill(Color.theme.bookmark)
                .frame(width: ribbonWidth, height: ribbonHeight)
                .scaleEffect(x: 1, y: ribbonDrop, anchor: .top)
                .offset(x: -Spacing.ml, y: -6)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var verse: some View {
        if let text {
            Group {
                if let verseNumber {
                    Text("\(Text(verseNumber).font(.caption.weight(.semibold)).foregroundStyle(Color.theme.accent).baselineOffset(8)) \(text)")
                } else {
                    Text(text)
                }
            }
            .font(.verseHero)
            .lineSpacing(4)
            .foregroundStyle(Color.theme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .textReveal(textReveal)
            .transition(.opacity)
            .id(reference)
            .animation(.smooth(duration: 0.25), value: reference)
        } else {
            Text("Come to Me, all you who are weary and burdened, and I will give you rest.")
                .font(.verseHero)
                .lineSpacing(4)
                .redacted(reason: .placeholder)
        }
    }

    private var actions: some View {
        HStack(spacing: Spacing.s) {
            Button(action: onSave) {
                Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                    .symbolEffect(.bounce, value: isSaved)
                    .foregroundStyle(isSaved ? Color.theme.accent : Color.theme.textPrimary)
                    .modifier(RoundButton(size: buttonSize))
            }
            .accessibilityLabel(isSaved ? "Remove from saved" : "Save verse")
            .sensoryFeedback(.success, trigger: isSaved) { _, new in new }

            ShareLink(item: "“\(text ?? "")” — \(reference) (\(translation))") {
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(Color.theme.textPrimary)
                    .modifier(RoundButton(size: buttonSize))
            }
            .accessibilityLabel("Share verse")

            if let onAnother {
                Button(action: onAnother) {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(Color.theme.textPrimary)
                        .modifier(RoundButton(size: buttonSize))
                }
                .accessibilityLabel("Show another verse")
                .transition(.scale.combined(with: .opacity))
            }

            Button(action: onRead) {
                Label("Read chapter", systemImage: "text.book.closed")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .foregroundStyle(Color.theme.textPrimary)
                    .padding(.horizontal, Spacing.m)
                    .frame(minHeight: buttonSize)
                    .background(Color.theme.cardButton, in: Capsule())
                    .contentShape(Capsule())
            }
        }
        .font(.body.weight(.medium))
        .buttonStyle(PressableStyle())
    }
}

private struct RoundButton: ViewModifier {
    let size: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(width: size, height: size)
            .background(Color.theme.cardButton, in: Circle())
            .contentShape(Circle())
    }
}

/// A ribbon bookmark: a strip with a V notch cut into its bottom end.
struct RibbonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.width * 0.55))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
