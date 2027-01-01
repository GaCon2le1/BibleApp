import Foundation

/// Inspect only the two files published together by the downloader. An I/O
/// error (e.g. data protection while locked) is not evidence of corruption.
public struct ChapterDownloadIndex: Sendable {
    public enum Status: Equatable, Sendable {
        case complete(Int64), incomplete, unavailable
    }

    public static func status(at folder: URL) -> Status {
        do {
            var total: Int64 = 0
            for name in ["chapter.mp3", "chapter.verses.json"] {
                let file = folder.appending(component: name)
                let values = try file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
                guard let bytes = values.fileSize, let regular = values.isRegularFile else { return .unavailable }
                guard regular, bytes > 0 else { return .incomplete }
                total += Int64(bytes)
            }
            return .complete(total)
        } catch let error as CocoaError where [.fileNoSuchFile, .fileReadNoSuchFile].contains(error.code) {
            return .incomplete
        } catch {
            return .unavailable
        }
    }

    /// Only call before starting new transfers. Never discard a published chapter.
    public static func scan(root: URL, valid: (String) -> Bool) throws -> [String: Status] {
        let fm = FileManager.default
        var result = [String: Status]()
        for folder in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
            let id = folder.lastPathComponent
            if id.hasPrefix(".partial-"), UUID(uuidString: String(id.dropFirst(9))) != nil {
                try? fm.removeItem(at: folder)
            } else if valid(id) {
                result[id] = status(at: folder)
            }
        }
        return result
    }
}
