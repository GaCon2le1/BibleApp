import Foundation
import BibleFeedKit

/// Downloads episodes for offline listening. A download is the audio file in
/// `AudioConfig.downloadsDirectory`, named as in the catalog, and an episode
/// is downloaded exactly when that file exists. Everything is keyed by
/// `Episode.file`.
///
/// It uses a background session, so a download goes on when the app is left.
/// A download that finishes while the app is not running is saved the next
/// time the app starts.
@Observable
final class DownloadManager: NSObject {
    static let shared = DownloadManager()

    /// Fraction done (0...1) of each running download.
    private(set) var progress: [String: Double] = [:]
    /// Files in the downloads directory.
    private(set) var downloaded: Set<String>
    var alertMessage: String?

    @ObservationIgnored private var session: URLSession!

    private override init() {
        let names = (try? FileManager.default.contentsOfDirectory(
            atPath: AudioConfig.downloadsDirectory.path)) ?? []
        downloaded = Set(names)
        super.init()
        let configuration = URLSessionConfiguration.background(withIdentifier: "com.trailbyte.bible.downloads")
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        // Show the downloads that were running when the app last quit.
        session.getAllTasks { tasks in
            let files = tasks.compactMap(\.taskDescription)
            Task { @MainActor in
                for file in files where DownloadManager.shared.progress[file] == nil {
                    DownloadManager.shared.progress[file] = 0
                }
            }
        }
    }

    func download(_ episode: Episode) {
        guard let base = AudioConfig.baseURL,
              progress[episode.file] == nil,
              !downloaded.contains(episode.file) else { return }
        let task = session.downloadTask(with: base.appending(path: episode.file))
        task.taskDescription = episode.file
        progress[episode.file] = 0
        task.resume()
        // Fetch the karaoke transcript now so it works offline too.
        Task { _ = await EpisodeStore.transcript(for: episode) }
    }

    func cancel(_ episode: Episode) {
        let file = episode.file
        progress[file] = nil
        session.getAllTasks { tasks in
            tasks.filter { $0.taskDescription == file }.forEach { $0.cancel() }
        }
    }

    func delete(_ episode: Episode) {
        try? FileManager.default.removeItem(at: AudioConfig.downloadsDirectory.appending(path: episode.file))
        downloaded.remove(episode.file)
    }

    private func finish(_ file: String, saved: Bool, reportFailure: Bool = true) {
        progress[file] = nil
        if saved {
            downloaded.insert(file)
        } else if reportFailure {
            alertMessage = "Couldn't download this episode."
        }
    }
}

extension DownloadManager: URLSessionDownloadDelegate {
    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didFinishDownloadingTo location: URL) {
        guard let file = downloadTask.taskDescription else { return }
        // The temporary file is deleted when this method returns, so it is
        // moved here, not on the main actor.
        var saved = false
        if (downloadTask.response as? HTTPURLResponse)?.statusCode == 200 {
            let destination = AudioConfig.downloadsDirectory.appending(path: file)
            try? FileManager.default.removeItem(at: destination)
            saved = (try? FileManager.default.moveItem(at: location, to: destination)) != nil
        }
        Task { @MainActor [saved] in DownloadManager.shared.finish(file, saved: saved) }
    }

    nonisolated func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                                didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                                totalBytesExpectedToWrite: Int64) {
        guard let file = downloadTask.taskDescription, totalBytesExpectedToWrite > 0 else { return }
        let fraction = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        Task { @MainActor in
            // Not after a cancel or finish, which cleared the entry.
            if DownloadManager.shared.progress[file] != nil {
                DownloadManager.shared.progress[file] = fraction
            }
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask,
                                didCompleteWithError error: (any Error)?) {
        guard let error, let file = task.taskDescription else { return }
        let cancelled = (error as? URLError)?.code == .cancelled
        Task { @MainActor in
            DownloadManager.shared.finish(file, saved: false, reportFailure: !cancelled)
        }
    }
}
