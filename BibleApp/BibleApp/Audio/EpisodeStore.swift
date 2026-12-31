import Foundation
import BibleFeedKit

/// Finds the audio and transcript for an episode: a download, a copy bundled
/// in the app, or the server.
enum EpisodeStore {
    static func audioSource(for episode: Episode, bundle: Bundle = .main) -> EpisodeSource? {
        EpisodeSource.resolve(path: episode.file,
                              base: AudioConfig.baseURL,
                              downloaded: downloadedURL(for: episode),
                              bundled: bundledURL(for: episode.file, in: bundle))
    }

    /// The downloaded audio file, if the user downloaded this episode.
    static func downloadedURL(for episode: Episode) -> URL? {
        existing(AudioConfig.downloadsDirectory.appending(path: episode.file))
    }

    /// The episode's karaoke transcript, if it has one and it can be read.
    /// A transcript fetched from the server is kept in the cache, so the next
    /// play (and any offline play) needs no network.
    static func transcript(for episode: Episode, bundle: Bundle = .main) async -> Transcript? {
        guard let path = episode.transcript else { return nil }
        let cached = AudioConfig.cacheDirectory.appending(path: path)
        let source = EpisodeSource.resolve(path: path,
                                           base: AudioConfig.baseURL,
                                           downloaded: existing(cached),
                                           bundled: bundledURL(for: path, in: bundle))
        switch source {
        case .local(let url):
            return try? Transcript.decode(Data(contentsOf: url))
        case .remote(let url):
            guard let data = await fetch(url),
                  let transcript = try? Transcript.decode(data) else { return nil }
            try? data.write(to: cached, options: .atomic)
            return transcript
        case nil:
            return nil
        }
    }

    /// The body at `url`, or nil unless the server answered 200. Always asks
    /// the server, so a fresh episode list is never hidden by the URL cache.
    static func fetch(_ url: URL) async -> Data? {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    private static func bundledURL(for file: String, in bundle: Bundle) -> URL? {
        bundle.url(forResource: (file as NSString).deletingPathExtension,
                   withExtension: (file as NSString).pathExtension)
    }

    private static func existing(_ url: URL) -> URL? {
        FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
