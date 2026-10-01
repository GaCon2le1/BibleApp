import Foundation
import BibleFeedKit

/// The episode list. It shows what is on hand at once — the last list fetched
/// from the server, else the bundled one — then `refresh()` replaces it with
/// the server's.
@Observable
final class EpisodeLibrary {
    static let shared = EpisodeLibrary()

    private(set) var episodes: [Episode]

    private static var cacheURL: URL {
        AudioConfig.cacheDirectory.appending(path: "episodes.json")
    }

    init(bundle: Bundle = .main) {
        let cached = try? Data(contentsOf: Self.cacheURL)
        let bundled = bundle.url(forResource: "episodes", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
        episodes = EpisodeCatalog.firstValid([cached, bundled])
    }

    /// Fetches the list from the server and keeps it. A failed, broken or
    /// empty answer leaves the current list alone.
    func refresh() async {
        guard let base = AudioConfig.baseURL,
              let data = await EpisodeStore.fetch(base.appending(path: "episodes.json")) else { return }
        let fetched = EpisodeCatalog.firstValid([data])
        guard !fetched.isEmpty else { return }
        try? data.write(to: Self.cacheURL, options: .atomic)
        episodes = fetched
    }
}
