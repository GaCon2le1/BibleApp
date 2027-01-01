import SwiftUI
import os
import BibleFeedKit

struct RibbonReader: View {
    let state: UserState
    let verseID: String
    let startSpeaking: Bool
    let continuing: Bool
    let initialEdition: Translation?

    @Environment(ScriptureStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("ribbon.reader.font") private var fontSize = 20.0
    @AppStorage("ribbon.reader.night") private var night = false
    @AppStorage("ribbon.reader.autoplay") private var autoplay = false
    @AppStorage("ribbon.reader.focus") private var autoFocus = true
    private let audio = AudioPlayer.shared
    @State private var panel: ChapterPanel?
    @State private var manualScroll = false
    @State private var scrollRequest = 0
    @State private var selectedForTools: ScriptureVerse?
    private var immersive: Bool { followsRecording && audio.chapterImmersive }
    @State private var waveform: ChapterWaveform?
    @State private var toolsHidden = false
    @State private var interaction = 0
    @State private var isScrubbing = false
    @State private var sleepSheet = false
    @State private var playlistTarget: PlaylistTrack?
    @State private var shelf: ChapterShelf?
    @State private var narrator = ChapterNarrator()
    private struct ReadingPage {
        let lines: [ScriptureVerse]
        var focus: ScriptureVerse
        let edge: Edge?
        var jump: String
    }

    @State private var page: ReadingPage?
    private var selected: ScriptureVerse? { page?.focus }
    private var verses: [ScriptureVerse] { page?.lines ?? [] }
    private var isCurrentChapter: Bool {
        guard audio.playlist == nil, audio.isFullChapter, let selected else { return false }
        return audio.chapter == ChapterRecording(selected)
    }
    private var followsRecording: Bool { isCurrentChapter && !audio.chapterFailed }
    private var speakingID: String? {
        guard followsRecording else { return narrator.speakingID }
        guard audio.chapterTimingsReady(verses.count),
              let number = audio.spokenVerseNumber else { return nil }
        return verses.first { $0.number == number }?.id
    }

    @State private var browser: BibleBrowserRoute?
    @State private var editingNote: ScriptureVerse?
    @State private var showPreferences = false
    @State private var unavailable = false
    // Keep scrolling updates local to the progress strip. Invalidating the
    // chapter while SwiftUI resolves a scroll target can cause a layout loop.
    @Observable fileprivate final class ReadingProgress {
        var fraction: CGFloat = 0
    }
    @State private var progress = ReadingProgress()

    private struct FocusSession: Equatable {
        let chapterID: String
        let interaction: Int
    }

    private var focusSession: FocusSession? {
        guard autoFocus, motion.isFull, !voiceOver, !manualScroll, panel == nil, browser == nil, scenePhase == .active, followsRecording,
              audio.isPlaying, !audio.isBuffering, !isScrubbing, audio.quietSeconds == 0,
              shelf == nil, !sleepSheet, !showPreferences, editingNote == nil, let chapter = audio.chapter else { return nil }
        return FocusSession(chapterID: chapter.id, interaction: interaction)
    }

    private var activeWaveform: ChapterWaveform? {
        waveform?.id == audio.chapter?.id ? waveform : nil
    }

    private func revealTools() {
        guard isCurrentChapter else { return }
        interaction += 1
        toolsHidden = false
    }

    private var books: [ScriptureBook] {
        library.books(for: selected?.translation ?? state.preferredTranslation)
    }
    private var ink: Color { immersive ? .prayerIvory : night ? Color(hex: 0xEDE6D6) : .ribbonInk }
    private var muted: Color { immersive ? .prayerGold : night ? Color(hex: 0xD8CFBD) : .ribbonMuted }
    private var accent: Color { immersive ? .prayerGold : night ? Color(hex: 0xF2B09A) : .ribbonRed }

    var body: some View {
        VStack(spacing: 0) {
            if let page {
                if !toolsHidden { header(page.focus) }
                if immersive {
                    ImmersiveChapter(verses: page.lines, focused: toolsHidden, play: playVerse, repeatVerse: repeatVerse)
                } else {
                    readingViewport(page)
                        .overlay(alignment: .bottom) {
                            if manualScroll && followsRecording {
                                Button("Back to current verse", systemImage: "waveform", action: followCurrent)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(night ? Color.ribbonInk : .white)
                                    .padding(.horizontal, 18).frame(minHeight: 44)
                                    .background(accent, in: Capsule())
                                    .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                                    .padding(.bottom, 10)
                                    .accessibilityIdentifier("chapter.follow")
                            }
                        }
                }
                if isCurrentChapter, let recording = audio.chapter {
                    if !toolsHidden {
                        ChapterAudioBar(audio: audio, night: night, immersive: immersive, total: page.lines.count,
                                        waveform: activeWaveform, panel: $panel, scrubbing: $isScrubbing,
                                        sleep: { sleepSheet = true }, queue: { shelf = .queue },
                                        downloads: { shelf = .downloads },
                                        follow: followCurrent, preferences: { showPreferences = true },
                                        readWithVoice: readSelectedVerse)
                            .id(recording.id)
                            .transition(.opacity)
                    }
                } else {
                    verseTools(page.focus)
                }
            } else {
                ContentUnavailableView {
                    Label("Chapter unavailable", systemImage: "book.closed")
                } actions: {
                    Button("Go back") { dismiss() }
                }
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(ink)
        .background {
            if immersive {
                PrayerLandscape(scene: audio.chapterScene, dimmed: false,
                                active: audio.isPlaying && panel == nil && audio.quietSeconds == 0)
                    .ignoresSafeArea()
            } else {
                (night ? Color(hex: 0x211E1E) : Color(hex: 0xFFFAF0)).ignoresSafeArea()
            }
        }
        .overlay {
            if toolsHidden {
                Color.clear.contentShape(.rect).onTapGesture { revealTools() }
                    .accessibilityElement().accessibilityLabel("Show controls")
                    .accessibilityIdentifier("chapter.reveal")
            }
        }
        .statusBarHidden(toolsHidden)
        .preferredColorScheme(immersive || night ? .dark : .light)
        .animation(motion.fade, value: immersive)
        .animation(motion.isFull ? .easeInOut(duration: 0.32) : nil, value: toolsHidden)
        .simultaneousGesture(TapGesture().onEnded { if !toolsHidden { interaction += 1 } })
        .task(id: audio.chapter?.id) {
            isScrubbing = false
            manualScroll = false
            panel = nil
            waveform = nil
            guard let id = audio.chapter?.id else { return }
            let loaded = await ChapterWaveform.load(id)
            guard !Task.isCancelled, audio.chapter?.id == id else { return }
            waveform = loaded
        }
        .task(id: focusSession) {
            // Re-arm on user input, not on verse changes or playhead ticks.
            guard let session = focusSession else { toolsHidden = false; return }
            do { try await Task.sleep(for: .seconds(7)) } catch { return }
            guard !Task.isCancelled, session == focusSession else { return }
            toolsHidden = true
        }
        .task {
            let target = continuing ? audio.chapter?.firstVerseID ?? verseID : verseID
            let edition = continuing ? Translation.kjv : (initialEdition ?? state.preferredTranslation)
            guard selected == nil, await library.prepare(target.hasPrefix("CPDV.") ? .cpdv : edition),
                  !Task.isCancelled, let verse = library.verse(target, translation: edition) else { return }
            load(verse, preservingAudio: continuing)
            if startSpeaking {
                if isCurrentChapter { audio.resume(); followCurrent() }
                else { listen() }
            }
        }
        .onDisappear { narrator.stop() }
        .onChange(of: audio.chapterFailed) { _, failed in
            if failed { panel = nil; revealTools() }
        }
        .sheet(item: $playlistTarget) { PlaylistDestination(tracks: [$0]) }
        .sheet(item: $shelf) { section in
            ChapterLibrary(section, focus: selected.flatMap { ChapterRecording($0) }?.firstVerseID) { recording in
                guard let first = library.verse(recording.firstVerseID, translation: .kjv) else { return }
                audio.playChapter(recording, fromBeginning: section == .queue)
                load(first, preservingAudio: true)
            }
        }
        .sheet(isPresented: $sleepSheet) { ChapterSleepView() }
        .sheet(item: $panel, onDismiss: {
            if let selectedForTools { note(selectedForTools); self.selectedForTools = nil }
        }) { selected in
            ChapterAudioPanel(panel: selected, verses: verses, follow: followCurrent, state: state,
                              editNote: { selectedForTools = $0 })
        }
        .onChange(of: audio.chapter) { previous, next in
            // Manual navigation already changed the page. Only follow an automatic
            // transition when the listener was actually reading the old recording.
            guard audio.playlist == nil, let selected, let previous, previous == ChapterRecording(selected),
                  let next, audio.isFullChapter,
                  let first = library.verse(next.firstVerseID, translation: .kjv) else { return }
            load(first, from: .trailing, preservingAudio: true)
        }
        .onChange(of: audio.isPlaying) { _, playing in
            if playing { narrator.stop() }
        }
        .onChange(of: speakingID) { _, id in
            guard let id, let speaking = verses.first(where: { $0.id == id }) else {
                if followsRecording, !manualScroll, audio.finishedChapter == nil { page?.jump = "top" }
                return
            }
            if followsRecording {
                // Keep the tools on the spoken verse without adding every seek to reading history.
                page?.focus = speaking
            } else {
                select(speaking)
            }
            if !manualScroll { page?.jump = id }
        }
        .sheet(item: $browser) { route in
            if let selected {
                BibleBrowser(translation: selected.translation, route: route, current: selected) { id in
                    browser = nil
                    if let verse = library.verse(id, translation: selected.translation) { load(verse) }
                }
            }
        }
        .sheet(item: $editingNote) { verse in
            BibleNoteEditor(verse: verse, initial: state.notes[verse.id] ?? "") { value in
                state.setNote(value, for: verse.id)
            }
        }
        .sheet(isPresented: $showPreferences) {
            BibleReaderSettings(size: $fontSize, night: $night)
                .presentationDetents([.medium, .large])
        }
        .alert("Verse unavailable", isPresented: $unavailable) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("There is no matching passage in this edition. Choose another book or translation.")
        }
    }

    private func header(_ verse: ScriptureVerse) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 4) {
                Button { dismiss() } label: {
                    Group {
                        if isCurrentChapter {
                            Image(systemName: "chevron.down").font(.headline)
                        } else {
                            RibbonIcon("back")
                        }
                    }
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(width: 45, height: 45)
                    .contentShape(.rect)
                }
                .accessibilityLabel("Back")
                .accessibilityHint(isCurrentChapter ? "Minimize the player and keep listening" : "")
                .accessibilityIdentifier(isCurrentChapter ? "chapter.minimize" : "reader.back")
                if followsRecording {
                    Button {
                        audio.chapterImmersive.toggle()
                        followCurrent()
                    } label: {
                        Image(systemName: immersive ? "book" : "photo")
                            .font(.title3).dynamicTypeSize(...DynamicTypeSize.xxxLarge).frame(width: 44, height: 44)
                            .background(ink.opacity(0.07), in: Circle()).contentShape(.circle)
                    }
                    .accessibilityLabel(immersive ? "Read along" : "Immersive")
                    .accessibilityIdentifier("chapter.mode")
                }
                Menu {
                    Button("Choose a book", systemImage: "books.vertical") { browse(.search) }
                    Button("Choose a chapter", systemImage: "square.grid.2x2") { browse(.chapters(verse.book)) }
                    Section("Translation") {
                        BibleTranslationChoices(selected: verse.translation) { changeEdition(verse, to: $0) }
                    }
                    if verse.translation == .kjv {
                        Section("Audio") {
                            if followsRecording {
                                Button("Previous audio chapter", systemImage: "backward.end.fill") { playAdjacent(-1) }
                                    .disabled(adjacent(to: verse, direction: -1) == nil)
                                Button("Next audio chapter", systemImage: "forward.end.fill") { playAdjacent(1) }
                                    .disabled(adjacent(to: verse, direction: 1) == nil)
                            }
                            if let recording = ChapterRecording(verse) {
                                chapterActions(recording)
                            }
                            Toggle("Focus Mode", systemImage: "text.viewfinder", isOn: $autoFocus)
                            Toggle("Autoplay next chapter", systemImage: "infinity", isOn: $autoplay)
                            Button("Read from verse \(verse.number) with iOS voice",
                                   systemImage: "speaker.wave.2", action: readSelectedVerse)
                        }
                    }
                } label: {
                    VStack(spacing: 2) {
                        if followsRecording && !typeSize.isAccessibilitySize {
                            Text(audio.localChapterID == audio.chapter?.firstVerseID ? "KJV · OFFLINE" : "KING JAMES VERSION").font(.caption2.bold()).tracking(0.9)
                                .foregroundStyle(accent).lineLimit(1).minimumScaleFactor(0.65)
                        }
                        Text(verse.chapterTitle)
                            .font(.ribbonSerif(18, weight: .medium))
                            .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.7)
                        if !followsRecording {
                            HStack(spacing: 4) {
                                Text(verse.translation.rawValue).font(.footnote.weight(.semibold))
                                RibbonIcon("down", size: 14)
                            }.foregroundStyle(muted)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityLabel(verse.chapterTitle + ", " + verse.translation.rawValue)
                .accessibilityValue(followsRecording && audio.localChapterID != nil ? "Offline" : "")
                .accessibilityIdentifier("reader.chapter")
                // Restart the focus delay on touch-down, before the menu takes over taps.
                .simultaneousGesture(LongPressGesture(minimumDuration: 0).onEnded { _ in
                    interaction += 1
                })
                if followsRecording {
                    Button {
                        manualScroll = false
                        toolsHidden = true
                    } label: {
                        Image(systemName: "viewfinder").font(.title3)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .frame(width: 44, height: 44).background(ink.opacity(0.07), in: Circle()).contentShape(.rect)
                    }
                    .accessibilityLabel("Hide controls").accessibilityIdentifier("chapter.focus")
                    .disabled(voiceOver)
                } else {
                    if let chapter = ChapterRecording(verse) {
                        ChapterSaveButton(id: chapter.firstVerseID, tint: accent, iconOnly: true) { shelf = .downloads }
                    }
                    Button { showPreferences = true } label: {
                        Text("Aa").font(.headline).frame(width: 48, height: 45)
                    }.accessibilityLabel("Reading preferences")
                }
                Button {
                    withAnimation(motion.gentle) { listen() }
                } label: {
                    Group {
                        if isCurrentChapter {
                            Image(systemName: "xmark.circle.fill").font(.title2).dynamicTypeSize(...DynamicTypeSize.xxxLarge).foregroundStyle(accent)
                        } else if narrator.speakingID != nil {
                            RibbonIcon("pause")
                        } else if verse.translation == .kjv {
                            Image(systemName: "headphones").font(.title3.weight(.medium))
                        } else {
                            RibbonIcon("speaker")
                        }
                    }
                    .frame(width: 45, height: 45)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(listenLabel(verse))
            }
            .padding(.horizontal, 16)
            GeometryReader { geometry in
                muted.opacity(0.17)
                    .overlay(alignment: .leading) {
                        accent.frame(width: geometry.size.width * progress.fraction)
                    }
            }
            .frame(height: followsRecording ? 0 : 2).opacity(followsRecording ? 0 : 1)
        }
        .padding(.top, 5)
        .buttonStyle(RibbonPressStyle())
    }

    @ViewBuilder private func chapterActions(_ item: ChapterRecording) -> some View {
        let files = ChapterDownloads.shared
        let id = item.firstVerseID
        if files.saved[id] != nil {
            Button("Downloaded · Manage", systemImage: "checkmark.circle") { shelf = .downloads }
        } else if files.pending.contains(id) {
            Button("Downloading…", systemImage: "arrow.down.circle") { shelf = .downloads }
        } else {
            Button("Download chapter", systemImage: "arrow.down.circle") {
                files.download([id])
                shelf = .downloads
            }
        }
        if !isCurrentChapter && !audio.chapterQueue.ids.contains(id) {
            Button("Add to queue", systemImage: "text.badge.plus") { audio.chapterQueue.add(id) }
        }
        if FeatureFlags.personalPlaylists {
            Button("Add to playlist", systemImage: "text.badge.plus") { playlistTarget = PlaylistTrack(.chapter, id) }
        }
        Button("Audio queue", systemImage: "list.bullet") { shelf = .queue }
        if isCurrentChapter, let next = audio.upNext {
            Button("Play \(next.title) now", systemImage: "forward.fill") {
                audio.playChapter(next, fromBeginning: true)
            }
        }
    }

    private func followCurrent() {
        manualScroll = false
        page?.jump = speakingID ?? "top"
        scrollRequest += 1
        revealTools()
    }

    private func playVerse(_ verse: ScriptureVerse) {
        guard audio.chapter == ChapterRecording(verse) else { return }
        guard audio.chapterTimingsReady(verses.count) else { panel = .verses; return }
        audio.playChapterVerse(verse.number, total: verses.count)
        followCurrent()
    }

    private func repeatVerse(_ verse: ScriptureVerse) {
        guard audio.chapter == ChapterRecording(verse) else { return }
        panel = .loop(verse.number)
    }

    private func listenLabel(_ verse: ScriptureVerse) -> String {
        if isCurrentChapter { return "Close chapter audio" }
        if narrator.speakingID != nil { return "Stop reading" }
        return verse.translation == .kjv ? "Listen to KJV chapter" : "Read aloud"
    }

    private func listen() {
        guard let selected else { return }
        if isCurrentChapter || narrator.speakingID != nil {
            stopListening()
        } else if let recording = ChapterRecording(selected) {
            audio.playChapter(recording)
        } else {
            readSelectedVerse()
        }
    }

    private func readSelectedVerse() {
        guard let selected else { return }
        if isCurrentChapter { audio.stopChapter() }
        narrator.start(verses, at: selected.id)
    }

    private func stopListening() {
        narrator.stop()
        if isCurrentChapter { audio.stopChapter() }
    }

    // Replace the scrolling region only. Changing the selected verse preserves
    // both the chapter's identity and the user's scroll position.
    private func readingViewport(_ page: ReadingPage) -> some View {
        let verse = page.focus
        let turnEdge = page.edge
        let chapterID = "\(verse.translation.rawValue).\(verse.book).\(verse.chapter)"
        let transition: AnyTransition = motion.isFull
            ? turnEdge.map { .push(from: $0) } ?? .opacity : .opacity
        let animation = Animation.timingCurve(0.215, 0.61, 0.355, 1, duration: 0.30)
        return ZStack {
            pages(page)
                .id(chapterID)
                .transition(transition)
        }
        .clipped()
        .animation(turnEdge == nil ? motion.fade : motion.animation(animation), value: chapterID)
    }

    private func pages(_ page: ReadingPage) -> some View {
        let verse = page.focus
        let previous = adjacent(to: verse, direction: -1)
        let next = adjacent(to: verse, direction: 1)
        let saved = state.savedSet
        let highlights = Set(state.highlightIDs)
        let notes = state.notes
        let spoken = speakingID
        let listening = followsRecording && audio.isPlaying && scenePhase == .active
        let focusID = listening ? spoken : verse.id
        return ScrollViewReader { proxy in
            ScrollView {
                // Measure the chapter once so a seek to a distant verse has
                // a stable position, including while the audio bar animates.
                VStack(alignment: .leading, spacing: followsRecording ? 0 : 11) {
                    chapterHeading(verse, title: page.lines.first?.psalmHeading)
                        .padding(.top, 24)
                        .id("top")
                    ForEach(page.lines) { line in
                        Group {
                            if followsRecording {
                                ListeningVerse(verse: line, active: line.id == spoken, accent: accent,
                                               night: night, size: fontSize, saved: saved.contains(line.id),
                                               marked: highlights.contains(line.id), annotated: notes[line.id] != nil,
                                               play: { playVerse(line) }, repeatVerse: { repeatVerse(line) })
                            } else {
                                BibleVerseLine(verse: line, selected: line.id == focusID, speaking: line.id == spoken,
                                               listening: listening && spoken != nil,
                                               saved: saved.contains(line.id), marked: highlights.contains(line.id),
                                               annotated: notes[line.id] != nil, night: night, size: fontSize) {
                                    if toolsHidden { revealTools(); return }
                                    narrator.stop()
                                    select(line)
                                }
                                .contextMenu {
                                    Button(saved.contains(line.id) ? "Remove bookmark" : "Save",
                                           systemImage: "bookmark") { state.toggleSaved(line.id) }
                                    Button(highlights.contains(line.id) ? "Remove highlight" : "Highlight",
                                           systemImage: "highlighter") { state.toggleHighlight(line.id) }
                                    Button("Note", systemImage: "square.and.pencil") { note(line) }
                                    ShareLink(item: line.shareText)
                                }
                            }
                        }
                        .id(line.id)
                    }
                    ornament
                    HStack {
                        Button { turn(previous) } label: {
                            Label("Previous", systemImage: "chevron.left")
                        }
                        .disabled(previous == nil)
                        Spacer()
                        Button { turn(next) } label: {
                            HStack { Text("Next"); Image(systemName: "chevron.right") }
                        }
                        .disabled(next == nil)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(minHeight: 44)
                }
                .padding(.horizontal, followsRecording ? 18 : 28)
                .padding(.bottom, followsRecording ? 64 : 24)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .mask {
                if followsRecording {
                    VStack(spacing: 0) {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 12)
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 28)
                    }
                } else { Color.black }
            }
            .onScrollPhaseChange { _, phase in
                if phase == .interacting {
                    if followsRecording && audio.chapterTimingsReady(verses.count) { manualScroll = true }
                    revealTools()
                }
            }
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                let bottom = geo.contentOffset.y + geo.containerSize.height
                return min(1, max(0, bottom / max(1, geo.contentSize.height)))
            } action: { _, value in
                guard selected?.book == verse.book, selected?.chapter == verse.chapter else { return }
                progress.fraction = value
            }
            .task(id: "\(page.jump).\(scrollRequest)") {
                let jump = page.jump
                await Task.yield()
                guard !Task.isCancelled, !manualScroll else { return }
                let follow = motion.isFull && spoken == jump
                let scroll = Animation.timingCurve(0.22, 0.65, 0.29, 1, duration: 0.46)
                withAnimation(follow ? scroll : nil) {
                    proxy.scrollTo(jump, anchor: jump == "top" ? .top : UnitPoint(x: 0.5, y: 0.39))
                }
            }
            .simultaneousGesture(DragGesture(minimumDistance: 32).onEnded { gesture in
                let dx = gesture.translation.width
                guard abs(dx) > 70, abs(dx) > abs(gesture.translation.height) * 2 else { return }
                turn(dx < 0 ? next : previous)
            })
        }
    }

    private func chapterHeading(_ verse: ScriptureVerse, title: String?) -> some View {
        VStack(spacing: 10) {
            if !followsRecording, let book = books.first(where: { $0.id == verse.book }) {
                Text("\(book.name.uppercased())  ·  \(book.testament.uppercased()) TESTAMENT")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(1.5).foregroundStyle(accent)
            }
            if !followsRecording {
                Text(verse.chapterTitle)
                    .font(.ribbonSerif(36, weight: .semibold))
                    .tracking(-1.6)
                    .accessibilityAddTraits(.isHeader)
                ornament
            }
            if let title {
                Text(title).font(.ribbonSerif(17.6)).italic().foregroundStyle(muted)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.bottom, 9)
    }

    private var ornament: some View {
        HStack(spacing: 8) {
            Capsule().frame(width: 56, height: 1)
            RibbonIcon("leaf", size: 22)
            Capsule().frame(width: 56, height: 1)
        }
        .foregroundStyle(Color.ribbonGold)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func verseTools(_ verse: ScriptureVerse) -> some View {
        let saved = state.savedSet.contains(verse.id)
        let highlight = state.highlightIDs.contains(verse.id)
        return VStack(spacing: 0) {
            Divider()
            HStack(spacing: 0) {
                Button { state.toggleSaved(verse.id) } label: {
                    tool(saved ? "Saved" : "Save", "save", enabled: saved)
                }
                Button { state.toggleHighlight(verse.id) } label: {
                    tool("Highlight", "edit", enabled: highlight)
                }
                Button { note(verse) } label: {
                    tool("Note", "note", enabled: state.notes[verse.id] != nil)
                }
                ShareLink(item: verse.shareText) { tool("Share", "share") }
                Button { browse(.chapters(verse.book)) } label: {
                    tool("Chapters", "grid")
                }
            }
            .frame(minHeight: 66)
        }
        .padding(.horizontal, 12)
        .buttonStyle(RibbonPressStyle())
    }

    private func tool(_ name: String, _ icon: String, enabled: Bool = false) -> some View {
        VStack(spacing: 4) {
            RibbonIcon(icon)
            Text(name).font(.footnote).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 48)
        .contentShape(Rectangle())
        .foregroundStyle(enabled ? accent : muted)
        .accessibilityAddTraits(enabled ? .isSelected : [])
    }

    private func note(_ verse: ScriptureVerse) {
        narrator.stop()
        select(verse)
        editingNote = verse
    }

    private func browse(_ route: BibleBrowserRoute) {
        narrator.stop()
        browser = route
    }

    private func changeEdition(_ verse: ScriptureVerse, to translation: Translation) {
        guard translation != verse.translation else { return }
        guard let match = library.verse(verse.id, translation: translation),
              match.translation == translation, !match.text.isEmpty else {
            unavailable = true
            return
        }
        state.setPreferredTranslation(translation)
        load(match)
    }

    private func load(_ verse: ScriptureVerse, from edge: Edge? = nil, play: Bool = false, preservingAudio: Bool = false) {
        let transition = AudioPlayer.points.beginInterval("Reader chapter")
        defer { AudioPlayer.points.endInterval("Reader chapter", transition) }
        let lines = library.chapter(book: verse.book, number: verse.chapter, translation: verse.translation)
            .filter { !$0.text.isEmpty }
        guard let first = lines.first else { unavailable = true; return }
        narrator.stop()
        let continuingHere = preservingAudio && audio.isFullChapter && audio.chapter == ChapterRecording(first)
        if play, let recording = ChapterRecording(first) {
            audio.playChapter(recording)
        }
        let spoken = continuingHere ? lines.first { $0.number == audio.spokenVerseNumber } : nil
        let focus = spoken ?? lines.first(where: { $0.id == verse.id }) ?? first
        if selected?.book != first.book || selected?.chapter != first.chapter {
            Track.chapterOpen.record()
        }
        page = ReadingPage(lines: lines, focus: focus, edge: edge, jump: focus.number <= 2 ? "top" : focus.id)
        state.recordRead(focus.id)
    }

    private func select(_ verse: ScriptureVerse) {
        // Ignore a tap that finishes on the outgoing page after a swipe.
        guard let current = selected, current.book == verse.book,
              current.chapter == verse.chapter, current.translation == verse.translation else { return }
        page?.focus = verse
        state.recordRead(verse.id)
    }

    private struct Destination {
        let book: String
        let chapter: Int
        let edge: Edge
    }

    private func adjacent(to verse: ScriptureVerse, direction: Int) -> Destination? {
        let catalog = books
        guard let i = catalog.firstIndex(where: { $0.id == verse.book }) else { return nil }
        let n = verse.chapter + direction
        let edge: Edge = direction > 0 ? .trailing : .leading
        if (1...catalog[i].chapters).contains(n) { return Destination(book: verse.book, chapter: n, edge: edge) }
        let other = i + direction
        guard catalog.indices.contains(other) else { return nil }
        return Destination(book: catalog[other].id, chapter: direction > 0 ? 1 : catalog[other].chapters,
                           edge: edge)
    }

    private func playAdjacent(_ direction: Int) {
        guard let selected else { return }
        turn(adjacent(to: selected, direction: direction), play: true)
    }

    private func turn(_ destination: Destination?, play: Bool = false) {
        guard let destination, let selected else { return }
        if let first = library.chapter(book: destination.book, number: destination.chapter,
                                       translation: selected.translation).first {
            let continuePlayback = play || (followsRecording && audio.isPlaying)
            load(first, from: destination.edge, play: continuePlayback)
        } else { unavailable = true }
    }
}
