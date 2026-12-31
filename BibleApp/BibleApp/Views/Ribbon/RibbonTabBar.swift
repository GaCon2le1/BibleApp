import SwiftUI

enum RibbonTab: String, CaseIterable, Identifiable {
    case today = "Today"
    case bible = "Bible"
    case personalize = "Personalize"
    case faith = "My Faith"

    static var visible: [Self] {
        allCases.filter { $0 != .personalize || FeatureFlags.personalizeTab }
    }

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .today: "sun"
        case .bible: "book"
        case .personalize: "pic"
        case .faith: "faith"
        }
    }
}

struct RibbonTabBar: View {
    @Binding var selected: RibbonTab
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Namespace private var indicator

    var body: some View {
        HStack(spacing: 0) {
            ForEach(RibbonTab.visible) { tab in
                let isSelected = selected == tab
                Button {
                    selected = tab
                } label: {
                    VStack(spacing: 3) {
                        RibbonIcon(tab.icon, size: 24)
                            .scaleEffect(isSelected && motion.isFull ? 1.06 : 1)
                            .animation(motion.spring, value: isSelected)
                        if !typeSize.isAccessibilitySize {
                            Text(tab.rawValue)
                                .font(.caption2.weight(isSelected ? .bold : .medium))
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                    .foregroundStyle(isSelected ? Color.ribbonRed : Color(hex: 0x413D35))
                    .frame(maxWidth: .infinity, minHeight: 57)
                    .contentShape(Capsule())
                    .background {
                        if isSelected {
                            if motion.isFull {
                                selection
                                    .matchedGeometryEffect(id: "selectedTab", in: indicator)
                            } else {
                                selection.transition(.opacity)
                            }
                        }
                    }
                }
                .buttonStyle(RibbonPressStyle())
                .accessibilityLabel(tab.rawValue)
                .accessibilityIdentifier("tab.\(tab.icon)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .animation(motion.gentle, value: selected)
        .padding(5)
        .background {
            Capsule()
                .fill(Color.ribbonPaper.opacity(0.96))
                .background(.thinMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 10, y: 5)
        }
        .overlay { Capsule().stroke(.white.opacity(0.9)) }
        .frame(maxWidth: 600)
        .padding(.horizontal, 16)
        .padding(.bottom, 2)
        .background {
            LinearGradient(colors: [.ribbonCream.opacity(0), .ribbonCream, .ribbonCream],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    private var selection: some View {
        Capsule().fill(Color(hex: 0xF1DFD8))
            .overlay(alignment: .topTrailing) {
                RibbonBookmark()
                    .frame(width: 8, height: 19)
                    .offset(x: -12, y: -5)
            }
            .allowsHitTesting(false)
    }
}

