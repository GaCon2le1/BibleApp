import SwiftUI

/// A round mood button with its name underneath. Laid out in a horizontal
/// row in the check-in card.
struct MoodBubble: View {
    let title: String
    let symbol: String
    /// A mood face asset; drawn instead of `symbol` and fills the circle.
    var face: String?
    let isOn: Bool
    /// The "More" bubble: a soft Ribbon fill instead of the white one.
    var isOutlined = false
    /// Lets the check-in card fly this bubble's icon to the moodboard.
    var flight: Namespace.ID?
    var diameter: CGFloat = 50
    let action: () -> Void

    @ScaledMetric(relativeTo: .footnote) private var scale: CGFloat = 1

    private var size: CGFloat { diameter * scale }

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

    @ViewBuilder
    private var circle: some View {
        if let face {
            Image(face)
                .resizable()
                .scaledToFit()
                .padding(isOn ? 5 : 0)
                .background {
                    if isOn {
                        Circle().strokeBorder(Color.theme.accent, lineWidth: 2.5)
                    }
                }
                .scaleEffect(isOn ? 1.06 : 1)
                .animation(.snappy(duration: 0.2), value: isOn)
        } else {
            symbolCircle
        }
    }

    private var symbolCircle: some View {
        ZStack {
            if isOutlined {
                Circle().fill(Color.theme.accentSoft)
            } else {
                Circle()
                    .fill(isOn ? Color.theme.accent : Color.theme.surface.opacity(0.9))
                    .shadow(color: Color.theme.cardShadow.opacity(isOn ? 0 : 0.06), radius: 4, y: 2)
            }
            Image(systemName: symbol)
                .font(isOutlined ? .body.weight(.semibold) : .title3)
                .foregroundStyle(isOn ? Color.theme.onAccent : Color.theme.accent)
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
