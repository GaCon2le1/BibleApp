import SwiftUI

/// Screen backgrounds from design-system 3.5: a soft sky gradient with a
/// patch of gold light. They sit behind the scroll view and never move.
struct AppBackground: View {
    enum Style {
        /// "Trời sớm": misty blue, gold light in the top-right corner. Today.
        case dawn
        /// "Thiên quang" lightened: sky blue, gold light at the top. Settings.
        case sky
    }

    let style: Style

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [glow, glow.opacity(0)],
                           center: glowCenter,
                           startRadius: 0,
                           endRadius: style == .dawn ? 340 : 420)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var isDark: Bool { colorScheme == .dark }

    private var stops: [Gradient.Stop] {
        switch (style, isDark) {
        case (.dawn, false):
            [.init(color: Color(hex: 0xD7E4F2), location: 0),
             .init(color: Color(hex: 0xE8EEF3), location: 0.35),
             .init(color: Color(hex: 0xF3F0E9), location: 0.7),
             .init(color: Color(hex: 0xF5F0E7), location: 1)]
        case (.sky, false):
            [.init(color: Color(hex: 0xD6E4F2), location: 0),
             .init(color: Color(hex: 0xE7EEF5), location: 0.3),
             .init(color: Color(hex: 0xF3F0EA), location: 0.7),
             .init(color: Color(hex: 0xF5F0E7), location: 1)]
        case (.dawn, true):
            [.init(color: Color(hex: 0x1B2436), location: 0),
             .init(color: Color(hex: 0x121214), location: 0.6)]
        case (.sky, true):
            [.init(color: Color(hex: 0x182640), location: 0),
             .init(color: Color(hex: 0x101318), location: 0.6)]
        }
    }

    private var glow: Color {
        switch (style, isDark) {
        case (.dawn, false): Color(hex: 0xFFEFC8)
        case (.sky, false): Color(hex: 0xFFF0C2).opacity(0.7)
        case (.dawn, true): Color(hex: 0xE8C77A).opacity(0.08)
        case (.sky, true): Color(hex: 0xE8C77A).opacity(0.10)
        }
    }

    private var glowCenter: UnitPoint {
        style == .dawn ? UnitPoint(x: 0.85, y: -0.05) : UnitPoint(x: 0.5, y: -0.05)
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
