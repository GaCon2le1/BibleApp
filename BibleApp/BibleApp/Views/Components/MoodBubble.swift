import SwiftUI

/// A round mood button with its name underneath. Laid out in a horizontal
/// row in the check-in card.
struct MoodBubble: View {
    let title: String
    let symbol: String
    let isOn: Bool
    var isOutlined = false
    /// Lets the check-in card fly this bubble's icon to the moodboard.
    var flight: Namespace.ID?
    let action: () -> Void

    @ScaledMetric(relativeTo: .footnote) private var size: CGFloat = 50

    var body: some View {
        Button(action: action) {
            VStack(spacing: Spacing.s - 2) {
                circle
                    .frame(width: size, height: size)
                    .modifier(FlightSource(id: "bubble-\(title)", namespace: flight))

                Text(title)
                    .font(.caption.weight(isOn ? .semibold : .regular))
                    .foregroundStyle(isOn ? Color.theme.accent : Color.theme.textPrimary)
                    .lineLimit(1)
                    .fixedSize()
            }
            .frame(minWidth: size + 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var circle: some View {
        ZStack {
            if isOutlined {
                Circle().strokeBorder(Color.theme.textSecondary.opacity(0.35), lineWidth: 1.5)
            } else {
                Circle()
                    .fill(isOn ? Color.theme.accent : Color.theme.surface.opacity(0.9))
                    .shadow(color: Color.theme.cardShadow.opacity(isOn ? 0 : 0.06), radius: 4, y: 2)
            }
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(isOn ? Color.theme.onAccent
                                 : isOutlined ? Color.theme.textSecondary : Color.theme.accent)
                .symbolEffect(.bounce, value: isOn)
        }
    }
}

/// Marks a view as a fixed point a flying icon can start from or land on.
struct FlightSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedGeometryEffect(id: id, in: namespace, properties: .frame, isSource: true)
        } else {
            content
        }
    }
}
