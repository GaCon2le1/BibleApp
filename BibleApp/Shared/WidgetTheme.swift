import AppIntents
import SwiftUI

/// Widget looks from design-system 3.4. Dawn, Paper and Night are free; the
/// rest are Premium (locked once purchases land in phase 3).
enum WidgetTheme: String, AppEnum, CaseIterable {
    case dawn, paper, night, ribbon, glory, olive, dusk, sand

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Theme"
    static let caseDisplayRepresentations: [WidgetTheme: DisplayRepresentation] = [
        .dawn: "Dawn", .paper: "Paper", .night: "Night", .ribbon: "Ribbon",
        .glory: "Glory", .olive: "Olive", .dusk: "Dusk", .sand: "Sand",
    ]

    var isPremium: Bool { ![.dawn, .paper, .night].contains(self) }

    /// Verse text.
    var text: Color {
        switch self {
        case .dawn, .paper, .sand: Color(rgb: 0x2A241C)
        case .night: Color(rgb: 0xECE7DC)
        case .ribbon: Color(rgb: 0xFBF3EE)
        case .glory: Color(rgb: 0xF4EEDF)
        case .olive: Color(rgb: 0xF4F1E6)
        case .dusk: Color(rgb: 0xEEF0F5)
        }
    }

    /// Reference, eyebrow and small labels.
    var secondary: Color {
        switch self {
        case .dawn, .paper: Color(rgb: 0x6B6153)
        case .sand: Color(rgb: 0x5E5240)
        case .night: Color(rgb: 0xA39D90)
        default: text.opacity(0.72)
        }
    }

    /// Ribbon, eyebrow, selected chips and button icons.
    var accent: Color {
        switch self {
        case .dawn, .paper, .sand: Color(rgb: 0x7E2F2B)
        case .night: Color(rgb: 0xE39C8F)
        case .ribbon: Color(rgb: 0xFBF3EE)
        case .glory: Color(rgb: 0xE8C77A)
        case .olive: Color(rgb: 0xE5D9A8)
        case .dusk: Color(rgb: 0xC9B6E4)
        }
    }

    /// Text on an `accent` fill.
    var onAccent: Color {
        switch self {
        case .dawn, .paper, .sand: Color(rgb: 0xFFFDF9)
        case .night: Color(rgb: 0x16181D)
        case .ribbon: Color(rgb: 0x7E2F2B)
        case .glory: Color(rgb: 0x263B5E)
        case .olive: Color(rgb: 0x4F5A3A)
        case .dusk: Color(rgb: 0x3B4560)
        }
    }

    /// Fill behind round buttons and unselected chips.
    var control: Color {
        switch self {
        case .dawn, .paper, .sand: Color(rgb: 0x2A241C).opacity(0.07)
        default: text.opacity(0.12)
        }
    }

    @ViewBuilder var background: some View {
        switch self {
        case .dawn:
            ZStack {
                LinearGradient(stops: [.init(color: Color(rgb: 0xD7E4F2), location: 0),
                                       .init(color: Color(rgb: 0xE8EEF3), location: 0.35),
                                       .init(color: Color(rgb: 0xF3F0E9), location: 0.7),
                                       .init(color: Color(rgb: 0xF5F0E7), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Color(rgb: 0xF0CD8C).opacity(0.42), .clear],
                               center: UnitPoint(x: 0.95, y: -0.05), startRadius: 0, endRadius: 180)
            }
        case .glory:
            ZStack {
                Color(rgb: 0x263B5E)
                RadialGradient(colors: [Color(rgb: 0xE8C77A).opacity(0.22), .clear],
                               center: UnitPoint(x: 0.5, y: -0.1), startRadius: 0, endRadius: 220)
            }
        case .paper: Color(rgb: 0xF5F0E7)
        case .night: Color(rgb: 0x16181D)
        case .ribbon: Color(rgb: 0x7E2F2B)
        case .olive: Color(rgb: 0x4F5A3A)
        case .dusk: Color(rgb: 0x3B4560)
        case .sand: Color(rgb: 0xD9CBB0)
        }
    }
}

extension Color {
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 0xFF) / 255,
                  green: Double((rgb >> 8) & 0xFF) / 255,
                  blue: Double(rgb & 0xFF) / 255)
    }
}
