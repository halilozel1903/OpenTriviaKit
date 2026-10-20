import Foundation

/// Keeps requests at least `interval` seconds apart: each caller of ``acquire()`` gets the next
/// free slot and waits for it, so concurrent callers go out one after another, in order.
///
/// Open Trivia DB allows one request every 5 seconds per IP address, which is the default.
public actor RequestSpacer {
    public nonisolated let interval: TimeInterval

    private let now: @Sendable () -> TimeInterval
    private let sleep: @Sendable (TimeInterval) async throws -> Void
    private var nextSlot: TimeInterval?

    /// - Parameter interval: The least time between two requests, in seconds.
    public init(interval: TimeInterval = 5) {
        let clock = ContinuousClock()
        let origin = clock.now
        self.init(
            interval: interval,
            now: {
                let elapsed = origin.duration(to: clock.now)
                return Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            },
            sleep: { seconds in
                try await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
            }
        )
    }

    /// A spacer with its own clock, for tests.
    public init(
        interval: TimeInterval,
        now: @escaping @Sendable () -> TimeInterval,
        sleep: @escaping @Sendable (TimeInterval) async throws -> Void
    ) {
        self.interval = max(0, interval)
        self.now = now
        self.sleep = sleep
    }

    /// Waits until a request may start. The slot is reserved before waiting, so a caller arriving
    /// meanwhile is queued behind this one.
    public func acquire() async throws {
        try Task.checkCancellation()
        let current = now()
        let start = max(current, nextSlot ?? current)
        nextSlot = start + interval
        if start > current {
            try await sleep(start - current)
        }
    }

    /// Pushes the next free slot back to at least `seconds` from now, after the server said to
    /// slow down.
    public func backOff(_ seconds: TimeInterval) {
        let later = now() + seconds
        nextSlot = max(nextSlot ?? later, later)
    }

    /// Seconds until the next request may start; 0 when it may start now.
    public var waitBeforeNextRequest: TimeInterval {
        max(0, (nextSlot ?? 0) - now())
    }
}
