/// A system interruption grants at most one resume, revocable by pause,
/// headphone removal, failure or changing the current track.
public struct PlaybackInterruption: Sendable {
    private var pending = false

    public init() {}

    public mutating func begin(playing: Bool) {
        pending = pending || playing
    }

    public mutating func cancel() { pending = false }

    public mutating func end(shouldResume: Bool) -> Bool {
        defer { cancel() }
        return pending && shouldResume
    }
}
