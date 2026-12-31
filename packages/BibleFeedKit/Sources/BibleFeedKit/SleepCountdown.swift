/// Counts listening time independently of the position of either audio track.
/// Rewinding, skipping and looping a recording never change the deadline.
public struct SleepCountdown: Sendable {
    public enum Next: Sendable { case finish, repeatVoice, ambience }
    private var remaining: Duration
    private var started: ContinuousClock.Instant?
    public let length: Int
    public var stopAtPrayerEnd: Bool

    public init(seconds: Int, stopAtPrayerEnd: Bool = false) {
        self.stopAtPrayerEnd = stopAtPrayerEnd
        length = max(0, seconds)
        remaining = .seconds(length)
    }

    public mutating func resume(at now: ContinuousClock.Instant) {
        if started == nil { started = now }
    }

    public mutating func pause(at now: ContinuousClock.Instant) {
        remaining = left(at: now)
        started = nil
    }

    private func left(at now: ContinuousClock.Instant) -> Duration {
        guard let started else { return remaining }
        return max(.zero, remaining - max(.zero, started.duration(to: now)))
    }

    public func seconds(at now: ContinuousClock.Instant) -> Double {
        left(at: now) / .seconds(1)
    }

    public func gain(at now: ContinuousClock.Instant, fadeSeconds: Double? = nil) -> Double {
        let fade = max(1, min(fadeSeconds ?? (stopAtPrayerEnd ? 10 : 15), Double(length) / 2))
        let ratio = min(1, seconds(at: now) / fade)
        return ratio * ratio
    }

    public func afterPrayer(at now: ContinuousClock.Instant, hasAmbience: Bool) -> Next {
        guard !stopAtPrayerEnd, seconds(at: now) > 0 else { return .finish }
        if hasAmbience { return .ambience }
        return seconds(at: now) > 15 ? .repeatVoice : .finish
    }
}
