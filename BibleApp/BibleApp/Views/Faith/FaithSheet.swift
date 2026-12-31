import SwiftUI

struct FaithSheet<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var back: (() -> Void)?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if let back {
                    button("Back", icon: "back", action: back)
                }
                Text(title)
                    .font(.ribbonSerif(22.5, weight: .semibold))
                    .tracking(-0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                button("Close", icon: "close") { dismiss() }
            }
            .frame(minHeight: 84)
            .padding(.horizontal, 21)
            ScrollView {
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 21)
                    .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(Color.ribbonInk)
        .buttonStyle(RibbonPressStyle())
        .presentationBackground(Color(hex: 0xFAF7EF))
        .presentationCornerRadius(34)
        .presentationDragIndicator(.visible)
    }

    private func button(_ label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            RibbonIcon(icon, size: 21)
                .frame(width: 45, height: 45)
                .background(Color(hex: 0xEBE5DB), in: Circle())
        }
        .accessibilityLabel(label)
    }
}
