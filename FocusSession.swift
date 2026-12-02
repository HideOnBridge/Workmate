import Foundation

public enum FocusPhase: String, Codable, Sendable {
    case idle, focusing, paused, finished
}

/// A wall-clock focus timer. All clock reads are supplied by the caller so the
/// timer behaves the same after suspension or a persisted-state restore.
public struct FocusSession: Codable, Equatable, Sendable {
    public private(set) var phase: FocusPhase = .idle
    public private(set) var plannedSeconds: Int = 25 * 60
    public private(set) var startedAt: Date?
    public private(set) var deadline: Date?
    public private(set) var completedAt: Date?
    private var pausedRemaining: TimeInterval = 0

    public init() {}

    /// Durations are bounded to 1...180 minutes to keep malformed inputs from
    /// overflowing date arithmetic. A new start replaces any previous session.
    public mutating func start(minutes: Int, now: Date = Date()) {
        plannedSeconds = min(max(minutes, 1), 180) * 60
        phase = .focusing
        startedAt = now
        deadline = now.addingTimeInterval(TimeInterval(plannedSeconds))
        completedAt = nil
        pausedRemaining = 0
    }

    public func remainingSeconds(at now: Date = Date()) -> Int {
        Int(ceil(remainingInterval(at: now)))
    }

    public func progress(at now: Date = Date()) -> Double {
        guard phase != .idle else { return 0 }
        guard phase != .finished else { return 1 }
        return min(max(1 - remainingInterval(at: now) / Double(plannedSeconds), 0), 1)
    }

    public mutating func pause(now: Date = Date()) {
        guard phase == .focusing else { return }
        let remaining = remainingInterval(at: now)
        // Leave an expired session eligible for tick(), which emits the single
        // completion event. Pausing must never silently discard that event.
        guard remaining > 0 else { return }
        pausedRemaining = remaining
        deadline = nil
        phase = .paused
    }

    public mutating func resume(now: Date = Date()) {
        guard phase == .paused else { return }
        deadline = now.addingTimeInterval(pausedRemaining)
        pausedRemaining = 0
        phase = .focusing
    }

    public mutating func cancel() {
        phase = .idle
        startedAt = nil
        deadline = nil
        completedAt = nil
        pausedRemaining = 0
    }

    /// Completes a session once, returning its planned duration in minutes.
    /// completedAt is the actual deadline, not the wake time; a suspended Mac
    /// therefore cannot add hours of extra focus time or shift the finish date.
    /// Persist the returned finished state together with the history update.
    @discardableResult
    public mutating func tick(now: Date = Date()) -> Int? {
        guard phase == .focusing, let deadline, now >= deadline else { return nil }
        phase = .finished
        completedAt = deadline
        self.deadline = nil
        pausedRemaining = 0
        return plannedSeconds / 60
    }

    public mutating func acknowledgeCompletion() {
        guard phase == .finished else { return }
        cancel()
    }

    private func remainingInterval(at now: Date) -> TimeInterval {
        let remaining: TimeInterval
        switch phase {
        case .idle, .finished: remaining = 0
        case .paused: remaining = pausedRemaining
        case .focusing: remaining = deadline?.timeIntervalSince(now) ?? 0
        }
        return min(max(remaining, 0), TimeInterval(plannedSeconds))
    }
}

/// A temporary meeting/quiet period independent of the manual pause setting.
public struct TimedQuiet: Codable, Equatable, Sendable {
    public private(set) var until: Date?

    public init(until: Date? = nil) { self.until = until }

    public mutating func start(minutes: Int, now: Date = Date()) {
        let boundedMinutes = min(max(minutes, 1), 8 * 60)
        until = now.addingTimeInterval(TimeInterval(boundedMinutes * 60))
    }

    public mutating func end() { until = nil }

    public func active(at now: Date = Date()) -> Bool {
        until.map { $0 > now } ?? false
    }
}
