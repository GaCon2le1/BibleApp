import Foundation

/// Where remote audio lives and where this device keeps it.
nonisolated enum AudioConfig {
    /// The R2 bucket's public URL, e.g. `https://pub-xxxx.r2.dev`. Nil until
    /// the bucket exists (docs/audio-hosting.md); the app then plays only the
    /// episodes bundled with it.
    static let baseURL: URL? = nil

    /// Episodes the user downloaded. Kept out of backups, and unlike Caches
    /// iOS never purges it.
    static var downloadsDirectory: URL {
        directory(.applicationSupportDirectory, "Episodes", excludeFromBackup: true)
    }

    /// Copies that can be fetched again (the episode list, transcripts); iOS
    /// may purge it.
    static var cacheDirectory: URL {
        directory(.cachesDirectory, "Audio", excludeFromBackup: false)
    }

    private static func directory(_ base: FileManager.SearchPathDirectory, _ name: String,
                                  excludeFromBackup: Bool) -> URL {
        let manager = FileManager.default
        var url = manager.urls(for: base, in: .userDomainMask)[0]
            .appending(path: name, directoryHint: .isDirectory)
        try? manager.createDirectory(at: url, withIntermediateDirectories: true)
        if excludeFromBackup {
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? url.setResourceValues(values)
        }
        return url
    }
}
