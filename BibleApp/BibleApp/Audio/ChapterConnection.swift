import Network
import Foundation

/// Only watch for connectivity while a remote chapter is actually stalled.
/// The first satisfied path is a hint to retry, never proof of server health.
enum ChapterConnection {
    nonisolated static func wait(backoff: Duration) async throws -> Bool {
        try await Task.sleep(for: backoff)
        let monitor = NWPathMonitor()
        let (paths, continuation) = AsyncStream<Bool>.makeStream(bufferingPolicy: .bufferingNewest(1))
        monitor.pathUpdateHandler = { path in
            if path.status == .satisfied { continuation.yield(true) }
        }
        monitor.start(queue: DispatchQueue(label: "ribbon.chapter.connection", qos: .utility))
        let deadline = Task {
            try await Task.sleep(for: .seconds(45))
            continuation.finish()
        }
        defer {
            deadline.cancel()
            monitor.cancel()
            continuation.finish()
        }
        for await _ in paths { return true }
        return false
    }
}
