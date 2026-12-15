import SwiftUI

/// Today's suggestion to add the Lock Screen widget: a small phone showing
/// the verse on the Lock Screen, with the widget rising into place once.
struct WidgetPromptCard: View {
    let reference: String
    let text: String
    let onShow: () -> Void
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasRisen = false

    private let phoneOverhang: CGFloat = 24

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.m) {
            LockScreenPreview(reference: reference, text: text, isRisen: hasRisen || reduceMotion)
                .padding(.bottom, -phoneOverhang)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text("Put this verse on your Lock Screen")
                    .font(.system(.headline, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.trailing, Spacing.l)
                Text("It changes with your mood.")
                    .font(.subheadline)
                    .foregroundStyle(Color.theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Show me how", action: onShow)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(Color.theme.accent)
                    .padding(.top, Spacing.s)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(maxHeight: .infinity)
            .padding(.bottom, Spacing.m)
        }
        .padding([.top, .horizontal], Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.theme.textSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .padding(Spacing.xs)
            .accessibilityLabel("Dismiss")
        }
        .background {
            RoundedRectangle(cornerRadius: Radius.hero, style: .continuous)
                .fill(Color.theme.card)
                .shadow(color: Color.theme.cardShadow.opacity(0.12), radius: 12, y: 8)
        }
        .task {
            guard !reduceMotion, !hasRisen else { return }
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.spring(response: 0.6, dampingFraction: 0.68)) { hasRisen = true }
        }
    }
}

/// A small iPhone showing the Lock Screen with the rectangular verse widget.
private struct LockScreenPreview: View {
    let reference: String
    let text: String
    let isRisen: Bool

    private static let wallpaper = LinearGradient(
        stops: [.init(color: Color(hex: 0x3E5A8C), location: 0),
                .init(color: Color(hex: 0x6D84AE), location: 0.42),
                .init(color: Color(hex: 0xB9A9A0), location: 0.78),
                .init(color: Color(hex: 0xD9B48A), location: 1)],
        startPoint: UnitPoint(x: 0.3, y: 0), endPoint: UnitPoint(x: 0.7, y: 1))

    var body: some View {
        ZStack(alignment: .top) {
            Self.wallpaper
            RadialGradient(colors: [Color(hex: 0xFFD6A0).opacity(0.55), .clear],
                           center: UnitPoint(x: 0.8, y: 0.08),
                           startRadius: 0, endRadius: 100)
            Capsule()
                .fill(.black)
                .frame(width: 34, height: 10)
                .padding(.top, 6)
            VStack(spacing: 1) {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.system(size: 7.5, weight: .semibold))
                    .opacity(0.9)
                Text(Date.now, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .tracking(-0.5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .opacity(0.96)
                widget
                    .padding(.top, 6)
                    .opacity(isRisen ? 1 : 0)
                    .scaleEffect(isRisen ? 1 : 0.92)
                    .offset(y: isRisen ? 0 : 20)
            }
            .foregroundStyle(.white)
            .padding(.top, 22)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(3.5)
        .background(Color(hex: 0x1A1A1C), in: RoundedRectangle(cornerRadius: 25.5, style: .continuous))
        .frame(width: 116, height: 184)
        .shadow(color: Color.theme.cardShadow.opacity(0.22), radius: 9, y: 6)
        .environment(\.dynamicTypeSize, .large)
    }

    private var widget: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 3) {
                Image(systemName: "bookmark.fill")
                    .font(.system(size: 5.5))
                Text(reference.uppercased())
                    .font(.system(size: 6.5, weight: .bold))
                    .tracking(0.3)
                    .lineLimit(1)
            }
            .opacity(0.85)
            Text(text)
                .font(.system(size: 8.5, design: .serif))
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .frame(width: 96, alignment: .leading)
        .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
