import Foundation

/// Each outage gets a small retry budget. A successful seek or a transient
/// .playing notification alone does not prove the stream has recovered.
public struct ChapterRecovery: Sendable {
    public init() {}
    public private(set) var attempts = 0
    private var retryPosition = 0.0

    public mutating func nextDelay(position: Double) -> Duration? {
        guard attempts < 2 else { return nil }
        attempts += 1
        retryPosition = position
        return .seconds(attempts == 1 ? 2 : 5)
    }

    public mutating func advanced(to position: Double) {
        if attempts > 0, position >= retryPosition + 10 { self = Self() }
    }
}
