import SwiftUI
import SwiftData
import BibleFeedKit

struct PlaylistNameSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var lists: [PersonalPlaylist]
    @FocusState private var focused: Bool
    @State private var name = ""
    @State private var failed = false
    var editing: PersonalPlaylist?
    var suggestion = ""
    var tracks: [PlaylistTrack] = []
    var saved: (PersonalPlaylist) -> Void = { _ in }

    private var valid: String? {
        PlaylistTrack.name(name, excluding: lists.filter { $0.uuid != editing?.uuid }.map(\.title))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Playlist name", text: $name)
                        .focused($focused).submitLabel(.done)
                        .onSubmit(save).accessibilityIdentifier("playlist.name")
                } footer: {
                    if valid == nil && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("You already have a playlist with this name.")
                    } else if failed { Text("Couldn’t save this playlist. Try again.") }
                    else if !tracks.isEmpty { Text("^[\(tracks.count) recording](inflect: true) will be added.") }
                }
            }
            .scrollContentBackground(.hidden).background(Color.ribbonCream)
            .navigationTitle(editing == nil ? "New playlist" : "Rename playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? "Create" : "Save", action: save)
                        .disabled(valid == nil).accessibilityIdentifier("playlist.save")
                }
            }
            .onAppear {
                name = editing?.title ?? suggestion
                focused = true
            }
        }
        .presentationDetents([.height(235), .medium])
        .tint(Color.ribbonRed)
    }

    private func save() {
        guard let valid else { return }
        let list = editing ?? PersonalPlaylist(title: valid, tracks: tracks)
        let oldTitle = list.title
        if editing == nil { context.insert(list) } else { list.title = valid }
        do {
            try context.save()
            dismiss()
            saved(list)
        } catch {
            if editing == nil { context.delete(list) } else { list.title = oldTitle }
            failed = true
        }
    }
}

struct PlaylistDestination: View {
    let tracks: [PlaylistTrack]
    @Query(sort: \PersonalPlaylist.created, order: .reverse) private var lists: [PersonalPlaylist]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var creating = false
    @State private var created = false
    @State private var failed = false

    var body: some View {
        NavigationStack {
            List {
                Button("New playlist", systemImage: "plus.circle") { creating = true }
                    .accessibilityIdentifier("playlist.create")
                ForEach(lists) { list in
                    let updated = PlaylistTrack.merging(list.trackIDs, with: tracks)
                    let included = updated.count == list.trackIDs.count
                    Button {
                        let original = list.trackIDs
                        list.trackIDs = updated
                        do { try context.save(); dismiss() }
                        catch { list.trackIDs = original; failed = true }
                    } label: {
                        HStack {
                            Text(list.title)
                            Spacer()
                            if included { Label("Added", systemImage: "checkmark").font(.caption) }
                        }
                    }
                    .disabled(included)
                }
            }
            .navigationTitle("Add to playlist").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
            .alert("Couldn’t update playlist", isPresented: $failed) { Button("OK") {} }
            .sheet(isPresented: $creating, onDismiss: { if created { dismiss() } }) {
                PlaylistNameSheet(tracks: tracks) { _ in created = true }
            }
        }
        .presentationDetents([.medium, .large])
        .tint(Color.ribbonRed)
    }
}

/// A draft lets Cancel leave the existing order untouched.
struct PlaylistPicker: View {
    let list: PersonalPlaylist
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var additions: [PlaylistTrack] = []
    @State private var failed = false

    var body: some View {
        VStack(spacing: 0) {
            NavigationStack {
                List {
                    Section {
                        NavigationLink("KJV chapters") { PlaylistBooks(row: row) }
                            .accessibilityIdentifier("picker.chapters")
                        NavigationLink("Daily sessions") {
                            List {
                                ForEach(ListeningPeriod.allCases) { slot in
                                    Section("\(slot.label) · \(slot.minutes) min") {
                                        ForEach(RibbonMood.all) { mood in
                                            row(PlaylistTrack(.daily, slot.rawValue + "." + mood.topic.rawValue))
                                        }
                                    }
                                }
                            }.navigationTitle("Daily sessions")
                        }
                        NavigationLink("Guided reflections") {
                            List(RibbonMood.all) { mood in row(PlaylistTrack(.guided, mood.topic.rawValue + "-en")) }
                                .navigationTitle("Guided reflections")
                        }
                        NavigationLink("Psalms") {
                            List(PrayerRecording.psalms, id: \.episode.id) { row(PlaylistTrack(.prayer, $0.episode.id)) }
                                .navigationTitle("Psalms")
                        }
                    }
                    let queue = AudioPlayer.shared.chapterQueue.ids
                    if !queue.isEmpty {
                        Section("Bible queue") {
                            Button("Add queued chapters") {
                                let selected = Set(list.trackIDs + additions.map(\.id))
                                additions += queue.map { PlaylistTrack(.chapter, $0) }.filter { !selected.contains($0.id) }
                            }
                        }
                    }
                    Section("Short prayers") {
                        ForEach(RibbonMood.all) { mood in row(PlaylistTrack(.prayer, mood.topic.rawValue + "-en")) }
                    }
                }
                .scrollContentBackground(.hidden).background(Color.ribbonCream)
                .navigationTitle("Add audio")
                .navigationBarTitleDisplayMode(.inline)
            }
            HStack {
                Button("Cancel") { dismiss() }.frame(minHeight: 44)
                Spacer()
                Button("Add \(additions.count)") {
                    let original = list.trackIDs
                    list.trackIDs = PlaylistTrack.merging(original, with: additions)
                    do { try context.save(); dismiss() }
                    catch { list.trackIDs = original; failed = true }
                }
                .buttonStyle(.borderedProminent).foregroundStyle(Color.white)
                .disabled(additions.isEmpty)
                .accessibilityIdentifier("picker.commit")
            }
            .padding(.horizontal, 20).padding(.vertical, 9).background(.regularMaterial)
        }
        .alert("Couldn’t add audio", isPresented: $failed) { Button("OK") {} }
        .tint(Color.ribbonRed)
    }

    private func row(_ track: PlaylistTrack) -> some View {
        let existing = list.trackIDs.contains(track.id)
        let selected = additions.contains(track)
        return Button {
            if selected { additions.removeAll { $0 == track } } else { additions.append(track) }
        } label: {
            HStack {
                PlaylistTrackLabel(track: track)
                Image(systemName: existing || selected ? "checkmark.circle.fill" : "plus.circle")
                    .font(.title2).foregroundStyle(existing ? Color.ribbonMuted : Color.ribbonRed)
            }
        }
        .disabled(existing)
        .accessibilityAddTraits(existing || selected ? .isSelected : [])
        .accessibilityIdentifier("picker." + track.id)
    }
}

private struct PlaylistBooks<Row: View>: View {
    let row: (PlaylistTrack) -> Row
    @Environment(ScriptureStore.self) private var library
    @State private var query = ""

    var body: some View {
        List(library.books(for: .kjv).filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }) { book in
            NavigationLink {
                List(1..<(book.chapters + 1), id: \.self) { chapter in
                    row(PlaylistTrack(.chapter, "\(book.id).\(chapter).1"))
                }.navigationTitle(book.name)
            } label: {
                LabeledContent(book.name, value: book.chapters.formatted())
            }
            .accessibilityIdentifier("picker.book." + book.id)
        }
        .searchable(text: $query, prompt: "Find a book")
        .navigationTitle("KJV chapters")
    }
}

struct PlaylistTrackLabel: View {
    let track: PlaylistTrack
    @Environment(ScriptureStore.self) private var library

    var body: some View {
        let info = track.metadata(library)
        VStack(alignment: .leading, spacing: 4) {
            Text(info.title).font(.ribbonSerif(17, weight: .medium)).foregroundStyle(Color.ribbonInk)
            Text(info.subtitle).font(.caption).foregroundStyle(Color.ribbonMuted)
        }
        .multilineTextAlignment(.leading).frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .contentShape(.rect)
    }
}
