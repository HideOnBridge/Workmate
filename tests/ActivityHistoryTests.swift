import Foundation

@main
struct ActivityHistoryTests {
    private static let calendar: Calendar = {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        value.locale = Locale(identifier: "en_US_POSIX")
        return value
    }()

    private static func date(_ day: Int, _ hour: Int = 10, _ minute: Int = 0, calendar: Calendar = calendar) -> Date {
        fullDate(2026, 11, day, hour, minute, calendar: calendar)
    }

    private static func fullDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 10, _ minute: Int = 0, calendar: Calendar = calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    static func main() {
        let tests: [(String, () throws -> Void)] = [
            ("legacy aggregate migration is idempotent", migration),
            ("zero migration marker survives roundtrip", zeroMigration),
            ("activity and completed focus summaries", summary),
            ("local midnight separates days", crossDay),
            ("undo keeps focus, legacy and other days", undo),
            ("undo removes latest completion despite append order", undoOrdering),
            ("history Codable preserves all data", roundtrip),
            ("daily chart fills missing days", chartDays),
            ("streak includes yesterday while today is empty", streak),
            ("CSV includes legacy counts and stable local dates", csv),
            ("retention respects local days", retention),
            ("day ranges survive daylight saving transitions", daylightSaving),
            ("invalid focus duration does not count as completion", invalidFocus)
        ]
        do {
            for (name, test) in tests { try test(); print("PASS: \(name)") }
            print("\(tests.count) activity history tests passed")
        } catch { fputs("FAIL: \(error)\n", stderr); exit(1) }
    }

    private static func migration() throws {
        var history = ActivityHistory()
        let now = date(20, 15)
        try expect(history.importLegacy(counts: [.water: 4, .movement: 2, .eyes: 1], day: date(20), now: now, calendar: calendar), "first legacy import")
        try expect(!history.importLegacy(counts: [.water: 20], day: date(20, 12), now: now, calendar: calendar), "same-day import ignored")
        history.record(.water, at: now)
        let today = history.summary(on: now, calendar: calendar)
        try expect(today.count(for: .water) == 5 && today.totalActivities == 8, "events add to baseline exactly once")
        try expect(history.events.count == 1, "legacy totals do not fabricate events")
        try expect(!history.importLegacy(counts: [.water: 5], day: date(21), now: now, calendar: calendar), "future baseline rejected")
    }

    private static func zeroMigration() throws {
        var history = ActivityHistory()
        history.importLegacy(counts: [:], day: date(20), now: date(20), calendar: calendar)
        let data = try JSONEncoder().encode(history)
        var restored = try JSONDecoder().decode(ActivityHistory.self, from: data)
        try expect(!restored.importLegacy(counts: [.water: 5], day: date(20), now: date(20), calendar: calendar), "zero baseline is an import marker")
        try expect(restored.summary(on: date(20), calendar: calendar).totalActivities == 0, "zero marker not an activity")
    }

    private static func summary() throws {
        var history = ActivityHistory()
        history.record(.water, at: date(20, 9))
        history.record(.water, at: date(20, 10))
        history.record(.movement, at: date(20, 11))
        history.record(.eyes, at: date(20, 12))
        history.recordFocus(minutes: 25, at: date(20, 13))
        history.recordFocus(minutes: 45, at: date(20, 14))
        let today = history.summary(on: date(20), calendar: calendar)
        try expect(today.count(for: .water) == 2 && today.count(for: .movement) == 1 && today.count(for: .eyes) == 1, "category counts")
        try expect(today.totalActivities == 4 && today.focusMinutes == 70 && today.focusSessions == 2, "focus counted separately")
    }

    private static func crossDay() throws {
        var history = ActivityHistory()
        history.record(.water, at: date(20, 23, 59))
        history.record(.eyes, at: date(21, 0, 0))
        try expect(history.summary(on: date(20), calendar: calendar).count(for: .water) == 1, "last minute before midnight")
        let nextDay = history.summary(on: date(21), calendar: calendar)
        try expect(nextDay.count(for: .water) == 0 && nextDay.count(for: .eyes) == 1, "next local day")
    }

    private static func undo() throws {
        var history = ActivityHistory()
        history.importLegacy(counts: [.water: 5], day: date(20), now: date(20), calendar: calendar)
        history.record(.water, at: date(19))
        history.record(.eyes, at: date(20, 10))
        history.recordFocus(minutes: 25, at: date(20, 11))
        history.record(.movement, at: date(21))
        try expect(history.canUndoReminder(on: date(20, 12), calendar: calendar), "today's real reminder can be undone")
        try expect(history.undoLastReminder(on: date(20, 12), calendar: calendar) == .eyes, "focus and future events skipped")
        try expect(history.undoLastReminder(on: date(20, 12), calendar: calendar) == nil, "past days and imported baseline retained")
        let today = history.summary(on: date(20), calendar: calendar)
        try expect(today.count(for: .water) == 5 && today.focusMinutes == 25 && today.count(for: .eyes) == 0, "undo preserves baseline and focus")
    }

    private static func undoOrdering() throws {
        var history = ActivityHistory()
        history.record(.water, at: date(20, 11))
        history.record(.movement, at: date(20, 9))
        history.record(.eyes, at: date(20, 11))
        try expect(history.undoLastReminder(on: date(20, 12), calendar: calendar) == .eyes, "tie uses last recorded")
        try expect(history.undoLastReminder(on: date(20, 12), calendar: calendar) == .water, "latest date rather than last appended")
    }

    private static func roundtrip() throws {
        var history = ActivityHistory()
        history.importLegacy(counts: [.water: 3, .eyes: 2], day: date(19), now: date(20), calendar: calendar)
        history.record(.movement, at: date(20))
        history.recordFocus(minutes: 25, at: date(20))
        let restored = try JSONDecoder().decode(ActivityHistory.self, from: JSONEncoder().encode(history))
        try expect(restored == history, "record IDs, dates and aggregate preserved")
        try expect(restored.summary(on: date(19), calendar: calendar).totalActivities == 5, "legacy summary preserved")
    }

    private static func chartDays() throws {
        var history = ActivityHistory()
        history.record(.water, at: date(18))
        history.record(.eyes, at: date(20))
        let days = history.summaries(days: 3, ending: date(20), calendar: calendar)
        try expect(days.count == 3 && days.map(\.totalActivities) == [1, 0, 1], "chart includes empty day in chronological order")
        try expect(days.first?.day == calendar.startOfDay(for: date(18)), "first day range inclusive")
        try expect(history.summaries(days: 0, ending: date(20), calendar: calendar).isEmpty, "empty range")
    }

    private static func streak() throws {
        var history = ActivityHistory()
        history.record(.water, at: date(17))
        history.recordFocus(minutes: 25, at: date(18))
        history.record(.eyes, at: date(19))
        try expect(history.streak(asOf: date(20), calendar: calendar) == 3, "yesterday chain stays before today's first activity")
        history.record(.movement, at: date(20))
        try expect(history.streak(asOf: date(20, 12), calendar: calendar) == 4, "today extends chain")
        try expect(history.streak(asOf: date(22), calendar: calendar) == 0, "empty yesterday breaks chain")
    }

    private static func csv() throws {
        var history = ActivityHistory()
        history.importLegacy(counts: [.water: 2, .eyes: 1], day: date(19), now: date(20), calendar: calendar)
        history.record(.water, at: date(20, 0, 5))
        history.recordFocus(minutes: 25, at: date(20, 13))
        let export = history.csv(calendar: calendar)
        let expected = "日期,喝水次数,活动次数,护眼次数,专注分钟,完成专注次数\r\n2026-11-19,2,0,1,0,0\r\n2026-11-20,1,0,0,25,1\r\n"
        try expect(export == expected, "daily CSV export exactly includes all source records")
        try expect(ActivityHistory().csv(calendar: calendar).components(separatedBy: "\r\n").count == 2, "empty export contains header only")
    }

    private static func retention() throws {
        var history = ActivityHistory()
        history.importLegacy(counts: [.water: 2], day: date(17), now: date(20), calendar: calendar)
        history.record(.water, at: date(18, 0))
        history.record(.eyes, at: date(19))
        history.record(.movement, at: date(20))
        history.prune(now: date(20, 23), calendar: calendar, days: 3)
        try expect(history.importedDays.isEmpty && history.events.count == 3, "retain today and two prior local days")
        try expect(history.summary(on: date(18), calendar: calendar).totalActivities == 1, "midnight cutoff inclusive")
    }

    private static func daylightSaving() throws {
        var ny = calendar
        ny.timeZone = TimeZone(identifier: "America/New_York")!
        var history = ActivityHistory()
        let before = fullDate(2026, 10, 31, 23, 30, calendar: ny)
        let change = fullDate(2026, 11, 1, 12, calendar: ny)
        let after = fullDate(2026, 11, 2, 10, calendar: ny)
        history.record(.water, at: before)
        history.record(.water, at: change)
        history.record(.water, at: after)
        let days = history.summaries(days: 3, ending: after, calendar: ny)
        try expect(days.count == 3 && days.allSatisfy { $0.totalActivities == 1 }, "local day arithmetic handles 25-hour day")
        try expect(history.streak(asOf: after, calendar: ny) == 3, "streak follows local calendar across DST")
    }

    private static func invalidFocus() throws {
        var history = ActivityHistory()
        history.recordFocus(minutes: 0, at: date(20))
        history.recordFocus(minutes: -25, at: date(20))
        try expect(history.events.isEmpty, "invalid completed focus does not count")
        history.importLegacy(counts: [.water: -5], day: date(20), now: date(20), calendar: calendar)
        try expect(history.summary(on: date(20), calendar: calendar).totalActivities == 0, "negative aggregate normalized")
    }

    private static func expect(_ value: @autoclosure () -> Bool, _ message: String) throws {
        guard value() else { throw Failure(description: message) }
    }
    private struct Failure: Error, CustomStringConvertible { let description: String }
}
