import BibleFeedKit
import PhotosUI
import SwiftUI
import UIKit
import WidgetKit

struct RibbonPersonalizeView: View {
    let verse: ScriptureVerse
    let translation: Translation

    @Environment(\.ribbonMotion) private var motion
    @Namespace private var selection
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("ribbon.wallpaperTheme") private var wallpaperTheme: VerseTheme = .dawn
    @AppStorage("ribbon.widgetTheme", store: UserDefaults(suiteName: VerseWidgetStore.groupID))
    private var widgetTheme: VerseTheme = .night
    @AppStorage("ribbon.wallpaperTextScale") private var textScale = 1.0
    @AppStorage("ribbon.wallpaperPosition") private var position = 0.59
    @AppStorage("ribbon.wallpaperReferenceOnly") private var referenceOnly = false

    @State private var showingWidgets = false
    @State private var carouselRevision = 0
    @State private var widgetSize: VersePreviewSize = .medium
    @State private var pickerSelection: PhotosPickerItem?
    @State private var photo: UIImage?
    @State private var usingPhoto = false
    @State private var saving = false
    @State private var panel: PersonalizePanel?
    @State private var problem: PhotoProblem?

    private var reference: String { "\(verse.reference) · \(translation.rawValue)" }

    private var theme: VerseTheme {
        showingWidgets ? widgetTheme : (usingPhoto ? .photo : wallpaperTheme)
    }

    private var themes: [VerseTheme] {
        var options: [VerseTheme] = [.night, .dawn, .sea, .paper, .olive, .dusk]
        if photo != nil && !showingWidgets { options.append(.photo) }
        return options
    }

    private func neighbor(_ offset: Int) -> VerseTheme {
        let index = themes.firstIndex(of: theme) ?? 1
        return themes[(index + offset + themes.count) % themes.count]
    }

    private func wallpaper(_ theme: VerseTheme) -> VerseWallpaper {
        VerseWallpaper(
            quote: verse.text, reference: reference,
            options: WallpaperOptions(textScale: textScale, position: position, referenceOnly: referenceOnly),
            theme: theme, photo: photo
        )
    }

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width, 460)
            ScrollView {
                VStack(spacing: 0) {
                    header
                        .frame(height: 94)
                        .ribbonEntrance()
                    displaySelector
                        .padding(.bottom, 19)
                        .ribbonEntrance(1)
                    preview(width: width)
                        .ribbonEntrance(2)
                    themeArrowBar
                        .ribbonEntrance(3)
                    swatches
                        .id(!motion.isFull && showingWidgets)
                        .transition(.opacity)
                        .ribbonEntrance(3)
                    primaryAction
                        .padding(.top, 12)
                        .ribbonEntrance(4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 18)
                .frame(width: width)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            LinearGradient(colors: [Color(hex: 0xF6F2E9), Color(hex: 0xE7E6DB), Color(hex: 0xF7F3EB)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        }
        .foregroundStyle(Color.ribbonInk)
        .buttonStyle(RibbonPressStyle())
        .tint(.ribbonRed)
        .sheet(item: $panel) { panel in
            panelView(panel)
        }
        .alert(problem?.title ?? "Photos", isPresented: Binding(
            get: { problem != nil }, set: { if !$0 { problem = nil } }
        ), presenting: problem) { failure in
            if failure == .denied, let settings = URL(string: UIApplication.openSettingsURLString) {
                Button("Open Settings") { openURL(settings) }
            }
            Button("Close", role: .cancel) {}
        } message: { failure in
            Text(failure.message)
        }
        .task(id: pickerSelection) {
            guard let item = pickerSelection else { return }
            defer { if pickerSelection == item { pickerSelection = nil } }
            do {
                let image = try await WallpaperPhotos.load(item)
                try Task.checkCancellation()
                withAnimation(motion.fade) {
                    photo = image
                    usingPhoto = true
                    carouselRevision += 1
                }
            } catch {
                if !Task.isCancelled { problem = .load }
            }
        }
        .onChange(of: widgetTheme) {
            WidgetCenter.shared.reloadTimelines(ofKind: "VerseOfTheDay")
        }
    }

    private var header: some View {
        HStack {
            Text("Personalize")
                .font(.ribbonSerif(35, weight: .semibold))
                .tracking(-1.8)
            Spacer()
            Button {
                panel = showingWidgets ? .widgetSettings : .wallpaperSettings
            } label: {
                RibbonIcon("sliders")
                    .frame(width: 45, height: 45)
                    .background(.white.opacity(0.68), in: Circle())
            }
            .accessibilityLabel(showingWidgets ? "Widget settings" : "Wallpaper settings")
            if !FeatureFlags.personalizeTab {
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly).frame(width: 44, height: 44)
                    .accessibilityIdentifier("personalize.close")
            }
        }
    }

    private var displaySelector: some View {
        HStack(spacing: 4) {
            segment("Wallpaper", icon: "lock", selected: !showingWidgets) { showingWidgets = false }
            segment("Widgets", icon: "grid", selected: showingWidgets) { showingWidgets = true }
        }
        .padding(4)
        .background(Color(hex: 0xE8E2D7), in: Capsule())
    }

    private func segment(_ title: String, icon: String? = nil, selected: Bool,
                         action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(motion.gentle) { action() }
        } label: {
            HStack(spacing: 5) {
                if let icon { RibbonIcon(icon, size: 19) }
                Text(title).font(.system(size: icon == nil ? 12 : 15, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            .foregroundStyle(selected ? Color.ribbonRed : Color.ribbonMuted)
            .frame(maxWidth: .infinity, minHeight: 41)
            .background {
                if selected {
                    let capsule = Capsule().fill(Color.ribbonPaper)
                        .shadow(color: .black.opacity(0.08), radius: 2, y: 1.5)
                    if motion.isFull {
                        capsule.matchedGeometryEffect(id: icon == nil ? "size" : "display", in: selection)
                    } else {
                        capsule.transition(.opacity)
                    }
                }
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func preview(width: CGFloat) -> some View {
        ZStack {
            if showingWidgets {
                VStack(spacing: 16) {
                    VerseWidgetPreview(size: widgetSize, theme: theme, quote: verse.text,
                                       reference: reference, width: width * 0.84)
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 24).onEnded { gesture in
                                let delta = gesture.translation
                                guard abs(delta.width) > abs(delta.height) * 1.25, abs(delta.width) > 32 else { return }
                                select(neighbor(delta.width < 0 ? 1 : -1))
                            }
                        )
                    HStack(spacing: 1) {
                        ForEach(VersePreviewSize.allCases, id: \.self) { size in
                            segment(size.rawValue, selected: widgetSize == size) {
                                widgetSize = size
                            }
                        }
                    }
                    .padding(4)
                    .background(Color(hex: 0xE8E2D7), in: Capsule())
                }
                .transition(previewTransition)
            } else {
                WallpaperCarousel(width: width, current: theme, themes: themes, wallpaper: wallpaper,
                                  choose: select, openPreview: { panel = .preview })
                    // A non-adjacent swatch is a cut to a new set of devices.
                    // Reduce Motion uses a crossfade for every change.
                    .id(motion.isFull ? "set-\(carouselRevision)" : theme.rawValue)
                    .transition(previewTransition)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: width * 0.915)
    }

    private var previewTransition: AnyTransition {
        motion.isFull ? .scale(scale: 0.96).combined(with: .opacity) : .opacity
    }

    private var themeArrowBar: some View {
        HStack(spacing: 4) {
            Button { select(neighbor(-1)) } label: {
                RibbonIcon("back", size: 16).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Previous theme")
            Text(theme.title)
                .contentTransition(.opacity)
                .accessibilityIdentifier("theme.name")
                .font(.ribbonSerif(19, weight: .semibold))
                .foregroundStyle(Color.ribbonInk)
                .frame(minWidth: 80)
            Button { select(neighbor(1)) } label: {
                RibbonIcon("next", size: 16).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Next theme")
        }
        .padding(.top, 3)
        .foregroundStyle(Color.ribbonMuted)
        .transaction { if !motion.isFull { $0.animation = nil } }
    }

    private var swatches: some View {
        HStack(spacing: 0) {
            ForEach(VerseTheme.allCases.filter { $0 != .photo }, id: \.self) { option in
                Button { select(option) } label: {
                    swatch(option).frame(maxWidth: .infinity, minHeight: 48)
                }
                .accessibilityLabel(option.title)
                .accessibilityAddTraits(theme == option ? .isSelected : [])
            }
            if !showingWidgets {
                PhotosPicker(selection: $pickerSelection, matching: .images) {
                    Group {
                        if pickerSelection != nil {
                            ProgressView()
                        } else if usingPhoto {
                            swatch(.photo)
                        } else {
                            RibbonIcon("pic", size: 21)
                                .foregroundStyle(Color.ribbonMuted)
                                .frame(width: 38, height: 38)
                                .overlay(Circle().strokeBorder(Color.ribbonMuted, style: StrokeStyle(lineWidth: 1, dash: [3])))
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 48)
                }
                .accessibilityLabel(usingPhoto ? "Replace photo" : "Choose a photo")
            }
        }
    }

    private func swatch(_ option: VerseTheme) -> some View {
        VerseBackdrop(theme: option, photo: photo)
            .frame(width: 38, height: 38)
            .clipShape(Circle())
            .overlay(Circle().stroke(.white.opacity(0.6), lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
            .overlay {
                if theme == option {
                    let ring = Circle().stroke(Color.ribbonRed, lineWidth: 2)
                        .frame(width: 44, height: 44)
                        .allowsHitTesting(false)
                    if motion.isFull {
                        ring.matchedGeometryEffect(id: "swatch", in: selection)
                    } else {
                        ring.transition(.opacity)
                    }
                }
            }
    }

    private func select(_ option: VerseTheme) {
        guard option != theme else { return }
        withAnimation(motion.spring) {
            if showingWidgets {
                widgetTheme = option
            } else {
                if option != neighbor(1) && option != neighbor(-1) {
                    carouselRevision += 1
                }
                usingPhoto = option == .photo
                if !usingPhoto { wallpaperTheme = option }
            }
        }
    }

    private var primaryAction: some View {
        Button {
            if showingWidgets {
                panel = widgetSize.isLockScreen ? .lockGuide : .homeGuide
            } else {
                save()
            }
        } label: {
            HStack(spacing: 7) {
                if saving { ProgressView().tint(.white) }
                Text(showingWidgets ? "How to add widget" : saving ? "Saving…" : "Save to Photos")
                    .font(.headline)
                    .contentTransition(.opacity)
                if !saving { RibbonIcon("arrow", size: 20) }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 53)
            .background(Color.ribbonRed, in: Capsule())
        }
        .disabled(saving || pickerSelection != nil)
    }

    private func save() {
        let design = wallpaper(theme)
        saving = true
        Task {
            defer { saving = false }
            do {
                try await WallpaperPhotos.save(design)
                panel = .saved
            } catch WallpaperPhotos.Failure.denied {
                problem = .denied
            } catch WallpaperPhotos.Failure.restricted {
                problem = .restricted
            } catch {
                problem = .save
            }
        }
    }
}

private enum PersonalizePanel: String, Identifiable {
    case wallpaperSettings = "Customize wallpaper"
    case widgetSettings = "Widget settings"
    case preview = "Wallpaper preview"
    case homeGuide = "Home Screen widget"
    case lockGuide = "Lock Screen widget"
    case saved = "Saved to Photos"

    var id: String { rawValue }
}

private enum PhotoProblem {
    case denied, restricted, load, save

    var title: String {
        switch self {
        case .denied, .restricted: "Photos access"
        case .load: "Couldn’t open this photo"
        case .save: "Couldn’t save wallpaper"
        }
    }

    var message: String {
        switch self {
        case .denied: "Allow Ribbon to add photos in Settings, then try again."
        case .restricted: "This device restricts adding photos to the library."
        case .load: "Select a different photo or try again after the original downloads."
        case .save: "Check available storage and Photos access, then try again."
        }
    }
}

private extension RibbonPersonalizeView {
    func panelView(_ current: PersonalizePanel) -> some View {
        NavigationStack {
            Group {
                switch current {
                case .preview:
                    wallpaper(theme)
                        .aspectRatio(402 / 874, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: 24))
                        .padding()
                        .accessibilityLabel("\(theme.title), \(reference). \(verse.text)")
                case .wallpaperSettings:
                    wallpaperSettings
                case .widgetSettings:
                    widgetSettings
                case .homeGuide:
                    instructions([
                        "Touch and hold an empty area of the Home Screen.",
                        "Tap Edit, then Add Widget. Search for Ribbon.",
                        "Swipe to the \(widgetSize.rawValue.lowercased()) widget, tap Add Widget, then Done."
                    ])
                case .lockGuide:
                    instructions([
                        "Touch and hold your Lock Screen. Tap Customize and select Lock Screen.",
                        widgetSize == .inline
                            ? "Tap the date above the clock, then select Ribbon."
                            : "Tap Add Widgets below the clock. Choose Ribbon and tap the rectangular widget.",
                        "Close the widget gallery and tap Done."
                    ])
                case .saved:
                    instructions([
                        "Open Photos and select the saved wallpaper.",
                        "Tap Share, then Use as Wallpaper.",
                        "Adjust the crop and tap Add to finish setting up your Lock Screen."
                    ])
                }
            }
            .navigationTitle(current.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if current == .saved {
                    ToolbarItem(placement: .topBarLeading) {
                        PhotoSaveConfirmation()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { panel = nil }
                }
            }
        }
        .tint(.ribbonRed)
        .presentationDetents(current == .preview || current == .wallpaperSettings ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
    }

    var wallpaperSettings: some View {
        Form {
            Section {
                WallpaperDevice(wallpaper: wallpaper(theme), width: 138, emphasis: 1)
                    .animation(motion.fade, value: referenceOnly)
                    .animation(motion.fade, value: usingPhoto)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .listRowBackground(Color.clear)
            Section {
                Toggle("Reference only", isOn: $referenceOnly)
                if !referenceOnly {
                    VStack(alignment: .leading) {
                        Text("Verse text size")
                        Slider(value: $textScale, in: 0.8...1.25, step: 0.05)
                            .accessibilityLabel("Verse text size")
                            .accessibilityValue(textScale.formatted(.percent))
                    }
                }
                VStack(alignment: .leading) {
                    Text("Card position")
                    Slider(value: $position, in: 0.44...0.7, step: 0.01)
                        .accessibilityLabel("Card position")
                        .accessibilityValue(position.formatted(.percent))
                }
            } footer: {
                Text("Long verses shrink to fit. If the complete verse still doesn’t fit, the wallpaper shows its reference.")
            }
            if photo != nil {
                Section {
                    Toggle("Use my photo", isOn: $usingPhoto)
                    Button("Remove from preview", role: .destructive) {
                        usingPhoto = false
                        photo = nil
                    }
                } footer: {
                    Text("Your selected photo stays in this session. Removing it here leaves the original in Photos.")
                }
            }
            Button("Reset layout") {
                withAnimation(motion.isFull ? motion.gentle : nil) {
                    textScale = 1
                    position = 0.59
                    referenceOnly = false
                }
            }
        }
    }

    var widgetSettings: some View {
        Form {
            Section {
                Picker("Preview size", selection: $widgetSize) {
                    ForEach(VersePreviewSize.allCases, id: \.self) { size in
                        Text(size.rawValue).tag(size)
                    }
                }
                Picker("Theme", selection: $widgetTheme) {
                    ForEach(themes, id: \.self) { option in
                        Text(option.title).tag(option)
                    }
                }
            } footer: {
                Text("The theme updates your Home Screen widget. iOS controls the appearance of Lock Screen widgets. Choose the size when adding a widget.")
            }
        }
    }

    func instructions(_ steps: [String]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 23) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 13) {
                        Text("\(index + 1)")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 29, height: 29)
                            .background(Color.ribbonRed, in: Circle())
                        Text(step)
                            .font(.ribbonSerif(18))
                            .foregroundStyle(Color.ribbonInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(24)
        }
        .background(Color.ribbonCream)
    }
}

/// Only the successful PhotoKit path presents this sheet. The title stays
/// visible while the decorative acknowledgment fades without delaying Done.
private struct PhotoSaveConfirmation: View {
    @Environment(\.ribbonMotion) private var motion
    @State private var visible = true

    var body: some View {
        if visible {
            RibbonDrawnCheck(size: 19)
                .foregroundStyle(.white)
                .frame(width: 29, height: 29)
                .background(Color.ribbonSage, in: Circle())
                .accessibilityHidden(true)
                .transition(.opacity)
                .task {
                    do { try await Task.sleep(for: .seconds(1.6)) } catch { return }
                    withAnimation(motion.fade) { visible = false }
                }
        }
    }
}
