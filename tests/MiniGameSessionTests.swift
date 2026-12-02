import Foundation

@main
struct MiniGameSessionTests {
    static func main() {
        let tests: [(String, () throws -> Void)] = [
            ("new game offers three minutes", initial),
            ("break becomes due exactly at three minutes", exactBoundary),
            ("paused and inactive sessions exclude time", paused),
            ("invalid and backwards deltas are ignored", invalidTime),
            ("slow foreground frames count actual elapsed time", stalledForeground),
            ("due clock stays frozen until acknowledged", dueFreeze),
            ("one-minute extension starts at acknowledgment", extensionTime),
            ("premature extension is ignored", prematureExtension),
            ("restart resets extended or due sessions", reset)
        ]
        do {
            for (name, test) in tests { try test(); print("PASS: \(name)") }
            print("\(tests.count) mini game session tests passed")
        } catch {
            fputs("FAIL: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func initial() throws {
        let clock = MiniGameBreakClock()
        try expect(clock.elapsed == 0 && clock.nextBreak == 180 && clock.remaining == 180 && !clock.isDue, "initial three-minute allowance")
    }

    private static func exactBoundary() throws {
        var clock = MiniGameBreakClock()
        clock.advance(by: 179.5, playing: true)
        try expect(!clock.isDue && clock.remaining == 0.5, "not early")
        clock.advance(by: 0.5, playing: true)
        try expect(clock.isDue && clock.elapsed == 180 && clock.remaining == 0, "due at exact boundary")
    }

    private static func paused() throws {
        var clock = MiniGameBreakClock()
        clock.advance(by: 60, playing: true)
        clock.advance(by: 10_000, playing: false)
        try expect(clock.elapsed == 60 && clock.remaining == 120 && !clock.isDue, "background or pause not counted")
        clock.advance(by: 120, playing: true)
        try expect(clock.isDue && clock.elapsed == 180, "resumed active time counts")
    }

    private static func invalidTime() throws {
        var clock = MiniGameBreakClock()
        for seconds in [Double.nan, .infinity, -.infinity, -1, 0] {
            clock.advance(by: seconds, playing: true)
        }
        try expect(clock.elapsed == 0 && clock.remaining == 180 && !clock.isDue, "invalid deltas cannot poison elapsed time")
        clock.advance(by: 1, playing: true)
        try expect(clock.elapsed == 1 && clock.remaining == 179, "clock remains usable")
    }

    private static func stalledForeground() throws {
        var clock = MiniGameBreakClock()
        clock.advance(by: 120, playing: true)
        clock.advance(by: 70, playing: true)
        try expect(clock.elapsed == 190 && clock.isDue && clock.remaining == 0, "wall time is independent of physics frame limit")
    }

    private static func dueFreeze() throws {
        var clock = MiniGameBreakClock()
        clock.advance(by: 180, playing: true)
        clock.advance(by: 100, playing: true)
        clock.advance(by: 100, playing: false)
        try expect(clock.elapsed == 180 && clock.isDue && clock.remaining == 0, "due overlay time not counted")
    }

    private static func extensionTime() throws {
        var clock = MiniGameBreakClock()
        clock.advance(by: 190, playing: true)
        clock.extendOneMinute()
        try expect(!clock.isDue && clock.elapsed == 190 && clock.nextBreak == 250 && clock.remaining == 60, "extension follows actual elapsed time")
        clock.advance(by: 59.5, playing: true)
        try expect(!clock.isDue && clock.remaining == 0.5, "extension not early")
        clock.advance(by: 0.5, playing: true)
        try expect(clock.isDue && clock.remaining == 0, "extension due exactly after one minute")
        clock.extendOneMinute()
        try expect(!clock.isDue && clock.nextBreak == 310 && clock.remaining == 60, "successive extensions get one minute")
    }

    private static func prematureExtension() throws {
        var clock = MiniGameBreakClock()
        clock.extendOneMinute()
        clock.advance(by: 80, playing: true)
        clock.extendOneMinute()
        try expect(clock.elapsed == 80 && clock.nextBreak == 180 && clock.remaining == 100 && !clock.isDue, "cannot extend before reminder")
    }

    private static func reset() throws {
        var clock = MiniGameBreakClock()
        clock.advance(by: 200, playing: true)
        clock.reset()
        try expect(clock.elapsed == 0 && clock.nextBreak == 180 && clock.remaining == 180 && !clock.isDue, "restart clears due state")
        clock.advance(by: 180, playing: true)
        clock.extendOneMinute()
        clock.advance(by: 30, playing: true)
        clock.reset()
        try expect(clock.elapsed == 0 && clock.nextBreak == 180 && clock.remaining == 180 && !clock.isDue, "restart clears extension")
    }

    private static func expect(_ value: @autoclosure () -> Bool, _ message: String) throws {
        guard value() else { throw Failure(description: message) }
    }
    private struct Failure: Error, CustomStringConvertible { let description: String }
}
