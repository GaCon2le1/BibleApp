import SwiftUI

/// How to add the widget. iOS has no API to add it for the user, so a small
/// phone acts out each step while the matching step lights up below.
struct WidgetGuideSheet: View {
    enum Place: String, CaseIterable, Identifiable {
        case lock, home
        var id: Self { self }

        var label: String { self == .lock ? "Lock Screen" : "Home Screen" }
        var title: String { self == .lock ? "Add to Lock Screen" : "Add to Home Screen" }

        var steps: [String] {
            switch self {
            case .lock: [
                "Touch and hold your Lock Screen, then tap Customize",
                "Tap Lock Screen, then the area under the clock",
                "Choose Bible from the list and tap the verse widget",
            ]
            case .home: [
                "Touch and hold an empty spot until the apps jiggle",
                "Tap Edit in the top corner, then Add Widget",
                "Search Bible, pick a size and tap Add Widget",
            ]
            }
        }
    }

    let reference: String
    let text: String
    var initialPlace: Place = .lock

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var place: Place = .lock
    /// 1–3 act out the steps, 4 shows the widget in place.
    @State private var step = 1
    @State private var restart = 0

    private var shownStep: Int { reduceMotion ? 4 : step }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                PlacePicker(place: $place)
                    .padding(.top, Spacing.m)
                GuideStage(place: place, step: shownStep, reference: reference, text: text)
                    .padding(.top, Spacing.m + 2)
                stepList
                    .padding(.top, Spacing.m + 2)
            }
            .padding(.horizontal, Spacing.ml)
            .padding(.top, Spacing.ml)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(title: "Done") { dismiss() }
                .padding(.horizontal, Spacing.ml)
                .padding(.top, Spacing.s)
                .padding(.bottom, Spacing.s)
                .background(Color.theme.background.opacity(0.94))
        }
        .background(Color.theme.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.theme.background)
        .onAppear { place = initialPlace }
        .onChange(of: place) { _, _ in
            step = 1
            restart += 1
        }
        .task(id: restart) { await play() }
    }

    private var header: some View {
        HStack {
            Text(place.title)
                .font(.system(.title2, design: .serif).weight(.semibold))
                .foregroundStyle(Color.theme.textPrimary)
                .contentTransition(.opacity)
                .animation(.smooth(duration: 0.2), value: place)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.theme.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(Color.theme.textPrimary.opacity(0.07), in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .padding(.trailing, -4)
            .accessibilityLabel("Close")
        }
    }

    private var stepList: some View {
        VStack(spacing: Spacing.xs + 2) {
            ForEach(Array(place.steps.enumerated()), id: \.offset) { index, line in
                let number = index + 1
                let state: GuideStepRow.State = shownStep == 4 || number < shownStep
                    ? .done : (number == shownStep ? .current : .upcoming)
                Button {
                    step = number
                    restart += 1
                } label: {
                    GuideStepRow(number: number, text: line, state: state)
                }
                .buttonStyle(.plain)
            }
        }
        .animation(.smooth(duration: 0.3), value: shownStep)
    }

    /// Loops the steps every 2.2 s. Restarts from the tapped step.
    private func play() async {
        guard !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(2200))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                step = step >= 4 ? 1 : step + 1
            }
        }
    }
}

// MARK: - Parts

private struct PlacePicker: View {
    @Binding var place: WidgetGuideSheet.Place
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 0) {
            ForEach(WidgetGuideSheet.Place.allCases) { item in
                let isOn = item == place
                Button {
                    withAnimation(.snappy(duration: 0.25)) { place = item }
                } label: {
                    Text(item.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isOn ? Color.theme.textPrimary : Color.theme.textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background {
                            if isOn {
                                Capsule()
                                    .fill(Color.theme.surface)
                                    .shadow(color: Color.theme.cardShadow.opacity(0.12), radius: 3, y: 1)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.theme.textPrimary.opacity(0.07), in: Capsule())
    }
}

private struct GuideStepRow: View {
    enum State { case done, current, upcoming }

    let number: Int
    let text: String
    let state: State

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            ZStack {
                Circle().fill(badgeFill)
                if state == .done {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.bold))
                } else {
                    Text("\(number)")
                        .font(.subheadline.weight(.bold))
                        .monospacedDigit()
                }
            }
            .foregroundStyle(badgeText)
            .frame(width: 26, height: 26)

            Text(text)
                .font(.body)
                .foregroundStyle(Color.theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.sm + 2)
        .padding(.vertical, Spacing.sm)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(state == .current ? Color.theme.card : .clear)
                .shadow(color: Color.theme.cardShadow.opacity(state == .current ? 0.08 : 0), radius: 10, y: 4)
        }
        .opacity(state == .upcoming ? 0.5 : (state == .done ? 0.78 : 1))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Step \(number): \(text)")
    }

    private var badgeFill: Color {
        switch state {
        case .current: Color.theme.accent
        case .done: Color.theme.accentSoft
        case .upcoming: Color.theme.textPrimary.opacity(0.08)
        }
    }

    private var badgeText: Color {
        switch state {
        case .current: Color.theme.onAccent
        case .done: Color.theme.accent
        case .upcoming: Color.theme.textSecondary
        }
    }
}

/// The sky panel with a small iPhone acting out the current step.
private struct GuideStage: View {
    let place: WidgetGuideSheet.Place
    let step: Int
    let reference: String
    let text: String

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0xD7E4F2), Color(hex: 0xE8EEF3), Color(hex: 0xF3F0E9)],
                           startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Color(hex: 0xF0CD8C).opacity(0.45), .clear],
                           center: UnitPoint(x: 0.85, y: 0), startRadius: 0, endRadius: 220)
            MiniPhone {
                switch place {
                case .lock: LockScreenScene(step: step, reference: reference, text: text)
                case .home: HomeScreenScene(step: step, text: text)
                }
            }
            .scaleEffect(0.84, anchor: .top)
            .padding(.top, 14)
        }
        .frame(height: 330, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: Radius.hero, style: .continuous))
        .environment(\.dynamicTypeSize, .large)
        .accessibilityHidden(true)
    }
}

private struct MiniPhone<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ZStack(alignment: .top) {
            content
            Capsule()
                .fill(.black)
                .frame(width: 52, height: 15)
                .padding(.top, 9)
        }
        .frame(width: 166, height: 350)
        .clipShape(RoundedRectangle(cornerRadius: 35, style: .continuous))
        .padding(5)
        .background(Color(hex: 0x1A1A1C), in: RoundedRectangle(cornerRadius: 40, style: .continuous))
        .shadow(color: Color.theme.cardShadow.opacity(0.28), radius: 18, y: 16)
    }
}

private let lockWallpaper = LinearGradient(
    stops: [.init(color: Color(hex: 0x3E5A8C), location: 0),
            .init(color: Color(hex: 0x6D84AE), location: 0.42),
            .init(color: Color(hex: 0xB9A9A0), location: 0.78),
            .init(color: Color(hex: 0xD9B48A), location: 1)],
    startPoint: UnitPoint(x: 0.3, y: 0), endPoint: UnitPoint(x: 0.7, y: 1))

private struct LockScreenScene: View {
    let step: Int
    let reference: String
    let text: String

    var body: some View {
        ZStack(alignment: .top) {
            lockWallpaper
            RadialGradient(colors: [Color(hex: 0xFFD6A0).opacity(0.5), .clear],
                           center: UnitPoint(x: 0.82, y: 0.06), startRadius: 0, endRadius: 140)

            VStack(spacing: 0) {
                Text(Date.now, format: .dateTime.weekday(.wide).month(.wide).day())
                    .font(.system(size: 10, weight: .semibold))
                    .opacity(0.9)
                Text(Date.now, format: .dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .scaleEffect(step <= 3 ? 0.94 : 1)
                slot
                    .padding(.top, 8)
            }
            .foregroundStyle(.white)
            .padding(.top, 34)

            Text("Customize")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color(hex: 0x1C1C1E))
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(.white.opacity(0.92), in: Capsule())
                .scaleEffect(step == 1 ? 1 : 0.8)
                .opacity(step == 1 ? 1 : 0)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 58)

            TouchDot()
                .opacity(step == 1 || step == 2 ? 1 : 0)
                .offset(x: step == 1 ? -2 : 0, y: step == 1 ? 196 : 124)

            WidgetPickerPanel(caption: "BIBLE", name: "Verse")
                .offset(y: step == 3 ? 0 : 140)
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }

    private var slot: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                .foregroundStyle(.white.opacity(0.85))
                .opacity(step == 2 ? 1 : (step == 3 ? 0.5 : 0))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 3) {
                    RibbonShape().fill(.white).frame(width: 5, height: 8)
                    Text(reference.uppercased())
                        .font(.system(size: 8, weight: .bold))
                        .tracking(0.3)
                        .lineLimit(1)
                }
                .opacity(0.85)
                Text(text)
                    .font(.system(size: 10.5, design: .serif))
                    .lineLimit(2)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .opacity(step == 4 ? 1 : 0)
            .scaleEffect(step == 4 ? 1 : 0.92)
        }
        .frame(width: 140, height: 58)
    }
}

private struct HomeScreenScene: View {
    let step: Int
    let text: String

    private let columns = Array(repeating: GridItem(.fixed(30), spacing: 10), count: 4)
    private var jiggles: Bool { (1...3).contains(step) }

    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0x9FB3CF), Color(hex: 0xC7C2B8), Color(hex: 0xD9B892)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)

            VStack(spacing: 14) {
                homeWidget
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(0..<8, id: \.self) { index in
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(.white.opacity(0.4))
                            .frame(width: 30, height: 30)
                            .rotationEffect(.degrees(jiggles ? (index.isMultiple(of: 2) ? -3 : 3) : 0))
                    }
                }
            }
            .frame(width: 150)
            .padding(.top, 52)

            Text("Edit")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color(hex: 0x1C1C1E))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(.white.opacity(0.85), in: Capsule())
                .opacity(step == 2 ? 1 : 0)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)
                .padding(.top, 30)

            TouchDot()
                .opacity(step == 1 || step == 2 ? 1 : 0)
                .offset(x: step == 1 ? 0 : -38, y: step == 1 ? 220 : 36)

            WidgetPickerPanel(caption: "SEARCH WIDGETS", name: "Bible")
                .offset(y: step == 3 ? 0 : 140)
                .frame(maxHeight: .infinity, alignment: .bottom)
        }
    }

    private var homeWidget: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("VERSE OF THE DAY")
                .font(.system(size: 7, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(Color.theme.accent)
            Text(text)
                .font(.system(size: 10, design: .serif))
                .foregroundStyle(Color(hex: 0x2A241C))
                .lineLimit(3)
        }
        .padding(8)
        .frame(width: 150, height: 70, alignment: .topLeading)
        .background(LinearGradient(colors: [Color(hex: 0xD7E4F2), Color(hex: 0xF3F0E9)],
                                   startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(alignment: .topTrailing) {
            RibbonShape().fill(Color(hex: 0x7E2F2B)).frame(width: 6, height: 15).padding(.trailing, 9)
        }
        .opacity(step == 4 ? 1 : 0)
        .scaleEffect(step == 4 ? 1 : 0.9)
    }
}

/// A fingertip with a soft ring, where the user should touch.
private struct TouchDot: View {
    var body: some View {
        Circle()
            .fill(.white.opacity(0.55))
            .frame(width: 32, height: 32)
            .background(Circle().fill(.white.opacity(0.18)).padding(-12))
    }
}

/// The system's widget list sliding up, with the app's entry.
private struct WidgetPickerPanel: View {
    let caption: String
    let name: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(caption)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Color(hex: 0x8A8A8E))
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color(hex: 0x7E2F2B))
                    .frame(width: 26, height: 26)
                    .overlay(alignment: .top) {
                        RibbonShape().fill(Color(hex: 0xFBF3EE)).frame(width: 8, height: 13)
                    }
                Text(name)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x1C1C1E))
                    .lineLimit(1)
                    .fixedSize()
                Spacer(minLength: 4)
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color(hex: 0xE8E8ED))
                    .frame(width: 40, height: 26)
            }
            .padding(6)
            .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Spacer(minLength: 0)
        }
        .padding([.horizontal, .top], 12)
        .frame(height: 120)
        .background(Color(hex: 0xF2F2F7).opacity(0.97),
                    in: UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22, style: .continuous))
    }
}
