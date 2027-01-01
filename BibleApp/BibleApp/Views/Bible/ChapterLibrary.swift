import SwiftUI
import BibleFeedKit

enum ChapterShelf: String, Identifiable, CaseIterable {
    case queue = "Up next", downloads = "Downloads", books = "Books"
    var id: Self { self }
}

struct ChapterLibraryLinks: View {
    @Binding var shelf: ChapterShelf?
    private let audio = AudioPlayer.shared
    private let files = ChapterDownloads.shared

    var body: some View {
        HStack(spacing: 8) {
            if !FeatureFlags.compactLayout {
                shortcut(.queue, title: "Queue", icon: "list.bullet", count: audio.chapterQueue.ids.count)
            }
            shortcut(.downloads, title: "Downloads", icon: "arrow.down.circle", count: files.saved.count)
        }
    }

    private func shortcut(_ target: ChapterShelf, title: String, icon: String, count: Int) -> some View {
        Button { shelf = target } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
                if count > 0 { Text(count.formatted()).monospacedDigit().foregroundStyle(Color.ribbonMuted) }
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(Color.ribbonRed)
            .background(Color.ribbonPaper, in: .rect(cornerRadius: 16))
        }
        .accessibilityIdentifier(target == .queue ? "bible.queue" : "bible.downloads")
    }
}

struct ChapterLibrary: View {
    @Environment(ScriptureStore.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var section: ChapterShelf
    @State private var removal: ChapterRecording?
    @State private var bookToSave: ScriptureBook?
    @State private var savingQueue = false
    @State private var clearing = false
    @State private var search = ""
    @State private var editMode = EditMode.inactive
    private let audio = AudioPlayer.shared
    private let files = ChapterDownloads.shared
    let focus: String?
    let play: (ChapterRecording) -> Void

    init(_ shelf: ChapterShelf, focus: String?, play: @escaping (ChapterRecording) -> Void) {
        _section = State(initialValue: shelf)
        self.focus = focus
        self.play = play
    }

    private var books: [ScriptureBook] { library.books(for: .kjv) }
    private var queue: [String] { audio.chapterQueue.ids }
    private var current: ChapterRecording? { audio.playlist == nil && audio.isFullChapter ? audio.chapter : nil }
    private var origin: String? { current?.firstVerseID ?? focus }

    private func recording(_ id: String) -> ChapterRecording? {
        guard let verse = library.verse(id, translation: .kjv) else { return nil }
        return ChapterRecording(verse)
    }

    private func ids(in book: ScriptureBook) -> [String] {
        (1...book.chapters).map { "\(book.id).\($0).1" }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("KJV audio", selection: $section) {
                    ForEach(ChapterShelf.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented).padding(.horizontal, 20).padding(.vertical, 10)
                .onChange(of: section) { editMode = .inactive }
                switch section {
                case .queue: upNext
                case .downloads: downloads
                case .books: catalog
                }
            }
            .navigationTitle("KJV Audio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("shelf.done")
                }
                if section == .queue && !queue.isEmpty {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(editMode.isEditing ? "Finish" : "Edit") {
                            editMode = editMode.isEditing ? .inactive : .active
                        }.accessibilityIdentifier("queue.edit")
                    }
                }
            }
            .navigationDestination(for: String.self) { id in
                if let book = books.first(where: { $0.id == id }) { chapterList(book) }
            }
        }
        .tint(Color.ribbonRed)
        .environment(\.editMode, $editMode)
        .preferredColorScheme(.light)
        .presentationDragIndicator(.visible)
        .alert("Download \(bookToSave?.name ?? "book")?", isPresented: showing($bookToSave), presenting: bookToSave) { book in
            Button("Download") { files.download(ids(in: book)) }
            Button("Cancel", role: .cancel) {}
        } message: { book in
            Text("Save audio and verse timing for \(book.chapters) chapters. Existing downloads are skipped. This may use mobile data.")
        }
        .alert("Remove download?", isPresented: showing($removal), presenting: removal) { item in
            Button("Remove", role: .destructive) { files.delete(item.firstVerseID) }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            Text("\(item.title) will require internet to play again. Your progress and queue are kept.")
        }
        .sheet(isPresented: $savingQueue) {
            PlaylistDestination(tracks: queue.map { PlaylistTrack(.chapter, $0) })
        }
        .alert("Clear up next?", isPresented: $clearing) {
            Button("Clear queue", role: .destructive) { audio.chapterQueue = ChapterQueue(); editMode = .inactive }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func showing<T>(_ binding: Binding<T?>) -> Binding<Bool> {
        Binding(get: { binding.wrappedValue != nil }, set: { if !$0 { binding.wrappedValue = nil } })
    }

    private var upNext: some View {
        List {
            if let current {
                Section(audio.isPlaying ? "Now playing" : "Current chapter") { row(current) }
            }
            Section {
                if let origin, let item = recording(origin), let book = books.first(where: { $0.id == item.book }) {
                    NavigationLink(value: book.id) {
                        Label("Add from \(book.name)", systemImage: "plus.circle")
                    }.accessibilityIdentifier("queue.browse")
                }
                Button("Browse all books", systemImage: "books.vertical") { section = .books }
            }
            Section {
                ForEach(queue, id: \.self) { id in
                    if let item = recording(id) { row(item) }
                }
                .onMove { audio.chapterQueue.move($0, to: $1) }
                .onDelete { offsets in
                    let before = queue
                    for index in offsets { audio.chapterQueue.remove(before[index]) }
                }
                if queue.isEmpty {
                    Text("Add chapters to play after the current one.").foregroundStyle(.secondary)
                }
            } header: {
                Text("Up next · \(queue.count)")
            } footer: {
                if !queue.isEmpty {
                    Text(audio.chapterSleep == .endOfChapter
                         ? "The sleep timer will stop after this chapter. Your queue will be kept."
                         : "Queued chapters play in order before regular autoplay. Tap Edit to reorder.")
                }
            }
            if !queue.isEmpty {
                Section {
                    if queue.contains(where: { files.saved[$0] == nil }) {
                        Button("Download queue", systemImage: "arrow.down.circle") { files.download(queue); section = .downloads }
                    } else {
                        Label("Queue saved offline", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Color.ribbonSage)
                    }
                    if FeatureFlags.personalPlaylists {
                        Button("Save queue to playlist", systemImage: "text.badge.plus") { savingQueue = true }
                            .accessibilityIdentifier("queue.savePlaylist")
                    }
                    Button("Clear queue", role: .destructive) { clearing = true }
                }
            }
        }
        .onChange(of: queue.isEmpty) { if queue.isEmpty { editMode = .inactive } }
        .scrollContentBackground(.hidden).background(Color.ribbonCream)
    }

    private var downloads: some View {
        List {
            if files.scanning {
                ProgressView("Checking downloads…")
            } else if files.scanFailed {
                Button("Couldn’t check downloads. Try again") { files.retryScan() }
            }
            Section {
                LabeledContent("\(files.saved.count) saved", value: ByteCountFormatter.string(
                    fromByteCount: files.saved.values.reduce(0, +), countStyle: .file))
                Button("Browse books", systemImage: "books.vertical") { section = .books }
            } footer: {
                if files.saved.isEmpty && files.pending.isEmpty && !files.scanning && !files.scanFailed {
                    Text("No chapters saved yet. Choose a book or tap Save while listening to keep audio and verse timing offline.")
                } else {
                    Text("Saved chapters include verse timing. Tap the green checkmark to remove a download after closing the player.")
                }
            }
            if !files.pending.isEmpty {
                Section("Downloading · \(files.pending.count)") {
                    Button("Cancel all downloads", role: .destructive) { files.cancel(files.pending) }
                    ForEach(files.pending, id: \.self) { id in
                        if let item = recording(id) { row(item) }
                    }
                }
            }
            let failed = files.failures.keys.filter { files.saved[$0] == nil }.sorted()
            if !failed.isEmpty {
                Section("Needs attention") {
                    Button("Retry all") { files.download(failed) }
                    ForEach(failed, id: \.self) { id in
                        if let item = recording(id) {
                            row(item).swipeActions {
                                Button("Dismiss") { files.cancel([id]) }
                            }
                        }
                    }
                }
            }
            ForEach(books) { book in
                let saved = ids(in: book).filter { files.saved[$0] != nil }
                if !saved.isEmpty {
                    Section(book.name) {
                        ForEach(saved, id: \.self) { id in
                            if let item = recording(id) { row(item) }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden).background(Color.ribbonCream)
    }

    private var catalog: some View {
        List {
            TextField("Find a book", text: $search).autocorrectionDisabled()
            let matches = books.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
            if matches.isEmpty && !search.isEmpty {
                ContentUnavailableView.search(text: search)
            }
            ForEach(matches) { book in
                NavigationLink(value: book.id) {
                    LabeledContent(book.name, value: "\(book.chapters)")
                }
                .accessibilityIdentifier("shelf.book." + book.id)
            }
        }
        .scrollContentBackground(.hidden).background(Color.ribbonCream)
    }

    private func downloadBook(_ book: ScriptureBook) -> some View {
        Button("Download book", systemImage: "arrow.down.circle") { bookToSave = book }
            .accessibilityIdentifier("download.book")
    }

    private func chapterList(_ book: ScriptureBook) -> some View {
        let all = ids(in: book)
        let saved = all.filter { files.saved[$0] != nil }.count
        let busy = all.filter { files.pending.contains($0) }
        return VStack(spacing: 0) {
            HStack {
                Text("\(saved)/\(all.count) offline").font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                if !busy.isEmpty {
                    Button("Cancel \(busy.count)") { files.cancel(busy) }
                } else if saved != all.count {
                    if FeatureFlags.compactLayout {
                        Menu("Book options", systemImage: "ellipsis.circle") {
                            downloadBook(book)
                        }
                        .labelStyle(.iconOnly).frame(width: 44, height: 44)
                    } else {
                        downloadBook(book)
                    }
                }
            }
            .padding(.horizontal, 20).frame(minHeight: 50)
            ScrollViewReader { proxy in
                List(all, id: \.self) { id in
                    if let item = recording(id) { row(item).id(id) }
                }
                .onAppear {
                    if let origin, all.contains(origin) { proxy.scrollTo(origin, anchor: .top) }
                }
                .scrollContentBackground(.hidden).background(Color.ribbonCream)
            }
        }
        .navigationTitle(book.name)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.accessibilityIdentifier("shelf.done")
            }
        }
    }

    private func row(_ item: ChapterRecording) -> some View {
        let id = item.firstVerseID
        let active = current == item
        let queued = queue.contains(id)
        return HStack(spacing: 0) {
            Button {
                if active && !audio.chapterFailed { audio.togglePlayPause() }
                else { play(item); dismiss() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: active && audio.isPlaying ? "pause.fill" : "play.fill")
                        .foregroundStyle(Color.ribbonRed)
                        .frame(width: 32, height: 32).background(Color.ribbonRed.opacity(0.09), in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title).font(.ribbonSerif(18, weight: .medium)).foregroundStyle(Color.ribbonInk)
                        if let issue = files.failures[id] {
                            Text(issue).foregroundStyle(Color.ribbonRed)
                        } else if let size = files.saved[id] {
                            Text("Offline · " + ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                        } else if let value = files.progress[id] {
                            Text(value, format: .percent.precision(.fractionLength(0)))
                        } else if files.pending.contains(id) {
                            Text("Waiting…")
                        } else if queued { Text("In queue") }
                    }
                    .font(.caption).foregroundStyle(Color.ribbonMuted).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Color.ribbonInk)
                .frame(minHeight: 48).contentShape(.rect)
            }
            .accessibilityIdentifier("shelf.play." + id)
            if !editMode.isEditing {
                if !active {
                    if queued {
                        Menu {
                            Button("Play next", systemImage: "text.insert") { audio.chapterQueue.add(id, next: true) }
                            Button("Remove from queue", systemImage: "minus.circle", role: .destructive) {
                                audio.chapterQueue.remove(id)
                            }
                        } label: {
                            Image(systemName: "text.badge.checkmark").frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Queue options for " + item.title)
                        .accessibilityIdentifier("queue.options." + id)
                    } else {
                        Button { audio.chapterQueue.add(id) } label: {
                            Image(systemName: "plus.circle").frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Add " + item.title + " to queue")
                        .accessibilityIdentifier("queue.add." + id)
                    }
                }
                if files.saved[id] != nil {
                    Button { removal = item } label: {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.ribbonSage)
                            .frame(width: 44, height: 44)
                    }
                    .disabled(audio.localChapterID == id)
                    .accessibilityLabel(audio.localChapterID == id ? "Playing offline. Close player to remove." : "Remove download for " + item.title)
                    .accessibilityIdentifier("download.saved." + id)
                } else if files.pending.contains(id) {
                    Button { files.cancel([id]) } label: {
                        Image(systemName: "stop.circle").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Cancel download for " + item.title)
                    .accessibilityIdentifier("download.cancel." + id)
                } else {
                    Button { files.download([id]) } label: {
                        Image(systemName: "arrow.down.circle").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Download " + item.title)
                    .accessibilityIdentifier("download.start." + id)
                }
            }
        }
        .buttonStyle(.borderless)
        .font(.title3)
    }
}
