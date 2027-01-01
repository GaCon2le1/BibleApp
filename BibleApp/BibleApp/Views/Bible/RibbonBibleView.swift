import SwiftUI
import BibleFeedKit

extension ScriptureVerse {
    var chapterTitle: String {
        String(reference.prefix { $0 != ":" })
    }
}

struct RibbonBibleView: View {
    @ScaledMetric(relativeTo: .body) private var labelSize: CGFloat = 11
    let state: UserState
    let openReader: (String) -> Void
    let playChapter: (String) -> Void
    let openListen: () -> Void

    @Environment(ScriptureStore.self) private var library
    @Environment(\.ribbonMotion) private var motion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var largeTextList = true
    private var displayList: Binding<Bool> { typeSize.isAccessibilitySize ? $largeTextList : $listMode }
    @Namespace private var bookZoom
    @Namespace private var testamentSelection
    @State private var testament = "Old"
    @AppStorage("ribbon.bible.list") private var listMode = false
    @State private var browser: BibleBrowserRoute?
    @State private var shelf: ChapterShelf?
    @State private var pendingVerse: String?

    private var translation: Translation { state.preferredTranslation }
    private var current: ScriptureVerse? {
        if let last = library.verse(state.lastReadID, translation: translation), !last.text.isEmpty {
            return last
        }
        return library.verse("PSA.23.2", translation: translation)
            ?? library.chapter(book: "GEN", number: 1, translation: translation).first
    }

    var body: some View {
        let books = library.books(for: translation)
        let subset = books.filter { $0.testament == testament }
        let groups = subset.reduce(into: [String]()) { names, book in
            if !names.contains(book.group) { names.append(book.group) }
        }
        let resume = current
        ScrollView {
            LazyVStack(spacing: 18) {
                topBar
                if let verse = resume,
                   let book = (verse.translation == translation ? books : library.books(for: verse.translation)).first(where: { $0.id == verse.book }) {
                    resumeCard(book, verse: verse).padding(.bottom, 6)
                }
                if translation == .kjv { ChapterLibraryLinks(shelf: $shelf) }
                testamentPicker
                if subset.isEmpty {
                    ContentUnavailableView("Books unavailable", systemImage: "book.closed")
                }
                ForEach(Array(groups.enumerated()), id: \.element) { index, group in
                    let titles = subset.filter { $0.group == group }
                    VStack(spacing: 4) {
                        shelfHeader(group, first: index == 0)
                        if displayList.wrappedValue {
                            bookList(titles)
                        } else {
                            BibleShelf(books: titles, groupIndex: index + (testament == "New" ? 2 : 0),
                                       currentBook: resume?.book, zoom: bookZoom) { book in
                                browser = .chapters(book.id)
                            }
                        }
                    }
                }
                if FeatureFlags.legacyAudioLibrary {
                    Button(action: openListen) {
                        HStack {
                            Image(systemName: "headphones")
                            Text("Audio library")
                            Spacer()
                            RibbonIcon("next", size: 17)
                        }
                        .font(.headline)
                        .padding()
                        .foregroundStyle(Color.ribbonRed)
                        .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
                    }
                }
            }
            .frame(maxWidth: 660)
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .foregroundStyle(Color.ribbonInk)
        .background {
            LinearGradient(colors: [Color(hex: 0xEFE6D4), .ribbonCream, .ribbonCream],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
        }
        .buttonStyle(RibbonPressStyle())
        .sheet(item: $shelf) { section in
            ChapterLibrary(section, focus: current.flatMap { ChapterRecording($0) }?.firstVerseID) { recording in
                AudioPlayer.shared.playChapter(recording, fromBeginning: section == .queue)
            }
        }
        .sheet(item: $browser, onDismiss: {
            if let id = pendingVerse {
                pendingVerse = nil
                openReader(id)
            }
        }) { route in
            let chooser = BibleBrowser(translation: translation, route: route, current: resume) { id in
                pendingVerse = id
                browser = nil
            }
            if case let .chapters(book) = route, !displayList.wrappedValue, motion.isFull {
                chooser.navigationTransition(.zoom(sourceID: book, in: bookZoom))
            } else {
                chooser
            }
        }
    }

    private var topBar: some View {
        typeSize.ribbonRow(spacing: 8) {
            Text("Bible")
                .font(.custom("Literata-Regular", size: 38, relativeTo: .largeTitle).weight(.semibold))
                .tracking(-1.8)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.ribbonStacked { Spacer() }
            HStack(spacing: 8) {
                Menu {
                    BibleTranslationChoices(selected: translation, choose: state.setPreferredTranslation)
                } label: {
                    HStack(spacing: 8) {
                        Text(translation.rawValue).font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ribbonInk)
                            .lineLimit(1).fixedSize()
                        RibbonIcon("down", size: 16)
                            .opacity(library.preparing == nil ? 1 : 0)
                            .overlay {
                                if library.preparing != nil { ProgressView().controlSize(.small) }
                            }
                    }
                    .fixedSize()
                    .padding(.horizontal, typeSize.isAccessibilitySize ? 8 : 15)
                    .frame(minHeight: 41)
                    .background(Color.ribbonPaper, in: Capsule())
                    .frame(minHeight: 44).contentShape(.rect)
                }
                .accessibilityLabel("Translation, \(translation.displayName)")
                .accessibilityIdentifier("bible.translation")
                if FeatureFlags.compactLayout {
                    Menu {
                        Picker("Display", selection: displayList) {
                            Label("Shelf", systemImage: "square.grid.2x2").tag(false)
                            Label("List", systemImage: "list.bullet").tag(true)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle").font(.title3)
                            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                            .frame(width: 44, height: 45)
                            .background(Color.ribbonPaper, in: Circle())
                    }
                    .accessibilityLabel("Display options").accessibilityIdentifier("bible.display")
                }
                Button { browser = .search } label: {
                    RibbonIcon("search")
                        .frame(width: 45, height: 45)
                        .background(Color.ribbonPaper, in: Circle())
                }.accessibilityLabel("Search the Bible")
            }
        }
        .frame(minHeight: 82)
    }

    private func resumeCard(_ book: ScriptureBook, verse: ScriptureVerse) -> some View {
        let summary = library.chapterSummary(book: book.id, number: verse.chapter, translation: verse.translation)
        let total = max(verse.number, summary?.count ?? 1)
        return typeSize.ribbonRow(spacing: 12) {
            Button { openReader(verse.id) } label: {
                HStack(spacing: 15) {
                    if !typeSize.ribbonStacked { BibleVolume(book: book) }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("CONTINUE READING")
                            .font(.system(size: labelSize, weight: .bold))
                            .tracking(1.1)
                            .fixedSize(horizontal: false, vertical: true)
                            .foregroundStyle(Color.ribbonRed)
                        Text(verse.chapterTitle)
                            .font(.ribbonSerif(24, weight: .semibold))
                            .tracking(-0.9)
                            .lineLimit(typeSize.ribbonStacked ? nil : 2)
                        Text(verse.translation == translation
                             ? "Verse \(verse.number) of \(total)"
                             : "Verse \(verse.number) · \(verse.translation.rawValue)")
                            .font(.subheadline)
                            .foregroundStyle(Color.ribbonMuted)
                        ProgressView(value: Double(verse.number), total: Double(total))
                            .tint(Color.ribbonRed)
                            .frame(maxWidth: 136)
                            .padding(.top, 5)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Continue reading \(verse.reference)")
            Button { playChapter(verse.id) } label: {
                Image(systemName: "play.fill")
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .font(.headline)
                    .padding(.leading, 2)
                    .foregroundStyle(Color.ribbonPaper)
                    .frame(width: 45, height: 45)
                    .background(Color.ribbonRed, in: Circle())
            }
            .accessibilityLabel(verse.translation == .kjv
                                 ? "Listen to \(verse.chapterTitle) in KJV" : "Listen from \(verse.reference)")
            .accessibilityIdentifier("bible.play")
            .contextMenu {
                Button("Listen to chapter", systemImage: "speaker.wave.2") { playChapter(verse.id) }
                if FeatureFlags.legacyAudioLibrary {
                    Button("Audio library", systemImage: "headphones", action: openListen)
                }
            }
        }
        .padding(16)
        .frame(minHeight: 152)
        .background(LinearGradient(colors: [Color(hex: 0xEFE5CE), .ribbonPaper, .ribbonPaper],
                                   startPoint: .leading, endPoint: .trailing),
                    in: .rect(cornerRadius: 20))
        .shadow(color: Color.ribbonInk.opacity(0.12), radius: 11, y: 7)
    }

    private var testamentPicker: some View {
        typeSize.ribbonRow(spacing: 4) {
            ForEach(["Old", "New"], id: \.self) { side in
                let active = testament == side
                Button {
                    testament = side
                } label: {
                    Text("\(side) Testament")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(active ? Color.ribbonRed : .ribbonMuted)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if motion.isFull, active {
                                Capsule().fill(Color.ribbonPaper)
                                    .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
                                    .matchedGeometryEffect(id: "selection", in: testamentSelection)
                            } else if !motion.isFull {
                                Capsule().fill(Color.ribbonPaper).opacity(active ? 1 : 0)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .animation(motion.isFull ? motion.spring : motion.fade, value: testament)
        .padding(5)
        .background(Color(hex: 0xE8E2D7), in: .rect(cornerRadius: typeSize.ribbonStacked ? 23 : 28))
    }

    private func shelfHeader(_ group: String, first: Bool) -> some View {
        typeSize.ribbonRow() {
            Text(BibleBrowserRoute.groupTitle(group, testament: testament))
                .font(.ribbonSerif(22.6, weight: .semibold))
                .tracking(-0.8)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.ribbonStacked { Spacer() }
            if !first || !FeatureFlags.compactLayout {
                Button {
                    if first { displayList.wrappedValue.toggle() }
                    else { browser = .section(group, testament) }
                } label: {
                    HStack(spacing: 4) {
                        if first {
                            RibbonIcon(displayList.wrappedValue ? "grid" : "list", size: 16)
                            Text(displayList.wrappedValue ? "Shelf" : "List")
                        } else {
                            Text("See all")
                            RibbonIcon("next", size: 16)
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ribbonRed)
                    .frame(minWidth: 45, minHeight: 45)
                    .contentShape(.rect)
                }
            }
        }
        .padding(.horizontal, 2)
    }

    private func bookList(_ books: [ScriptureBook]) -> some View {
        VStack(spacing: 0) {
            ForEach(books, id: \.id) { book in
                if book.id != books.first?.id { Divider() }
                Button { browser = .chapters(book.id) } label: {
                    typeSize.ribbonRow() {
                        Text(book.name)
                        if !typeSize.ribbonStacked { Spacer() }
                        HStack {
                            Text("\(book.chapters)").font(.subheadline).foregroundStyle(Color.ribbonMuted)
                            RibbonIcon("next", size: 16)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .contentShape(Rectangle())
                }
            }
        }
        .padding(.horizontal, 15)
        .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
    }
}
