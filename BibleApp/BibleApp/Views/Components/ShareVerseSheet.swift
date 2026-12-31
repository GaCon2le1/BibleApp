import SwiftUI

/// Share a verse as a picture: a 9:16 story or a square post, in one of the
/// widget themes, set like a page with the red ribbon hanging from the top.
struct ShareVerseSheet: View {
    let eyebrow: String?
    let text: String
    let reference: String
    let translation: String
    /// Where the sheet was opened from, for analytics.
    let source: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.displayScale) private var displayScale
    @AppStorage("shareTheme") private var themeRaw = WidgetTheme.dawn.rawValue
    @AppStorage("shareFormat") private var formatRaw = ShareFormat.story.rawValue
    @State private var rendered: UIImage?
    @State private var didCopy = 0

    private var theme: WidgetTheme { WidgetTheme(rawValue: themeRaw) ?? .dawn }
    private var format: ShareFormat { ShareFormat(rawValue: formatRaw) ?? .story }

    private var card: ShareVerseImage {
        ShareVerseImage(theme: theme, format: format, eyebrow: eyebrow, text: text,
                        reference: reference, translation: translation)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(Color.theme.textSecondary)
                Spacer()
                Text("Share verse").font(.headline)
                Spacer()
                Button("Cancel") {}.hidden()
            }
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 44)
            .padding(.top, Spacing.s)

            Picker("Format", selection: $formatRaw) {
                ForEach(ShareFormat.allCases) { Text($0.title).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .padding(.top, Spacing.xs)

            GeometryReader { proxy in
                let size = format.size
                let fit = min((proxy.size.width - 48) / size.width, (proxy.size.height - 24) / size.height, 1)
                card
                    .frame(width: size.width, height: size.height)
                    .clipShape(RoundedRectangle(cornerRadius: 14 / fit, style: .continuous))
                    .scaleEffect(fit)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .shadow(color: .black.opacity(0.2), radius: 14, y: 10)
                    .animation(.smooth(duration: 0.3), value: formatRaw)
                    .accessibilityElement()
                    .accessibilityLabel("Preview: \(reference), \(theme.rawValue) theme")
            }
            .padding(.vertical, Spacing.s)

            ScrollView(.horizontal) {
                HStack(spacing: Spacing.sm) {
                    ForEach(WidgetTheme.allCases, id: \.self) { item in
                        chip(item)
                    }
                }
                .padding(.horizontal, Spacing.m)
            }
            .scrollIndicators(.hidden)

            HStack(spacing: Spacing.sm) {
                Button {
                    UIPasteboard.general.string = "“\(text)” — \(reference) (\(translation))"
                    didCopy += 1
                    Track.verseCopy(source: "share_sheet")
                } label: {
                    Text("Copy text")
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color.theme.cardButton, in: Capsule())
                }
                .foregroundStyle(Color.theme.textPrimary)
                if let rendered {
                    let image = Image(uiImage: rendered)
                    ShareLink(item: image, preview: SharePreview(reference, image: image)) {
                        Text("Share image")
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(Color.theme.accent, in: Capsule())
                    }
                    .foregroundStyle(Color.theme.onAccent)
                    .layoutPriority(1)
                    .simultaneousGesture(TapGesture().onEnded {
                        Track.shareImage(format: formatRaw, theme: themeRaw)
                    })
                } else {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 50)
                }
            }
            .font(.body.weight(.semibold))
            .buttonStyle(.plain)
            .padding(.horizontal, Spacing.m)
            .padding(.top, Spacing.sm)
            .padding(.bottom, Spacing.m)
        }
        .background(Color.theme.background.ignoresSafeArea())
        .task(id: "\(themeRaw).\(formatRaw)") { render() }
        .onAppear { Track.shareOpen(source: source) }
        .sensoryFeedback(.success, trigger: didCopy)
        .sensoryFeedback(.selection, trigger: themeRaw)
    }

    private func chip(_ item: WidgetTheme) -> some View {
        let selected = item == theme
        return Button { themeRaw = item.rawValue } label: {
            VStack(spacing: 4) {
                item.background
                    .frame(width: 46, height: 46)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.1), lineWidth: 1))
                    .padding(3)
                    .overlay(Circle().strokeBorder(selected ? Color.theme.accent : .clear, lineWidth: 2))
                Text(item.rawValue.capitalized)
                    .font(.caption2.weight(selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.theme.textPrimary : Color.theme.textSecondary)
            }
            .frame(minWidth: 52, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.rawValue.capitalized)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// 1080 px wide whatever the device.
    private func render() {
        let renderer = ImageRenderer(content: card.frame(width: format.size.width, height: format.size.height))
        renderer.scale = 1080 / format.size.width
        rendered = renderer.uiImage
    }
}

enum ShareFormat: String, CaseIterable, Identifiable {
    case story, square
    var id: String { rawValue }
    var title: String { self == .story ? "Story 9:16" : "Square" }
    var size: CGSize { self == .story ? CGSize(width: 360, height: 640) : CGSize(width: 360, height: 360) }
}

/// The picture itself, at 360 points wide.
struct ShareVerseImage: View {
    let theme: WidgetTheme
    let format: ShareFormat
    let eyebrow: String?
    let text: String
    let reference: String
    let translation: String

    private var isStory: Bool { format == .story }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            theme.background
            VStack(alignment: .leading, spacing: 0) {
                if let eyebrow {
                    Text(eyebrow.uppercased())
                        .font(.system(size: isStory ? 11 : 10, weight: .bold))
                        .tracking(1.6)
                        .foregroundStyle(theme.secondary)
                }
                Spacer(minLength: isStory ? 28 : 16)
                Text(text)
                    .font(.system(size: isStory ? 30 : 23, design: .serif))
                    .lineSpacing(isStory ? 9 : 6)
                    .minimumScaleFactor(0.45)
                    .foregroundStyle(theme.text)
                Spacer(minLength: isStory ? 28 : 16)
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(reference)
                        .font(.system(size: isStory ? 19 : 16, weight: .semibold, design: .serif))
                        .foregroundStyle(theme.text)
                    Text(translation)
                        .font(.system(size: isStory ? 11 : 10, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(theme.secondary)
                }
                HStack(spacing: 6) {
                    RibbonShape()
                        .fill(theme.secondary)
                        .frame(width: 7, height: 11)
                    Text("Bible Verse Widget")
                        .font(.system(size: isStory ? 11 : 10, weight: .semibold))
                }
                .foregroundStyle(theme.secondary)
                .padding(.top, isStory ? 16 : 10)
            }
            .padding(.horizontal, isStory ? 36 : 30)
            .padding(.top, isStory ? 56 : 34)
            .padding(.bottom, isStory ? 40 : 26)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            RibbonShape()
                .fill(theme == .ribbon ? Color(rgb: 0xF4EEDF) : Color(rgb: 0x7E2F2B))
                .frame(width: isStory ? 26 : 22, height: isStory ? 84 : 66)
                .shadow(color: .black.opacity(0.18), radius: 3, y: 2)
                .offset(y: -6)
                .padding(.trailing, isStory ? 34 : 28)
        }
        .environment(\.colorScheme, .light)
    }
}
