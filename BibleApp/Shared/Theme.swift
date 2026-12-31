import SwiftUI
import UIKit

/// Design tokens from docs/product/design-system.md. Views read colors as
/// `Color.theme.<token>` and never use hex values directly.
struct ThemeColors: Sendable {
    let background = Color(light: 0xF5F0E7, dark: 0x121214)
    let surface = Color(light: 0xFFFDF9, dark: 0x1C1C1F)
    let surfaceSecondary = Color(light: 0xECE5D8, dark: 0x2A2A2E)
    let separator = Color(light: 0xDDD3C2, dark: 0x38383D)
    let textPrimary = Color(light: 0x2A241C, dark: 0xECE7DC)
    let textSecondary = Color(light: 0x6B6153, dark: 0xA39D90)
    let accent = Color(light: 0x7E2F2B, dark: 0xE39C8F)
    let onAccent = Color(light: 0xFFFFFF, dark: 0x2A100D)
    let accentSoft = Color(light: 0xF3E1DC, dark: 0x3A2523)

    // Today (theme "Trời sớm", design-system 3.5)
    let card = Color(light: 0xFFFDF9, dark: 0x1C1F26)
    let cardButton = Color(light: 0xF1EBE0, dark: 0x2A2D35)
    let bookmark = Color(light: 0x7E2F2B, dark: 0xE39C8F)
    let cardShadow = Color(light: 0x262838, dark: 0x000000)

    // Settings (theme "Thiên quang" nhạt)
    let sky = Color(light: 0x2F4A72, dark: 0x8FA9D6)
    let onSky = Color(light: 0xF4EEDF, dark: 0x121214)
    let skySoft = Color(light: 0xE3EBF5, dark: 0x22314F)
    let skyHeader = Color(light: 0x5A5246, dark: 0xA39D90)
}

extension Color {
    static let theme = ThemeColors()

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255,
                  green: CGFloat((rgb >> 8) & 0xFF) / 255,
                  blue: CGFloat(rgb & 0xFF) / 255,
                  alpha: 1)
    }
}

extension Font {
    static let screenTitle = Font.system(.largeTitle, design: .serif).weight(.semibold)
    static let verseHero = Font.system(.title2, design: .serif)
    static let verseBody = Font.system(.body, design: .serif)
    static let verseList = Font.system(.callout, design: .serif)
    static let sectionTitle = Font.headline
    static let reference = Font.subheadline.weight(.semibold)
    static let eyebrow = Font.caption.weight(.semibold)
}

enum Spacing {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let sm: CGFloat = 12
    static let m: CGFloat = 16
    static let ml: CGFloat = 20
    static let l: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 40
}

enum Radius {
    static let chip: CGFloat = 12
    static let small: CGFloat = 16
    static let card: CGFloat = 20
    static let hero: CGFloat = 28
}
