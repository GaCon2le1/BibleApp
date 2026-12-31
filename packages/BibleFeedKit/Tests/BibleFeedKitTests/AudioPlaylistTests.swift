import BibleFeedKit
import Foundation
import Testing

@Suite struct AudioPlaylistTests {
    @Test func stableUniqueReferences() {
        let chapter = PlaylistTrack(.chapter, "1JN.3.1")
        let verse = PlaylistTrack(.verse, "1JN.3.18")
        let prayer = PlaylistTrack(.prayer, "love-en")
        let guided = PlaylistTrack(.guided, "love-en")
        let tracks = [verse, prayer, guided, chapter]
        #expect(tracks.map(\.id).compactMap(PlaylistTrack.init(id:)) == tracks)
        #expect(verse.chapterID == chapter.chapterID)
        #expect(guided.chapterID == nil)
        #expect(PlaylistTrack.merging([verse.id, prayer.id], with: tracks) == tracks.map(\.id))
        #expect(PlaylistTrack(id: "verse:") == nil)
        #expect(PlaylistTrack(id: "missing:x") == nil)
        #expect(PlaylistTrack.name("  Quiet time ", excluding: []) == "Quiet time")
        #expect(PlaylistTrack.name("  ", excluding: []) == nil)
        #expect(PlaylistTrack.name("SUN", excluding: ["Sun"]) == nil)
    }

    @Test func playbackIsBoundedAndIndependentOfEdits() throws {
        var list = AudioCollection.catalog[0].tracks
        #expect(PlaylistRun(title: "Empty", tracks: []) == nil)
        #expect(PlaylistRun(title: "Invalid", tracks: list, start: list.count) == nil)
        let run = try #require(PlaylistRun(title: "Morning", tracks: list))
        list.removeAll()
        #expect(run.previous == nil)
        #expect(run.next?.previous?.current == run.current)
        #expect(run.next?.next?.next == nil)
        #expect(run.selecting(2)?.current.kind == .daily)
    }

    @Test func allCollectionsResolveToRealContent() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../../../BibleApp/BibleApp/Resources")
        let bible = try ScriptureLibrary { name in
            let directory = switch name {
            case "bible_books": "json"
            case "cpdv_verse_map": "../../../data/curation"
            default: "../../../data/source"
            }
            return try Data(contentsOf: root.appendingPathComponent(directory + "/" + name + ".json"))
        }
        let episodes = try EpisodeCatalog.decode(Data(contentsOf: root.appendingPathComponent("audio/episodes.json")))
        let psalms = try JSONDecoder().decode([PrayerPsalm].self, from: Data(contentsOf: root.appendingPathComponent("audio/prayer-psalms.json")))
        let ids = Set(episodes.map(\.id) + psalms.map(\.episode.id))
        #expect(Set(AudioCollection.catalog.map(\.id)).count == AudioCollection.catalog.count)
        let collections = AudioCollection.catalog + AudioCollection.listening
        #expect(Set(collections.map(\.id)).count == collections.count)
        for collection in collections {
            #expect(!collection.tracks.isEmpty)
            #expect(Set(collection.tracks).count == collection.tracks.count)
            for track in collection.tracks {
                switch track.kind {
                case .chapter, .verse:
                    #expect(bible.verse(track.key, translation: .kjv)?.id == track.key)
                case .daily:
                    let parts = track.key.components(separatedBy: ".")
                    #expect(parts.count == 2)
                    #expect(ListeningPeriod(rawValue: parts[0]) != nil)
                    #expect(ids.contains(parts[1] + "-en"))
                default:
                    #expect(ids.contains(track.key))
                }
            }
        }
    }
}
