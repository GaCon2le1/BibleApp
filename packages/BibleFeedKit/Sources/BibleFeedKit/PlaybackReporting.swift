/// One gate per loaded recording. It holds no content or identifiers.
/// A pause, loop or reconnect is still the same play.
public struct PlaybackReporting: Sendable {
    private enum State: Sendable { case waiting, skipped, started, completed }
    private var state = State.waiting
    private var failed = false

    public init() {}

    public mutating func start(sharing: Bool) -> Bool {
        guard !failed, state == .waiting else { return false }
        state = sharing ? .started : .skipped
        return sharing
    }

    public mutating func complete(sharing: Bool) -> Bool {
        guard !failed, state == .started else { return false }
        state = .completed
        return sharing
    }

    public mutating func fail(sharing: Bool) -> Bool {
        guard !failed else { return false }
        failed = true
        return sharing
    }
}
