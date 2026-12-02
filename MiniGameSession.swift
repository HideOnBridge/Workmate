import Foundation

/// Counts active play separately from the physics step, including slow frames.
struct MiniGameBreakClock {
    private(set) var elapsed = 0.0
    private(set) var nextBreak = 180.0
    private(set) var isDue = false
    var remaining: Double { max(0, nextBreak - elapsed) }

    mutating func reset() { self = MiniGameBreakClock() }
    mutating func advance(by seconds: Double, playing: Bool) {
        guard playing, !isDue, seconds.isFinite, seconds > 0 else { return }
        elapsed += seconds
        isDue = elapsed >= nextBreak
    }
    mutating func extendOneMinute() {
        guard isDue else { return }
        nextBreak = elapsed + 60
        isDue = false
    }
}
