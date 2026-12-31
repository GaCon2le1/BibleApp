import SwiftUI

struct FaithJourneyCard: View {
    @Environment(\.ribbonMotion) private var motion
    let journey: FaithJourney
    let completed: Int
    var inList = false

    private var caption: String {
        let count = journey.readings.count
        if completed == count { return "Completed" }
        if inList && completed == 0 { return "\(count) days" }
        return "Day \(completed + 1) of \(count)"
    }

    var body: some View {
        let dark = journey.isNight || inList
        VStack(alignment: .leading, spacing: 0) {
            Text(caption.uppercased())
                .font(.caption.weight(.bold))
                .tracking(1.5)
                .frame(minHeight: 17)
                .contentTransition(motion.isFull ? .numericText() : .opacity)
                .animation(motion.gentle, value: completed)
            Text(journey.title)
                .font(.ribbonSerif(25.2, weight: .semibold))
                .tracking(-1)
                .padding(.top, 4)
                .frame(minHeight: 37)
                .multilineTextAlignment(.leading)
            if !inList {
                HStack(spacing: 5) {
                    ForEach(journey.readings.indices, id: \.self) { index in
                        progressSegment(filled: index < completed)
                    }
                }
                .padding(.top, 12)
                .accessibilityHidden(true)
            }
            Spacer(minLength: 16)
            HStack(spacing: 6) {
                Text(journey.actionTitle(completed: completed))
                    .font(.subheadline.weight(.semibold))
                    .contentTransition(.opacity)
                    .animation(motion.fade, value: completed)
                RibbonIcon("arrow", size: 17)
            }
            .foregroundStyle(inList ? Color.white : Color.ribbonSage)
            .padding(.horizontal, 14)
            .frame(minWidth: 120, minHeight: inList ? 44 : 40)
            .background(inList ? Color.ribbonRed : Color(hex: 0xFFFDF0).opacity(0.92), in: Capsule())
        }
        .foregroundStyle(dark ? Color.ribbonPaper : Color.ribbonSage)
        .padding(.horizontal, 21)
        .padding(.top, 20)
        .padding(.bottom, inList ? 20 : 16)
        .frame(maxWidth: .infinity, minHeight: inList ? 163 : 166, alignment: .leading)
        .background { FaithJourneyArtwork(journey: journey, crop: inList ? .list : .featured) }
        .clipShape(.rect(cornerRadius: 20))
        .shadow(color: Color.ribbonInk.opacity(0.08), radius: 7, y: 5)
        .accessibilityElement(children: .combine)
    }

    private func progressSegment(filled: Bool) -> some View {
        Capsule()
            .fill(journey.isNight ? Color.white.opacity(0.35) : Color(hex: 0xFFFDF3).opacity(0.86))
            .frame(width: 18, height: 5)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(journey.isNight ? Color.white : Color.ribbonSage)
                    .frame(width: motion.isFull && !filled ? 0 : 18)
                    .opacity(filled || motion.isFull ? 1 : 0)
                    .animation(motion.animation(.easeOut(duration: 0.36)), value: filled)
            }
    }
}
