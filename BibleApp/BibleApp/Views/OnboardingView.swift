import SwiftUI
import BibleFeedKit

struct OnboardingView: View {
    let state: UserState
    @State private var saveFailed = false

    @Environment(\.dismiss) private var dismiss
    private var editing: Bool { state.hasCompletedOnboarding }
    @State private var chosen: Set<Topic>
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.ribbonMotion) private var motion

    init(state: UserState) {
        self.state = state
        _chosen = State(initialValue: state.topics)
    }

    private var canContinue: Bool { (3...5).contains(chosen.count) }

    private func save(_ topics: Set<Topic>) {
        let shouldDismiss = editing
        do {
            try state.saveOnboarding(topics: topics)
            if shouldDismiss { dismiss() }
        } catch { saveFailed = true }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                typeSize.ribbonRow(spacing: 10) {
                    HStack(spacing: 10) {
                        RibbonBookmark().frame(width: 23, height: 38)
                        Text("Ribbon")
                            .font(.custom("Literata-Regular", size: 28, relativeTo: .largeTitle).weight(.semibold))
                            .tracking(-1.1)
                    }
                    if !typeSize.ribbonStacked { Spacer() }
                    Button(editing ? "Cancel" : "Skip for now") {
                        if editing { dismiss() }
                        else { save([]) }
                    }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                        .buttonStyle(RibbonPressStyle())
                }
                .padding(.bottom, 84)
                .ribbonEntrance()
                VStack(alignment: .leading, spacing: 5) {
                    Text("What’s on your mind?")
                        .font(.ribbonSerif(27, weight: .semibold)).tracking(-1)
                        .accessibilityAddTraits(.isHeader)
                    Text(FeatureFlags.verseFeed ? "Pick 3 to 5 topics for your verse feed." : "Pick 3 to 5 topics for your daily verses.")
                        .font(.subheadline).foregroundStyle(Color.ribbonMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .ribbonEntrance(1)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 220 : 95), spacing: 8)], spacing: 8) {
                    ForEach(RibbonMood.all) { item in
                        let selected = chosen.contains(item.topic)
                        RibbonMoodButton(mood: item, selected: selected, action: {
                            if selected {
                                chosen.remove(item.topic)
                            } else if chosen.count < 5 {
                                chosen.insert(item.topic)
                            }
                        }, title: item.topic.rawValue.capitalized)
                        .disabled(!selected && chosen.count >= 5)
                        .opacity(!selected && chosen.count >= 5 ? 0.45 : 1)
                    }
                }
                .ribbonEntrance(2)
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 20)
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .alert("Couldn’t save your preferences", isPresented: $saveFailed) {
            Button("OK", role: .cancel) {}
        } message: { Text("Check your available storage and try again.") }
        .safeAreaInset(edge: .bottom) {
            Button(chosen.isEmpty ? "Continue" : "Continue (\(chosen.count) selected)") {
                save(chosen)
            }
            .buttonStyle(RibbonActionStyle())
            .disabled(!canContinue)
            .opacity(canContinue ? 1 : 0.48)
            .contentTransition(.opacity)
            .animation(motion.fade, value: chosen.count)
            .frame(maxWidth: 560)
            .padding(.horizontal, 22)
            .padding(.vertical, 8)
            .background(Color.ribbonCream)
            .ribbonEntrance(3)
        }
        .background(alignment: .top) {
            DailyLandscape(art: "RibbonDawn")
                .frame(height: 220)
                .ignoresSafeArea(edges: .top)
        }
        .foregroundStyle(Color.ribbonInk)
        .background(Color.ribbonCream.ignoresSafeArea())
    }
}
