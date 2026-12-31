import SwiftUI
import SwiftData
import BibleFeedKit

struct PlaylistLauncher: View {
    var today = false
    @State private var open = false

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "music.note.list")
                    .font(.title3).foregroundStyle(Color.ribbonRed)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Playlists").font(.headline)
                    Text("Your playlists & themed collections").font(.footnote).foregroundStyle(Color.ribbonMuted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.callout)
            }
            .multilineTextAlignment(.leading)
            .padding(16)
            .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
            .contentShape(.rect)
        }
        .accessibilityIdentifier(today ? "today.playlists" : "faith.playlists")
        .sheet(isPresented: $open) { PlaylistLibrary() }
    }
}

struct PlaylistLibrary: View {
    var mood: Topic? = nil
    @Query(sort: \PersonalPlaylist.created, order: .reverse) private var lists: [PersonalPlaylist]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var size
    @State private var creating = false
    @State private var path: [UUID] = []
    @State private var playing = false
    private let audio = AudioPlayer.shared

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if FeatureFlags.personalPlaylists {
                        HStack {
                            Text("Your playlists").font(.ribbonSerif(22, weight: .semibold))
                            Spacer()
                            Button("New", systemImage: "plus") { creating = true }
                                .font(.headline).frame(minHeight: 44)
                                .accessibilityIdentifier("playlist.create")
                        }
                        if lists.isEmpty {
                            Button { creating = true } label: {
                                Label("Make your first playlist", systemImage: "plus.circle")
                                    .font(.headline).frame(maxWidth: .infinity, minHeight: 64)
                                    .background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
                            }
                        }
                        ForEach(lists) { list in
                            NavigationLink(value: list.uuid) {
                                HStack(spacing: 14) {
                                    Image(systemName: "music.note.list")
                                        .frame(width: 44, height: 44).background(Color.ribbonRed.opacity(0.09), in: Circle())
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(list.title).font(.ribbonSerif(19, weight: .medium)).foregroundStyle(Color.ribbonInk)
                                        Text("^[\(list.trackIDs.count) recording](inflect: true)").font(.caption)
                                            .foregroundStyle(Color.ribbonMuted)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption.bold())
                                }
                                .multilineTextAlignment(.leading)
                                .padding(14).background(Color.ribbonPaper, in: .rect(cornerRadius: 18))
                            }
                            .accessibilityIdentifier("playlist.open." + list.title)
                        }
                    }
                    if !FeatureFlags.standaloneMadeForYou {
                        VStack(spacing: 8) {
                            SuggestedListening(mood: mood, date: .now) { playing = true }
                        }
                        .padding(14).foregroundStyle(Color.prayerIvory)
                        .background(Color.prayerBlue, in: .rect(cornerRadius: 18))
                    }
                    Text("Collections").font(.ribbonSerif(23, weight: .semibold))
                        .padding(.top, 6)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: size.isAccessibilitySize ? 1 : 2),
                              spacing: 12) {
                        ForEach(AudioCollection.catalog) { group in
                            NavigationLink {
                                PlaylistDetail(collection: group, play: play)
                            } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Spacer(minLength: 44)
                                    Text(group.title).font(.ribbonSerif(19, weight: .semibold))
                                        .fixedSize(horizontal: false, vertical: true)
                                    Label("\(group.tracks.count) tracks", systemImage: "headphones").font(.caption.weight(.medium))
                                }
                                .foregroundStyle(Color.prayerIvory).multilineTextAlignment(.leading)
                                .padding(14).frame(maxWidth: .infinity, minHeight: 168, alignment: .bottomLeading)
                                .background { PlaylistArt(scene: group.scene) }
                                .clipShape(.rect(cornerRadius: 20))
                            }
                            .accessibilityIdentifier("collection." + group.id)
                        }
                    }
                }
                .padding(.horizontal, 20).padding(.bottom, 24)
                .frame(maxWidth: 650).frame(maxWidth: .infinity)
            }
            .foregroundStyle(Color.ribbonInk)
            .background(Color.ribbonCream)
            .navigationTitle(FeatureFlags.personalPlaylists ? "Playlists" : "Prayer collections").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("playlists.done") }
            .navigationDestination(for: UUID.self) { id in
                if FeatureFlags.personalPlaylists, let list = lists.first(where: { $0.uuid == id }) {
                    PlaylistDetail(personal: list, play: play)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let run = audio.playlist {
                Button { playing = true } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "waveform")
                        Text(run.title).lineLimit(1)
                        Spacer()
                        Text("\(run.index + 1) / \(run.tracks.count)").monospacedDigit()
                        Image(systemName: "chevron.up")
                    }
                    .font(.subheadline.bold()).foregroundStyle(Color.prayerIvory)
                    .padding(17).background(Color.prayerBlue, in: .rect(cornerRadius: 18))
                    .padding(.horizontal)
                }
                .accessibilityIdentifier("playlist.nowPlaying")
            }
        }
        .sheet(isPresented: $creating) {
            PlaylistNameSheet { list in path.append(list.uuid) }
        }
        .fullScreenCover(isPresented: $playing) { PlaylistScreen() }
        .tint(Color.ribbonRed)
    }

    private func play(_ run: PlaylistRun) {
        audio.startPlaylist(run)
        playing = true
    }
}

struct PlaylistArt: View {
    let scene: PrayerScene
    var body: some View {
        PrayerSky(scene: scene)
            .overlay(LinearGradient(colors: [.clear, .prayerBlue.opacity(0.45), .prayerBlue.opacity(0.94)],
                                    startPoint: .top, endPoint: .bottom))
    }
}

private struct PlaylistDetail: View {
    var personal: PersonalPlaylist?
    var collection: AudioCollection?
    let play: (PlaylistRun) -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editMode = EditMode.inactive
    @State private var naming = false
    @State private var picking = false
    @State private var removing = false
    @State private var confirmDownload = false
    @State private var saveFailed = false
    @Query private var allLists: [PersonalPlaylist]
    @State private var copied = false
    @State private var destination: PlaylistTrack?
    private let files = ChapterDownloads.shared

    private var title: String { personal?.title ?? collection?.title ?? "" }
    private var tracks: [PlaylistTrack] { personal?.tracks ?? collection?.tracks ?? [] }
    private var missing: [String] {
        var seen = Set<String>()
        return tracks.compactMap(\.chapterID).filter { files.saved[$0] == nil && seen.insert($0).inserted }
    }

    var body: some View {
        List {
            hero
            actions
            recordings
        }
        .environment(\.editMode, $editMode)
        .scrollContentBackground(.hidden).background(Color.ribbonCream)
        .navigationTitle(collection == nil ? "Playlist" : "Collection").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if personal != nil {
                Menu {
                    Button("Rename", systemImage: "pencil") { naming = true }
                    Button("Delete playlist", systemImage: "trash", role: .destructive) { removing = true }
                } label: { Image(systemName: "ellipsis.circle") }
                    .accessibilityLabel("Playlist options").accessibilityIdentifier("playlist.menu")
            }
        }
        .sheet(isPresented: $picking) { if let personal { PlaylistPicker(list: personal) } }
        .sheet(isPresented: $naming) {
            PlaylistNameSheet(editing: personal, suggestion: title, tracks: tracks) { _ in copied = collection != nil }
        }
        .sheet(item: $destination) { PlaylistDestination(tracks: [$0]) }
        .alert("Delete playlist?", isPresented: $removing) {
            Button("Delete", role: .destructive) {
                guard let personal else { return }
                context.delete(personal)
                do { try context.save(); dismiss() } catch { saveFailed = true }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your downloaded chapters and listening history will stay on this device.")
        }
        .alert("Download missing chapters?", isPresented: $confirmDownload) {
            Button("Download") { files.download(missing) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Save ^[\(missing.count) KJV chapter](inflect: true) for offline listening. This may use mobile data. Manage files in Bible → Downloads.")
        }
        .alert("Couldn’t save changes", isPresented: $saveFailed) { Button("OK") {} }
    }

    private var hero: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Spacer(minLength: 32)
                Text(title).font(.ribbonSerif(27, weight: .semibold)).foregroundStyle(Color.prayerIvory)
                if let collection {
                    Text(collection.subtitle).font(.subheadline).foregroundStyle(Color.prayerIvory)
                }
                if !tracks.isEmpty {
                    HStack {
                        Button("Play all", systemImage: "play.fill") { start(tracks) }
                            .accessibilityIdentifier("playlist.playAll")
                        Spacer()
                        if tracks.count > 1 {
                            Button("Shuffle", systemImage: "shuffle") { start(tracks.shuffled()) }
                                .accessibilityIdentifier("playlist.shuffle")
                        }
                    }
                    .font(.subheadline.bold()).foregroundStyle(Color.prayerGold)
                    .frame(minHeight: 44).buttonStyle(.borderless)
                }
            }
            .padding(18).frame(maxWidth: .infinity, minHeight: 166, alignment: .bottomLeading)
            .background { PlaylistArt(scene: collection?.scene ?? .sea).overlay(Color.prayerBlue.opacity(0.20)) }
            .listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
        }
    }

    private var actions: some View {
        Section {
            if personal != nil {
                Button("Add audio", systemImage: "plus.circle") { picking = true }
                    .accessibilityIdentifier("playlist.add")
            } else if FeatureFlags.personalPlaylists {
                Button(copied ? "Saved to your playlists" : "Save as playlist",
                       systemImage: copied ? "checkmark.circle" : "plus.square.on.square") {
                    if PlaylistTrack.name(title, excluding: allLists.map(\.title)) == nil {
                        naming = true
                    } else {
                        let newList = PersonalPlaylist(title: title, tracks: tracks)
                        context.insert(newList)
                        do { try context.save(); copied = true }
                        catch { context.delete(newList); saveFailed = true }
                    }
                }
                    .disabled(copied).accessibilityIdentifier("collection.copy")
            }
            if !missing.isEmpty {
                let waiting = missing.filter { !files.pending.contains($0) }
                let retry = waiting.contains { files.failures[$0] != nil }
                let label = waiting.isEmpty ? "Downloading · \(missing.count) left" :
                    retry ? "Retry downloads" : "Download for offline"
                Button(label, systemImage: "arrow.down.circle") { confirmDownload = true }
                    .disabled(waiting.isEmpty).accessibilityIdentifier("playlist.download")
            } else if !tracks.isEmpty && tracks.allSatisfy(\.availableOffline) {
                Label("Available offline", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Color.ribbonSage).accessibilityIdentifier("playlist.offline")
            }
        }
    }

    private var recordings: some View {
        Section {
            if personal != nil {
                ForEach(tracks) { track in trackRow(track) }
                    .onMove { offsets, index in move(offsets, to: index) }
                    .onDelete { offsets in remove(offsets) }
            } else {
                ForEach(tracks) { track in trackRow(track) }
            }
            if tracks.isEmpty { Text("Add prayers, sessions or KJV chapters to start listening.").foregroundStyle(.secondary) }
        } header: {
            HStack {
                Text("^[\(tracks.count) recording](inflect: true)")
                Spacer()
                if personal != nil && !tracks.isEmpty {
                    Button(editMode.isEditing ? "Finish" : "Edit") {
                        editMode = editMode.isEditing ? .inactive : .active
                    }.accessibilityIdentifier("playlist.edit")
                }
            }
        }
    }

    private func trackRow(_ track: PlaylistTrack) -> some View {
        HStack(spacing: 10) {
            Button {
                if let index = tracks.firstIndex(of: track) { start(tracks, at: index) }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "play.fill").font(.callout)
                        .frame(width: 34, height: 34).background(Color.ribbonRed.opacity(0.09), in: Circle())
                    PlaylistTrackLabel(track: track)
                }
            }
            .accessibilityIdentifier("playlist.track." + track.id)
            if FeatureFlags.personalPlaylists, !editMode.isEditing {
                Menu {
                    Button("Add to playlist", systemImage: "text.badge.plus") { destination = track }
                    if personal != nil {
                        Button("Remove", systemImage: "minus.circle", role: .destructive) {
                            update(tracks.filter { $0 != track })
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(.rect)
                }
                .accessibilityLabel("Recording options").accessibilityIdentifier("playlist.options." + track.id)
            }
        }
        .buttonStyle(.borderless)
    }

    private func start(_ items: [PlaylistTrack], at index: Int = 0) {
        if let run = PlaylistRun(title: title, tracks: items, start: index) { play(run) }
    }

    private func update(_ items: [PlaylistTrack]) {
        guard let personal else { return }
        let old = personal.trackIDs
        personal.trackIDs = items.map(\.id)
        if items.isEmpty { editMode = .inactive }
        do { try context.save() } catch { personal.trackIDs = old; saveFailed = true }
    }

    private func move(_ offsets: IndexSet, to index: Int) {
        var items = tracks
        items.move(fromOffsets: offsets, toOffset: index)
        update(items)
    }

    private func remove(_ offsets: IndexSet) {
        var items = tracks
        items.remove(atOffsets: offsets)
        update(items)
    }
}
