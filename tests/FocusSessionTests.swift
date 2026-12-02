import Foundation

@main
struct FocusSessionTests {
    private static let start = Date(timeIntervalSince1970: 1_800_000_000)

    static func main() {
        let tests: [(String, () throws -> Void)] = [
            ("initial state and countdown", countdown),
            ("pause and resume exclude paused time", pauseResume),
            ("completion emits once at the planned boundary", completion),
            ("sleep does not add extra completed minutes", longSleep),
            ("pause at deadline preserves completion", latePause),
            ("cancel and invalid transitions", cancellation),
            ("restart replaces finished state", restart),
            ("Codable active, paused and finished restoration", persistence),
            ("fractional pauses do not lose timer precision", fractional),
            ("bounded durations and backwards clock", bounds),
            ("timed quiet expiry and independent end", quiet)
        ]
        do {
            for (name, test) in tests { try test(); print("PASS: \(name)") }
            print("\(tests.count) focus session tests passed")
        } catch {
            fputs("FAIL: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func countdown() throws {
        var session = FocusSession()
        try expect(session.phase == .idle && session.remainingSeconds(at: start) == 0, "idle timer")
        try expect(session.progress(at: start) == 0, "idle progress")
        session.start(minutes: 25, now: start)
        try expect(session.phase == .focusing && session.plannedSeconds == 1500, "focus starts")
        try expect(session.startedAt == start && session.deadline == start.addingTimeInterval(1500), "wall-clock deadline")
        try expect(session.remainingSeconds(at: start.addingTimeInterval(60)) == 1440, "countdown")
        try expect(abs(session.progress(at: start.addingTimeInterval(750)) - 0.5) < 0.0001, "halfway progress")
    }

    private static func pauseResume() throws {
        var session = FocusSession()
        session.start(minutes: 25, now: start)
        session.pause(now: start.addingTimeInterval(600))
        try expect(session.phase == .paused && session.deadline == nil, "pause clears deadline")
        try expect(session.remainingSeconds(at: start.addingTimeInterval(5000)) == 900, "paused timer stays frozen")
        try expect(session.tick(now: start.addingTimeInterval(5000)) == nil, "paused session cannot finish")
        session.pause(now: start.addingTimeInterval(5000))
        session.resume(now: start.addingTimeInterval(5000))
        try expect(session.deadline == start.addingTimeInterval(5900), "new deadline excludes pause")
        session.resume(now: start.addingTimeInterval(5100))
        try expect(session.deadline == start.addingTimeInterval(5900), "repeated resume is harmless")
        try expect(session.tick(now: start.addingTimeInterval(5900)) == 25, "resumed session completes")
    }

    private static func completion() throws {
        var session = FocusSession()
        session.start(minutes: 1, now: start)
        try expect(session.tick(now: start.addingTimeInterval(59.9)) == nil, "not early")
        try expect(session.remainingSeconds(at: start.addingTimeInterval(59.9)) == 1, "partial second rounds up")
        try expect(session.tick(now: start.addingTimeInterval(60)) == 1, "complete at boundary")
        try expect(session.phase == .finished && session.completedAt == start.addingTimeInterval(60), "finished state")
        try expect(session.progress(at: start.addingTimeInterval(60)) == 1, "finished progress")
        try expect(session.tick(now: start.addingTimeInterval(61)) == nil, "completion cannot emit twice")
    }

    private static func longSleep() throws {
        var session = FocusSession()
        session.start(minutes: 45, now: start)
        try expect(session.tick(now: start.addingTimeInterval(12 * 3600)) == 45, "sleep cannot inflate minutes")
        try expect(session.completedAt == start.addingTimeInterval(45 * 60), "history uses planned finish time")
        try expect(session.remainingSeconds(at: start) == 0, "finished session stays done")
    }

    private static func latePause() throws {
        var session = FocusSession()
        session.start(minutes: 1, now: start)
        session.pause(now: start.addingTimeInterval(60))
        try expect(session.tick(now: start.addingTimeInterval(60)) == 1, "pause cannot swallow just-due completion")
    }

    private static func cancellation() throws {
        var session = FocusSession()
        session.pause(now: start)
        session.resume(now: start)
        try expect(session.phase == .idle, "invalid transitions stay idle")
        session.start(minutes: 25, now: start)
        session.cancel()
        try expect(session.phase == .idle && session.startedAt == nil && session.deadline == nil, "cancel resets")
        try expect(session.tick(now: start.addingTimeInterval(10_000)) == nil, "cancelled session never records")
    }

    private static func restart() throws {
        var session = FocusSession()
        session.start(minutes: 1, now: start)
        _ = session.tick(now: start.addingTimeInterval(60))
        session.start(minutes: 60, now: start.addingTimeInterval(100))
        try expect(session.phase == .focusing && session.completedAt == nil && session.plannedSeconds == 3600, "fresh session")
        try expect(session.tick(now: start.addingTimeInterval(3700)) == 60, "fresh session emits its own completion")
        session.acknowledgeCompletion()
        try expect(session.phase == .idle, "acknowledge ends finished callout")
    }

    private static func persistence() throws {
        var session = FocusSession()
        session.start(minutes: 25, now: start)
        var restored = try roundtrip(session)
        try expect(restored.remainingSeconds(at: start.addingTimeInterval(600)) == 900, "restored active clock")
        restored.pause(now: start.addingTimeInterval(600))
        restored = try roundtrip(restored)
        try expect(restored.phase == .paused && restored.remainingSeconds(at: start.addingTimeInterval(7000)) == 900, "restored paused clock")
        restored.resume(now: start.addingTimeInterval(7000))
        _ = restored.tick(now: start.addingTimeInterval(7900))
        restored = try roundtrip(restored)
        try expect(restored.phase == .finished && restored.tick(now: start.addingTimeInterval(8000)) == nil, "persisted completion is not replayed")
    }

    private static func fractional() throws {
        var session = FocusSession()
        session.start(minutes: 1, now: start)
        session.pause(now: start.addingTimeInterval(0.4))
        session.resume(now: start.addingTimeInterval(10))
        session.pause(now: start.addingTimeInterval(10.4))
        session.resume(now: start.addingTimeInterval(20))
        let expected = start.addingTimeInterval(79.2)
        try expect(abs((session.deadline ?? start).timeIntervalSince(expected)) < 0.001, "fractional time preserved")
    }

    private static func bounds() throws {
        var session = FocusSession()
        session.start(minutes: Int.max, now: start)
        try expect(session.plannedSeconds == 180 * 60, "upper bound")
        session.start(minutes: -1, now: start)
        try expect(session.plannedSeconds == 60, "lower bound")
        try expect(session.remainingSeconds(at: start.addingTimeInterval(-1000)) == 60, "backwards clock cannot increase duration")
        try expect(session.progress(at: start.addingTimeInterval(-1000)) == 0, "progress cannot go negative")
    }

    private static func quiet() throws {
        var quiet = TimedQuiet()
        try expect(!quiet.active(at: start), "quiet idle")
        quiet.start(minutes: 30, now: start)
        try expect(quiet.active(at: start.addingTimeInterval(1799)), "active before expiry")
        try expect(!quiet.active(at: start.addingTimeInterval(1800)), "inactive exactly at expiry")
        quiet = try JSONDecoder().decode(TimedQuiet.self, from: JSONEncoder().encode(quiet))
        try expect(quiet.until == start.addingTimeInterval(1800), "quiet persists")
        quiet.end()
        try expect(quiet.until == nil && !quiet.active(at: start), "manual end")
        quiet.start(minutes: Int.max, now: start)
        try expect(quiet.until == start.addingTimeInterval(8 * 3600), "quiet upper bound")
    }

    private static func roundtrip(_ session: FocusSession) throws -> FocusSession {
        try JSONDecoder().decode(FocusSession.self, from: JSONEncoder().encode(session))
    }

    private static func expect(_ value: @autoclosure () -> Bool, _ message: String) throws {
        guard value() else { throw Failure(description: message) }
    }

    private struct Failure: Error, CustomStringConvertible { let description: String }
}
