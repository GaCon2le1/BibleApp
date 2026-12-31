import SwiftUI
import BibleFeedKit

struct FaithJourneyView: View {
    @Environment(ScriptureStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.ribbonMotion) private var motion
    let state: UserState
    let openReader: (String) -> Void
    @State private var showList: Bool
    @State private var selection: Int?
    @State private var isFinishing = false

    init(state: UserState, showList: Bool, openReader: @escaping (String) -> Void) {
        self.state = state
        self.openReader = openReader
        _showList = State(initialValue: showList)
    }

    var body: some View {
        let journey = FaithJourney.active(in: state)
        if showList {
            FaithSheet(title: "My journeys") {
                VStack(spacing: 15) {
                    ForEach(FaithJourney.all) { plan in
                        Button { select(plan) } label: {
                            FaithJourneyCard(journey: plan, completed: plan.completed(in: state), inList: true)
                        }
                        .buttonStyle(RibbonPressStyle(scale: 0.985))
                    }
                }
            }
        } else {
            let completed = journey.completed(in: state)
            let index = selection ?? min(completed, journey.readings.count - 1)
            let reading = journey.readings[index]
            FaithSheet(title: journey.title, back: { showList = true }) {
                VStack(alignment: .leading, spacing: 0) {
                    FaithJourneyArtwork(journey: journey, crop: .detail)
                        .frame(height: 180)
                        .clipShape(.rect(cornerRadius: 16))
                    dayPicker(journey, selected: index, completed: completed)
                        .padding(.top, 24)
                        .padding(.bottom, 16)
                    if let verse = library.verse(reading.id, translation: state.preferredTranslation) {
                        Text("Day \(index + 1) · \(verse.reference) · \(verse.translation.rawValue)")
                            .textCase(.uppercase)
                            .font(.caption.weight(.bold))
                            .tracking(1.3)
                            .foregroundStyle(Color.ribbonRed)
                        Text(verse.text)
                            .font(.ribbonSerif(21.2))
                            .tracking(-0.5)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 18)
                        Text(reading.prompt)
                            .font(.callout)
                            .foregroundStyle(Color.ribbonMuted)
                            .padding(.bottom, 15)
                        Button { openReader(reading.id) } label: {
                            HStack(spacing: 4) {
                                Text("Read in context")
                                RibbonIcon("next", size: 15)
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ribbonRed)
                            .frame(minHeight: 44)
                        }
                        completeButton(journey, index: index, completed: completed)
                            .padding(.top, 8)
                    } else {
                        ContentUnavailableView("Verse unavailable", systemImage: "book.closed",
                                               description: Text("Try another translation in the Bible tab."))
                    }
                }
            }
            .allowsHitTesting(!isFinishing)
            .interactiveDismissDisabled(isFinishing)
        }
    }

    private func select(_ journey: FaithJourney) {
        state.activeJourney = journey.title
        selection = nil
        showList = false
    }

    private func dayPicker(_ journey: FaithJourney, selected: Int, completed: Int) -> some View {
        HStack(spacing: 4) {
            ForEach(journey.readings.indices, id: \.self) { index in
                let isSelected = selected == index
                let showingCheck = isSelected && isFinishing
                let background = index < completed ? Color(hex: 0xD4E3D6) : Color(hex: 0xEBE5D9)
                Button { selection = index } label: {
                    Text(index + 1, format: .number)
                        .font(.callout)
                        .opacity(showingCheck ? 0 : 1)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .overlay {
                            if showingCheck {
                                RibbonDrawnCheck(size: 21)
                                    .transition(motion.isFull ? AnyTransition.identity : .opacity)
                            }
                        }
                        .foregroundStyle(isSelected ? Color.ribbonPaper : Color.ribbonInk)
                        .background(isSelected ? Color.ribbonSage : background, in: Capsule())
                        .animation(motion.gentle, value: isSelected)
                }
                .accessibilityLabel("Day \(index + 1)")
                .accessibilityValue(index < completed ? "Completed" : "Not yet completed")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func finish(_ journey: FaithJourney, index: Int) {
        guard !isFinishing, index == journey.completed(in: state) else { return }
        // Pin this reading so advancing the persisted day never flashes tomorrow's verse.
        selection = index
        state.recordRead(journey.readings[index].id)
        withAnimation(motion.animation(.easeOut(duration: 0.38)), completionCriteria: .logicallyComplete) {
            isFinishing = true
            state.advanceJourney(journey.title, through: index + 1)
        } completion: {
            dismiss()
        }
    }

    private func completeButton(_ journey: FaithJourney, index: Int, completed: Int) -> some View {
        let isCurrent = index == completed
        let otherTitle = index < completed ? "Completed" : "Complete day \(completed + 1) first"
        return Button { finish(journey, index: index) } label: {
            HStack(spacing: 8) {
                Text(isCurrent ? "Complete day \(index + 1)" : otherTitle)
                    .contentTransition(.opacity)
                if index <= completed { RibbonIcon("check", size: 18) }
            }
            .font(.headline)
            .foregroundStyle(Color.white)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 53)
            .background(isCurrent ? Color.ribbonRed : Color.ribbonSage, in: Capsule())
        }
        .disabled(!isCurrent)
    }
}
