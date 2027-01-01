import SwiftUI

extension Color {
    init(hex: UInt) {
        self.init(.sRGB, red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }

    // Preserve the paper palette at normal contrast. Resolve in the active
    // trait collection so Increase Contrast also works in sheets and menus.
    private static func ribbonText(_ standard: UInt, increased: UInt) -> Color {
        Color(uiColor: UIColor { traits in
            let value = traits.accessibilityContrast == .high ? increased : standard
            return UIColor(red: CGFloat((value >> 16) & 255) / 255,
                           green: CGFloat((value >> 8) & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        })
    }

    static let ribbonInk = ribbonText(0x2B261E, increased: 0x0E0B08)
    static let ribbonMuted = ribbonText(0x564D40, increased: 0x2B261E)
    static let ribbonRed = ribbonText(0x802E2A, increased: 0x581811)
    static let ribbonCream = Color(hex: 0xF6F1E8)
    static let ribbonPaper = Color(hex: 0xFFFDF9)
    static let ribbonSage = ribbonText(0x324E43, increased: 0x142D23)
    static let ribbonGold = Color(hex: 0xAB7837)
    static let ribbonLine = Color(hex: 0xE2DACF)
}

extension Font {
    static func ribbonSerif(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .custom("Literata-Regular", size: size, relativeTo: .body).weight(weight)
    }
}

struct RibbonIcon: View {
    let name: String
    let size: CGFloat

    init(_ name: String, size: CGFloat = 22) {
        self.name = name
        self.size = size
    }

    var body: some View {
        Image("Glyph-" + name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

struct RibbonMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: .zero)
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.height * 0.81))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct RibbonBookmark: View {
    static let satin = Gradient(colors: [
        Color(hex: 0x641D1A), Color(hex: 0x9F4943), .ribbonRed, .ribbonRed,
        Color(hex: 0x99423A), Color(hex: 0x651C19)
    ])

    var body: some View {
        RibbonMark()
            .fill(LinearGradient(gradient: Self.satin, startPoint: .leading, endPoint: .trailing))
            .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
            .accessibilityHidden(true)
    }
}

struct RibbonActionStyle: ButtonStyle {
    @Environment(\.dynamicTypeSize) private var typeSize
    var color: Color = .ribbonRed

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(typeSize.isAccessibilitySize ? 10 : 0)
            .frame(maxWidth: .infinity, minHeight: 53)
            .foregroundStyle(.white)
            .background {
                if typeSize.isAccessibilitySize { RoundedRectangle(cornerRadius: 24).fill(color) }
                else { Capsule().fill(color) }
            }
            .modifier(RibbonPressFeedback(pressed: configuration.isPressed, scale: 0.977))
    }
}

extension DynamicTypeSize {
    /// Leave the default layout intact. Give long headings their own line
    /// before their controls can compress a word into multiple fragments.
    var ribbonStacked: Bool { self >= .xxLarge }

    @MainActor func ribbonRow<Content: View>(
        alignment: VerticalAlignment = .center, spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let layout = ribbonStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        return layout { content() }
    }
}
