import Foundation

@main
struct ReminderScheduleTests {
    private static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()

    private static func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    static func main() {
        let tests: [(String, () throws -> Void)] = [
            ("due, delivery and duplicate prevention", dueDelivery),
            ("snooze", snooze), ("completion and daily reset", completion),
            ("pause/resume", pause), ("skip today", skip), ("overnight quiet hours", quiet),
            ("unrelated settings preserve deadlines", settings), ("weekdays only", weekdays),
            ("Codable persistence", codable), ("startup recovery", recovery),
            ("simultaneous due batch is consumed once", simultaneousBatch),
            ("long sleep delivers one batch without catch-up", longSleep),
            ("due batch respects quiet hours and weekdays", forbiddenDelivery),
            ("projection quotas, ordering and source preservation", projection),
            ("projection crosses quiet hours and weekends", projectionBoundaries),
            ("disabled, paused and skipped schedules suppress delivery", suppressedDelivery),
            ("expired projections do not replay missed intervals", expiredProjection),
            ("expired projections respect the current quiet period", quietExpiredProjection),
            ("skipped-day projections resume from the current day", skippedDayProjection),
            ("quiet deferral stores the notification occurrence", normalizeQuiet),
            ("workday deferral stores the notification occurrence", normalizeWeekday),
            ("deferral preserves due occurrences and future snoozes", normalizePreservation),
            ("settings normalize expired quiet deadlines", normalizeSettings)
        ]
        do {
            for (name, test) in tests { try test(); print("PASS: \(name)") }
            print("\(tests.count) reminder schedule tests passed")
        } catch { fputs("FAIL: \(error)\n", stderr); exit(1) }
    }

    private static func onlyWater(_ interval: Int = 10) -> ReminderSettings {
        ReminderSettings(enabled: [.water: true, .movement: false, .eyes: false], intervalMinutes: [.water: interval], quietHoursEnabled: false)
    }
    private static func dueDelivery() throws {
        let start = date(2026, 11, 20, 9, 0)
        var s = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        try expect(s.dueReminders(now: start.addingTimeInterval(9 * 60)).isEmpty, "not due early")
        let due = start.addingTimeInterval(10 * 60)
        try expect(s.dueReminders(now: due) == [.water], "water due at interval")
        try expect(s.dueReminders(now: due.addingTimeInterval(1)) == [.water], "delivery failure can retry")
        let delivered = due.addingTimeInterval(1)
        s.markDelivered(.water, now: delivered)
        try expect(s.dueReminders(now: delivered).isEmpty, "successful delivery clears due state")
        try expect(s.deadlines[.water] == delivered.addingTimeInterval(10 * 60), "advance from now")
    }
    private static func snooze() throws {
        let start = date(2026, 11, 20, 9, 0); var s = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        let due = start.addingTimeInterval(10 * 60); s.markDelivered(.water, now: due); s.snooze(.water, minutes: 5, now: due)
        try expect(s.dueReminders(now: due.addingTimeInterval(4 * 60)).isEmpty, "snooze suppresses early delivery")
        try expect(s.dueReminders(now: due.addingTimeInterval(5 * 60)) == [.water], "eligible at snooze end")
    }
    private static func completion() throws {
        let start = date(2026, 11, 20, 9, 0); var s = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        let completedAt = start.addingTimeInterval(13 * 60); s.complete(.water, now: completedAt)
        try expect(s.completedToday[.water] == 1, "completion count")
        try expect(s.deadlines[.water] == completedAt.addingTimeInterval(10 * 60), "restart interval")
        s.complete(.water, now: date(2026, 11, 21, 9, 0))
        try expect(s.completedToday[.water] == 1 && s.completedToday[.movement] == 0, "reset at local midnight")
    }
    private static func pause() throws {
        let start = date(2026, 11, 20, 9, 0); var s = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        s.setPaused(true, now: start.addingTimeInterval(5 * 60))
        try expect(s.dueReminders(now: start.addingTimeInterval(10 * 60)).isEmpty, "paused reminder suppressed")
        let resumed = start.addingTimeInterval(30 * 60); s.setPaused(false, now: resumed)
        try expect(s.deadlines[.water] == resumed.addingTimeInterval(10 * 60), "resume restarts due interval")
        try expect(s.dueReminders(now: resumed).isEmpty, "resume avoids catch-up")
    }
    private static func skip() throws {
        let start = date(2026, 11, 20, 9, 0); var s = ReminderSchedule(settings: onlyWater(1), now: start, calendar: cal)
        s.skipToday(now: start)
        try expect(s.dueReminders(now: start.addingTimeInterval(60)).isEmpty, "skip covers today")
        try expect(s.dueReminders(now: date(2026, 11, 21, 0, 0)) == [.water], "skip expires next local day")
    }
    private static func quiet() throws {
        var settings = onlyWater(1); settings.quietHoursEnabled = true; settings.quietStartMinute = 1320; settings.quietEndMinute = 480
        let s = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 22, 30), calendar: cal)
        try expect(s.deadlines[.water] == date(2026, 11, 21, 8, 0), "deadline moves to quiet end")
        try expect(s.dueReminders(now: date(2026, 11, 21, 7, 59)).isEmpty, "overnight quiet suppresses")
        try expect(s.dueReminders(now: date(2026, 11, 21, 8, 0)) == [.water], "due at quiet end")
    }
    private static func settings() throws {
        var settings = ReminderSettings(intervalMinutes: [.water: 10, .movement: 20, .eyes: 30], quietHoursEnabled: false)
        let start = date(2026, 11, 20, 9, 0); var s = ReminderSchedule(settings: settings, now: start, calendar: cal)
        let water = s.deadlines[.water]; let move = s.deadlines[.movement]
        settings.dailyWaterGoal = 12; settings.quietHoursEnabled = true
        s.applySettings(settings, now: start.addingTimeInterval(5 * 60))
        try expect(s.deadlines[.water] == water && s.deadlines[.movement] == move, "unrelated edits preserve countdowns")
        settings.intervalMinutes[.movement] = 30; s.applySettings(settings, now: start.addingTimeInterval(6 * 60))
        try expect(s.deadlines[.movement] == start.addingTimeInterval(36 * 60), "affected interval resets")
    }
    private static func weekdays() throws {
        var settings = onlyWater(1); settings.weekdaysOnly = true
        let s = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 23, 59), calendar: cal) // Friday
        try expect(s.deadlines[.water] == date(2026, 11, 23, 0, 0), "weekend deadline moves to Monday")
        try expect(s.dueReminders(now: date(2026, 11, 21, 0, 1)).isEmpty, "weekend delivery suppressed")
    }
    private static func codable() throws {
        let start = date(2026, 11, 20, 9, 0)
        var schedule = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        schedule.complete(.water, now: start.addingTimeInterval(3 * 60))
        schedule.setPaused(true, now: start.addingTimeInterval(4 * 60))
        let data = try JSONEncoder().encode(schedule)
        let restored = try JSONDecoder().decode(ReminderSchedule.self, from: data)
        try expect(restored.deadlines == schedule.deadlines, "deadlines survive JSON persistence")
        try expect(restored.completedToday == schedule.completedToday, "activity counts survive JSON persistence")
        try expect(restored.paused && restored.calendar == cal, "pause and calendar survive JSON persistence")
    }
    private static func recovery() throws {
        let start = date(2026, 11, 20, 9, 0)
        var schedule = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        schedule.markDelivered(.water, now: start.addingTimeInterval(10 * 60))
        schedule.snooze(.water, minutes: 2, now: start.addingTimeInterval(10 * 60))
        schedule.complete(.water, now: start.addingTimeInterval(12 * 60))
        let futureDeadline = schedule.deadlines[.water]
        let restart = start.addingTimeInterval(60 * 60)
        schedule.recoverExpired(now: restart)
        try expect(schedule.deadlines[.water] == restart.addingTimeInterval(10 * 60), "expired deadline restarts from launch time")
        try expect(schedule.dueReminders(now: restart).isEmpty, "recovery prevents stale catch-up delivery")
        try expect(schedule.snoozeDeadlines[.water] == nil, "recovery clears stale snooze state")
        try expect(futureDeadline! < restart, "test begins after the stored deadline")

        let next = date(2026, 11, 21, 9, 0)
        schedule.recoverExpired(now: next)
        try expect(schedule.completedToday[.water] == 0, "recovery rolls daily stats on a new local day")
    }

    private static func simultaneousBatch() throws {
        let start = date(2026, 11, 20, 9, 0)
        let settings = ReminderSettings(intervalMinutes: [.water: 10, .movement: 10, .eyes: 10], quietHoursEnabled: false)
        var schedule = ReminderSchedule(settings: settings, now: start, calendar: cal)
        let due = start.addingTimeInterval(10 * 60)
        try expect(schedule.takeDueReminders(now: due) == ReminderKind.allCases, "all simultaneous reminders survive the batch")
        try expect(schedule.takeDueReminders(now: due).isEmpty, "same pulse cannot consume the batch again")
        for kind in ReminderKind.allCases {
            try expect(schedule.deadlines[kind] == due.addingTimeInterval(10 * 60), "each deadline advances once")
            try expect(schedule.completedToday[kind] == 0, "presentation does not count as completion")
        }
    }

    private static func longSleep() throws {
        let start = date(2026, 11, 20, 9, 0)
        let settings = ReminderSettings(intervalMinutes: [.water: 10, .movement: 20, .eyes: 30], quietHoursEnabled: false)
        var schedule = ReminderSchedule(settings: settings, now: start, calendar: cal)
        let wake = date(2026, 11, 20, 15, 0)
        try expect(schedule.takeDueReminders(now: wake) == ReminderKind.allCases, "long sleep yields one reminder per kind")
        try expect(schedule.takeDueReminders(now: wake.addingTimeInterval(1)).isEmpty, "missed intervals are not replayed")
        for kind in ReminderKind.allCases {
            try expect(schedule.deadlines[kind] == wake.addingTimeInterval(TimeInterval(settings.interval(for: kind) * 60)), "resume intervals start at wake time")
        }
    }

    private static func forbiddenDelivery() throws {
        var settings = onlyWater(1)
        settings.quietHoursEnabled = true
        settings.quietStartMinute = 22 * 60
        settings.quietEndMinute = 8 * 60
        var quietSchedule = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 21, 55), calendar: cal)
        let oldDeadline = quietSchedule.deadlines[.water]
        try expect(quietSchedule.takeDueReminders(now: date(2026, 11, 20, 22, 0)).isEmpty, "overdue reminder stays quiet after quiet hours begin")
        try expect(quietSchedule.deadlines[.water] == oldDeadline, "suppressed reminder is not consumed")
        try expect(quietSchedule.takeDueReminders(now: date(2026, 11, 21, 8, 0)) == [.water], "quiet reminder becomes eligible at quiet end")

        settings = onlyWater(1)
        settings.weekdaysOnly = true
        var weekdaySchedule = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 9, 0), calendar: cal)
        try expect(weekdaySchedule.takeDueReminders(now: date(2026, 11, 21, 9, 0)).isEmpty, "overdue weekday reminder does not fire on Saturday")
        try expect(weekdaySchedule.takeDueReminders(now: date(2026, 11, 23, 0, 0)) == [.water], "overdue weekday reminder resumes on Monday")
    }

    private static func projection() throws {
        let start = date(2026, 11, 20, 9, 0)
        let settings = ReminderSettings(intervalMinutes: [.water: 10, .movement: 20, .eyes: 30], quietHoursEnabled: false)
        var schedule = ReminderSchedule(settings: settings, now: start, calendar: cal)
        schedule.complete(.water, now: start)
        schedule.snooze(.eyes, minutes: 5, now: start)
        let deadlines = schedule.deadlines
        let snoozes = schedule.snoozeDeadlines
        let counts = schedule.completedToday
        let completionDay = schedule.completionDay
        let projected = schedule.projectedReminders(now: start)
        try expect(projected.count == ReminderKind.allCases.count * 6, "default projection reserves six requests per kind")
        for kind in ReminderKind.allCases {
            let perKind = projected.filter { $0.kind == kind }
            try expect(perKind.count == 6, "every enabled kind receives its full quota")
            try expect(perKind.first?.date == deadlines[kind], "projection begins at the stored or snoozed deadline")
            for index in 1..<perKind.count {
                try expect(perKind[index].date.timeIntervalSince(perKind[index - 1].date) == TimeInterval(settings.interval(for: kind) * 60), "projected cadence matches each kind's interval")
            }
        }
        try expect(zip(projected, projected.dropFirst()).allSatisfy { $0.date <= $1.date }, "combined requests are sorted by date")
        try expect(schedule.deadlines == deadlines && schedule.snoozeDeadlines == snoozes, "projection preserves live deadlines and snoozes")
        try expect(schedule.completedToday == counts && schedule.completionDay == completionDay, "projection preserves activity state")
        try expect(schedule.projectedReminders(now: start, limitPerKind: 0).isEmpty, "zero quota yields no requests")
        try expect(schedule.projectedReminders(now: start, limitPerKind: -1).isEmpty, "negative quota yields no requests")
    }

    private static func projectionBoundaries() throws {
        var settings = onlyWater(1)
        settings.weekdaysOnly = true
        settings.quietHoursEnabled = true
        settings.quietStartMinute = 22 * 60
        settings.quietEndMinute = 8 * 60
        let start = date(2026, 11, 20, 21, 58)
        let schedule = ReminderSchedule(settings: settings, now: start, calendar: cal)
        let projected = schedule.projectedReminders(now: start, limitPerKind: 3)
        try expect(projected.map(\.kind) == [.water, .water, .water], "single enabled kind receives the requested quota")
        try expect(projected.map(\.date) == [date(2026, 11, 20, 21, 59), date(2026, 11, 23, 8, 0), date(2026, 11, 23, 8, 1)], "projection skips overnight quiet hours and the full weekend")
    }

    private static func suppressedDelivery() throws {
        let start = date(2026, 11, 20, 9, 0)
        let due = start.addingTimeInterval(10 * 60)
        var settings = ReminderSettings(intervalMinutes: [.water: 10, .movement: 10, .eyes: 10], quietHoursEnabled: false)
        var disabled = ReminderSchedule(settings: settings, now: start, calendar: cal)
        settings.enabled[.water] = false
        settings.enabled[.movement] = false
        disabled.applySettings(settings, now: start)
        try expect(disabled.projectedReminders(now: start).allSatisfy { $0.kind == .eyes }, "disabled kinds are absent from projected notifications")
        try expect(disabled.takeDueReminders(now: due) == [.eyes], "disabled kinds are absent from a due batch")

        var paused = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        paused.setPaused(true, now: start)
        let pausedDeadline = paused.deadlines
        try expect(paused.takeDueReminders(now: due).isEmpty && paused.projectedReminders(now: due).isEmpty, "pause suppresses both local and projected delivery")
        try expect(paused.deadlines == pausedDeadline, "pause does not consume the deadline")

        var skipped = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        skipped.skipToday(now: start)
        try expect(skipped.takeDueReminders(now: due).isEmpty && skipped.projectedReminders(now: due).isEmpty, "skip suppresses both local and projected delivery today")
        let tomorrow = date(2026, 11, 21, 9, 0)
        try expect(skipped.projectedReminders(now: tomorrow).count == 6, "projection resumes after the skipped day")
        try expect(skipped.takeDueReminders(now: tomorrow) == [.water], "local delivery resumes after the skipped day")
    }

    private static func expiredProjection() throws {
        let start = date(2026, 11, 20, 9, 0)
        let schedule = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        let wake = date(2026, 11, 20, 15, 0)
        let originalDeadline = schedule.deadlines[.water]
        let upcoming = schedule.upcomingReminders(now: wake)
        let projected = schedule.projectedReminders(now: wake, limitPerKind: 3)
        try expect(upcoming.first?.date == wake, "expired upcoming date is the current eligible time")
        try expect(projected.map(\.date) == [wake, wake.addingTimeInterval(10 * 60), wake.addingTimeInterval(20 * 60)], "only one projected reminder is immediately eligible")
        try expect(schedule.deadlines[.water] == originalDeadline, "projection does not consume live due state")
        try expect(schedule.dueReminders(now: wake) == [.water], "local presentation can still consume the expired reminder")
    }

    private static func quietExpiredProjection() throws {
        var settings = onlyWater()
        settings.quietHoursEnabled = true
        settings.quietStartMinute = 22 * 60
        settings.quietEndMinute = 8 * 60
        let schedule = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 9, 0), calendar: cal)
        let now = date(2026, 11, 20, 23, 0)
        let projected = schedule.projectedReminders(now: now, limitPerKind: 2)
        try expect(projected.map(\.date) == [date(2026, 11, 21, 8, 0), date(2026, 11, 21, 8, 10)], "expired reminders project after the current quiet period")
        try expect(schedule.dueReminders(now: now).isEmpty, "local presentation also remains quiet")
    }

    private static func skippedDayProjection() throws {
        let start = date(2026, 11, 20, 9, 0)
        var schedule = ReminderSchedule(settings: onlyWater(), now: start, calendar: cal)
        schedule.skipToday(now: start)
        let tomorrow = date(2026, 11, 21, 9, 0)
        let projected = schedule.projectedReminders(now: tomorrow, limitPerKind: 2)
        try expect(projected.map(\.date) == [tomorrow, tomorrow.addingTimeInterval(10 * 60)], "next-day notifications do not include the skipped day's deadlines")
    }

    private static func normalizeQuiet() throws {
        var settings = onlyWater()
        settings.quietHoursEnabled = true
        settings.quietStartMinute = 22 * 60
        settings.quietEndMinute = 8 * 60
        var schedule = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 9, 0), calendar: cal)
        let wake = date(2026, 11, 20, 22, 0)
        let fireDate = date(2026, 11, 21, 8, 0)
        try expect(schedule.normalizeDeferredDeadlines(now: wake), "quiet wake reports a stored deadline change")
        try expect(schedule.deadlines[.water] == fireDate, "Friday's missed deadline becomes Saturday's quiet end")
        try expect(schedule.projectedReminders(now: wake, limitPerKind: 1).first?.date == schedule.deadlines[.water], "projected notification and stored occurrence match")
        try expect(!schedule.normalizeDeferredDeadlines(now: wake.addingTimeInterval(60)), "repeated quiet pulses preserve the same occurrence")
        try expect(schedule.dueReminders(now: fireDate) == [.water], "deferred reminder becomes due at the stored notification time")
        try expect(!schedule.normalizeDeferredDeadlines(now: fireDate), "delivery time remains unchanged while allowed")
    }

    private static func normalizeWeekday() throws {
        var settings = onlyWater()
        settings.weekdaysOnly = true
        var schedule = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 9, 0), calendar: cal)
        let weekend = date(2026, 11, 21, 9, 0)
        try expect(schedule.normalizeDeferredDeadlines(now: weekend), "weekend wake normalizes the old deadline")
        let monday = date(2026, 11, 23, 0, 0)
        try expect(schedule.deadlines[.water] == monday, "weekday-only occurrence moves to Monday")
        try expect(schedule.projectedReminders(now: weekend, limitPerKind: 1).first?.date == monday, "weekday projection matches persisted deadline")

        settings.quietHoursEnabled = true
        settings.quietStartMinute = 22 * 60
        settings.quietEndMinute = 8 * 60
        schedule = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 9, 0), calendar: cal)
        try expect(schedule.normalizeDeferredDeadlines(now: date(2026, 11, 20, 22, 0)), "quiet Friday deferral accounts for weekdays")
        try expect(schedule.deadlines[.water] == date(2026, 11, 23, 8, 0), "combined restrictions defer to Monday morning")
    }

    private static func normalizePreservation() throws {
        var settings = onlyWater()
        settings.quietHoursEnabled = true
        settings.quietStartMinute = 22 * 60
        settings.quietEndMinute = 8 * 60
        let start = date(2026, 11, 20, 9, 0)
        var schedule = ReminderSchedule(settings: settings, now: start, calendar: cal)
        let due = schedule.deadlines[.water]
        try expect(!schedule.normalizeDeferredDeadlines(now: date(2026, 11, 20, 15, 0)), "allowed hours preserve overdue occurrence")
        try expect(schedule.deadlines[.water] == due, "local consumer retains its original occurrence ID")

        let futureSnooze = date(2026, 11, 21, 9, 0)
        schedule.snoozeDeadlines[.water] = futureSnooze
        try expect(!schedule.normalizeDeferredDeadlines(now: date(2026, 11, 20, 23, 0)), "future snooze protects an otherwise expired raw deadline")
        try expect(schedule.deadlines[.water] == due && schedule.snoozeDeadlines[.water] == futureSnooze, "normalization preserves future snooze state")
    }

    private static func normalizeSettings() throws {
        var settings = onlyWater()
        settings.quietHoursEnabled = true
        settings.quietStartMinute = 22 * 60
        settings.quietEndMinute = 8 * 60
        var schedule = ReminderSchedule(settings: settings, now: date(2026, 11, 20, 9, 0), calendar: cal)
        settings.dailyWaterGoal += 1
        schedule.applySettings(settings, now: date(2026, 11, 20, 23, 0))
        try expect(schedule.deadlines[.water] == date(2026, 11, 21, 8, 0), "settings persistence includes the effective quiet-hours occurrence")
    }

    private static func expect(_ value: @autoclosure () -> Bool, _ message: String) throws {
        guard value() else { throw Failure(message) }
    }
    private struct Failure: Error, CustomStringConvertible {
        let description: String
        init(_ message: String) { description = message }
    }
}
