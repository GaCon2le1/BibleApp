import Testing
import Foundation
@testable import BibleFeedKit

private let base = URL(string: "https://pub-abc.r2.dev")!
private let downloaded = URL(fileURLWithPath: "/downloads/a.m4a")
private let bundled = URL(fileURLWithPath: "/bundle/a.m4a")

@Test func downloadedCopyWinsOverEverything() {
    let source = EpisodeSource.resolve(path: "a.m4a", base: base, downloaded: downloaded, bundled: bundled)
    #expect(source == .local(downloaded))
}

@Test func bundledCopyWinsOverServer() {
    let source = EpisodeSource.resolve(path: "a.m4a", base: base, downloaded: nil, bundled: bundled)
    #expect(source == .local(bundled))
}

@Test func fallsBackToServer() {
    let source = EpisodeSource.resolve(path: "a.m4a", base: base, downloaded: nil, bundled: nil)
    #expect(source == .remote(URL(string: "https://pub-abc.r2.dev/a.m4a")!))
}

@Test func serverURLJoinsWithOrWithoutTrailingSlash() {
    let withSlash = URL(string: "https://pub-abc.r2.dev/")!
    #expect(EpisodeSource.resolve(path: "a.m4a", base: withSlash, downloaded: nil, bundled: nil)?.url.absoluteString
            == "https://pub-abc.r2.dev/a.m4a")
    #expect(EpisodeSource.resolve(path: "a.m4a", base: base, downloaded: nil, bundled: nil)?.url.absoluteString
            == "https://pub-abc.r2.dev/a.m4a")
}

@Test func nothingAvailableIsNil() {
    #expect(EpisodeSource.resolve(path: "a.m4a", base: nil, downloaded: nil, bundled: nil) == nil)
}

@Test func onlyServerSourcesAreRemote() {
    #expect(EpisodeSource.remote(base).isRemote)
    #expect(!EpisodeSource.local(bundled).isRemote)
}

private let good = Data(#"{"episodes": [{"id": "a", "title": "A", "subtitle": "S", "file": "a.m4a", "durationSeconds": 10}]}"#.utf8)
private let empty = Data(#"{"episodes": []}"#.utf8)
private let broken = Data("not json".utf8)

@Test func firstValidSkipsMissingBrokenAndEmptyCandidates() {
    #expect(EpisodeCatalog.firstValid([nil, broken, empty, good]).map(\.id) == ["a"])
}

@Test func firstValidPrefersTheEarlierCandidate() {
    let other = Data(#"{"episodes": [{"id": "b", "title": "B", "subtitle": "S", "file": "b.m4a", "durationSeconds": 10}]}"#.utf8)
    #expect(EpisodeCatalog.firstValid([other, good]).map(\.id) == ["b"])
}

@Test func firstValidIsEmptyWhenNothingUsable() {
    #expect(EpisodeCatalog.firstValid([nil, broken, empty]).isEmpty)
    #expect(EpisodeCatalog.firstValid([]).isEmpty)
}
