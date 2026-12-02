import Foundation

public enum ReminderKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case water, movement, eyes
    public var id: String { rawValue }
    public var title: String {
        switch self { case .water: "喝水"; case .movement: "活动一下"; case .eyes: "休息眼睛" }
    }
    public var symbol: String {
        switch self { case .water: "drop.fill"; case .movement: "figure.walk"; case .eyes: "eye.fill" }
    }
    public var colorHex: String {
        switch self { case .water: "#3988FF"; case .movement: "#35A879"; case .eyes: "#9A72E8" }
    }
}

public struct ReminderSettings: Codable, Equatable, Sendable {
    public var enabled: [ReminderKind: Bool]
    public var intervalMinutes: [ReminderKind: Int]
    public var dailyWaterGoal: Int
    public var weekdaysOnly: Bool
    public var quietHoursEnabled: Bool
    /// Local minutes after midnight. Start == end means no quiet-hours window.
    public var quietStartMinute: Int
    public var quietEndMinute: Int

    public init(
        enabled: [ReminderKind: Bool] = [.water: true, .movement: true, .eyes: true],
        intervalMinutes: [ReminderKind: Int] = [.water: 45, .movement: 60, .eyes: 30],
        dailyWaterGoal: Int = 8,
        weekdaysOnly: Bool = false,
        quietHoursEnabled: Bool = true,
        quietStartMinute: Int = 1320,
        quietEndMinute: Int = 480
    ) {
        self.enabled = Dictionary(uniqueKeysWithValues: ReminderKind.allCases.map { ($0, enabled[$0] ?? true) })
        self.intervalMinutes = Dictionary(uniqueKeysWithValues: ReminderKind.allCases.map { ($0, max(1, intervalMinutes[$0] ?? Self.defaultInterval($0))) })
        self.dailyWaterGoal = max(1, dailyWaterGoal)
        self.weekdaysOnly = weekdaysOnly
        self.quietHoursEnabled = quietHoursEnabled
        self.quietStartMinute = min(max(quietStartMinute, 0), 1439)
        self.quietEndMinute = min(max(quietEndMinute, 0), 1439)
    }

    public static func defaultInterval(_ kind: ReminderKind) -> Int {
        switch kind { case .water: 45; case .movement: 60; case .eyes: 30 }
    }

    public func isEnabled(_ kind: ReminderKind) -> Bool { enabled[kind] ?? true }
    public func interval(for kind: ReminderKind) -> Int { max(1, intervalMinutes[kind] ?? Self.defaultInterval(kind)) }
}

/// Foundation-only, deterministic scheduling state. The app layer owns notification delivery.
public struct ReminderSchedule: Codable, Sendable {
    public var settings: ReminderSettings
    public var deadlines: [ReminderKind: Date]
    public var completedToday: [ReminderKind: Int]
    public var paused: Bool
    public var skippedDate: Date?
    public var snoozeDeadlines: [ReminderKind: Date]
    public var completionDay: Date
    public var calendar: Calendar

    public init(settings: ReminderSettings = ReminderSettings(), now: Date = Date(), calendar: Calendar = .current) {
        self.settings = settings
        self.deadlines = [:]
        self.completedToday = Dictionary(uniqueKeysWithValues: ReminderKind.allCases.map { ($0, 0) })
        self.paused = false
        self.skippedDate = nil
        self.snoozeDeadlines = [:]
        self.completionDay = calendar.startOfDay(for: now)
        self.calendar = calendar
        for kind in ReminderKind.allCases where settings.isEnabled(kind) {
            deadlines[kind] = Self.eligibleDate(after: now.addingTimeInterval(TimeInterval(settings.interval(for: kind) * 60)), settings: settings, calendar: calendar)
        }
    }

    /// Changed intervals/enabled flags reset only their own deadlines. Other countdowns persist.
    public mutating func applySettings(_ newSettings: ReminderSettings, now: Date = Date()) {
        let old = settings
        settings = newSettings
        for kind in ReminderKind.allCases {
            guard newSettings.isEnabled(kind) else {
                deadlines[kind] = nil
                snoozeDeadlines[kind] = nil
                continue
            }
            let changed = old.isEnabled(kind) != newSettings.isEnabled(kind) || old.interval(for: kind) != newSettings.interval(for: kind)
            if changed || deadlines[kind] == nil {
                deadlines[kind] = Self.eligibleDate(after: now.addingTimeInterval(TimeInterval(newSettings.interval(for: kind) * 60)), settings: newSettings, calendar: calendar)
                snoozeDeadlines[kind] = nil
            } else if let deadline = deadlines[kind] {
                deadlines[kind] = Self.eligibleDate(after: deadline, settings: newSettings, calendar: calendar)
            }
        }
        normalizeDeferredDeadlines(now: now)
    }

    /// Stores the effective occurrence when an overdue reminder must wait for quiet
    /// hours or a non-workday to end. Due reminders remain untouched during allowed
    /// hours so local presentation and notification actions share the same occurrence.
    @discardableResult
    public mutating func normalizeDeferredDeadlines(now: Date = Date()) -> Bool {
        guard !Self.isAllowed(now, settings: settings, calendar: calendar) else { return false }
        var changed = false
        for kind in ReminderKind.allCases where settings.isEnabled(kind) {
            guard let deadline = deadlines[kind] else { continue }
            let effectiveDeadline = max(deadline, snoozeDeadlines[kind] ?? deadline)
            guard effectiveDeadline <= now else { continue }
            let deferred = Self.eligibleDate(after: now, settings: settings, calendar: calendar)
            if deadline != deferred {
                deadlines[kind] = deferred
                changed = true
            }
            if snoozeDeadlines[kind] != nil {
                snoozeDeadlines[kind] = nil
                changed = true
            }
        }
        return changed
    }

    /// Returns due reminders without changing their deadline. Call markDelivered only after
    /// the notification center accepts the notification, allowing safe retry on failure.
    public func dueReminders(now: Date = Date()) -> [ReminderKind] {
        guard !paused, !isSkippedToday(now) else { return [] }
        return ReminderKind.allCases.filter { kind in
            guard settings.isEnabled(kind), let deadline = deadlines[kind], deadline <= now else { return false }
            if let snoozedUntil = snoozeDeadlines[kind], snoozedUntil > now { return false }
            return Self.isAllowed(now, settings: settings, calendar: calendar)
        }
    }

    /// Consumes one batch for local presentation. Every due kind advances before the caller
    /// receives the batch, so another pulse at the same time cannot present it again.
    public mutating func takeDueReminders(now: Date = Date()) -> [ReminderKind] {
        let due = dueReminders(now: now)
        for kind in due { markDelivered(kind, now: now) }
        return due
    }

    /// Resets a reminder's countdown to a full interval without recording a completion
    /// (used when the user naturally steps away from the Mac and returns).
    public mutating func resetDeadline(for kind: ReminderKind, now: Date = Date()) {
        guard settings.isEnabled(kind) else { return }
        snoozeDeadlines[kind] = nil
        deadlines[kind] = Self.eligibleDate(after: now.addingTimeInterval(TimeInterval(settings.interval(for: kind) * 60)), settings: settings, calendar: calendar)
    }

    public func upcomingReminders(now: Date = Date(), limit: Int = 5) -> [(kind: ReminderKind, date: Date)] {
        guard limit > 0, !paused, !isSkippedToday(now) else { return [] }
        return ReminderKind.allCases.compactMap { kind -> (ReminderKind, Date)? in
            guard settings.isEnabled(kind), let deadline = deadlines[kind] else { return nil }
            // A suspended app can retain an old deadline. Keep it due for local
            // delivery, but never project a queue of notifications into the past.
            let date = max(now, max(deadline, snoozeDeadlines[kind] ?? deadline))
            return (kind, Self.eligibleDate(after: date, settings: settings, calendar: calendar))
        }
        .sorted { $0.1 == $1.1 ? $0.0.rawValue < $1.0.rawValue : $0.1 < $1.1 }
        .prefix(limit)
        .map { (kind: $0.0, date: $0.1) }
    }

    /// Projects a bounded notification queue without consuming the live schedule.
    public func projectedReminders(now: Date = Date(), limitPerKind: Int = 6) -> [(kind: ReminderKind, date: Date)] {
        guard limitPerKind > 0, !paused, !isSkippedToday(now) else { return [] }
        var result: [(kind: ReminderKind, date: Date)] = []
        for kind in ReminderKind.allCases where settings.isEnabled(kind) {
            var projection = self
            for _ in 0..<limitPerKind {
                guard let next = projection.upcomingReminders(now: now, limit: ReminderKind.allCases.count)
                    .first(where: { $0.kind == kind }) else { break }
                result.append(next)
                projection.markDelivered(kind, now: next.date)
            }
        }
        return result.sorted { $0.date == $1.date ? $0.kind.rawValue < $1.kind.rawValue : $0.date < $1.date }
    }

    /// Advances from the current time so a long sleep cannot produce catch-up notifications.
    public mutating func markDelivered(_ kind: ReminderKind, now: Date = Date()) {
        guard settings.isEnabled(kind) else { return }
        deadlines[kind] = Self.eligibleDate(after: now.addingTimeInterval(TimeInterval(settings.interval(for: kind) * 60)), settings: settings, calendar: calendar)
        snoozeDeadlines[kind] = nil
    }

    public mutating func complete(_ kind: ReminderKind, now: Date = Date()) {
        refreshDay(now: now)
        completedToday[kind, default: 0] += 1
        guard settings.isEnabled(kind) else { return }
        deadlines[kind] = Self.eligibleDate(after: now.addingTimeInterval(TimeInterval(settings.interval(for: kind) * 60)), settings: settings, calendar: calendar)
        snoozeDeadlines[kind] = nil
    }

    public mutating func snooze(_ kind: ReminderKind, minutes: Int = 10, now: Date = Date()) {
        guard settings.isEnabled(kind), minutes > 0 else { return }
        let until = Self.eligibleDate(after: now.addingTimeInterval(TimeInterval(minutes * 60)), settings: settings, calendar: calendar)
        deadlines[kind] = until
        snoozeDeadlines[kind] = until
    }

    /// Suppresses reminders until the next local calendar day.
    public mutating func skipToday(now: Date = Date()) { skippedDate = calendar.startOfDay(for: now) }

    /// Rolls local activity counters at day boundaries. Call when the app wakes or its timer ticks.
    public mutating func refreshDay(now: Date = Date()) { resetDailyCountsIfNeeded(now: now) }

    public mutating func setPaused(_ value: Bool, now: Date = Date()) {
        guard paused != value else { return }
        paused = value
        guard !value else { return }
        for kind in ReminderKind.allCases where settings.isEnabled(kind) {
            guard let deadline = deadlines[kind], deadline <= now else { continue }
            deadlines[kind] = Self.eligibleDate(after: now.addingTimeInterval(TimeInterval(settings.interval(for: kind) * 60)), settings: settings, calendar: calendar)
            snoozeDeadlines[kind] = nil
        }
    }

    /// Reconciles persisted deadlines on app launch so sleep/offline time cannot trigger
    /// a burst of stale reminders. Future deadlines are kept as-is.
    public mutating func recoverExpired(now: Date = Date()) {
        resetDailyCountsIfNeeded(now: now)
        for kind in ReminderKind.allCases where settings.isEnabled(kind) {
            guard let deadline = deadlines[kind], deadline <= now else { continue }
            deadlines[kind] = Self.eligibleDate(
                after: now.addingTimeInterval(TimeInterval(settings.interval(for: kind) * 60)),
                settings: settings,
                calendar: calendar
            )
            snoozeDeadlines[kind] = nil
        }
    }

    private mutating func resetDailyCountsIfNeeded(now: Date) {
        let today = calendar.startOfDay(for: now)
        guard completionDay != today else { return }
        completionDay = today
        completedToday = Dictionary(uniqueKeysWithValues: ReminderKind.allCases.map { ($0, 0) })
    }

    private func isSkippedToday(_ now: Date) -> Bool {
        guard let skippedDate else { return false }
        return calendar.isDate(skippedDate, inSameDayAs: now)
    }

    private static func eligibleDate(after date: Date, settings: ReminderSettings, calendar: Calendar) -> Date {
        var candidate = date
        for _ in 0..<370 {
            if settings.weekdaysOnly && !isWeekday(candidate, calendar: calendar) {
                let day = calendar.startOfDay(for: candidate)
                candidate = calendar.date(byAdding: .day, value: 1, to: day) ?? candidate.addingTimeInterval(86_400)
                continue
            }
            if settings.quietHoursEnabled && isQuiet(candidate, settings: settings, calendar: calendar) {
                candidate = quietEnd(after: candidate, settings: settings, calendar: calendar)
                continue
            }
            return candidate
        }
        return candidate
    }

    private static func isAllowed(_ date: Date, settings: ReminderSettings, calendar: Calendar) -> Bool {
        (!settings.weekdaysOnly || isWeekday(date, calendar: calendar)) && (!settings.quietHoursEnabled || !isQuiet(date, settings: settings, calendar: calendar))
    }

    private static func isWeekday(_ date: Date, calendar: Calendar) -> Bool {
        let weekday = calendar.component(.weekday, from: date)
        return weekday != 1 && weekday != 7
    }

    private static func isQuiet(_ date: Date, settings: ReminderSettings, calendar: Calendar) -> Bool {
        let start = settings.quietStartMinute
        let end = settings.quietEndMinute
        guard start != end else { return false }
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let minute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        return start < end ? (minute >= start && minute < end) : (minute >= start || minute < end)
    }

    private static func quietEnd(after date: Date, settings: ReminderSettings, calendar: Calendar) -> Date {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let current = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        let dayOffset = settings.quietStartMinute > settings.quietEndMinute && current >= settings.quietStartMinute ? 1 : 0
        let day = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: date)) ?? date
        return calendar.date(bySettingHour: settings.quietEndMinute / 60, minute: settings.quietEndMinute % 60, second: 0, of: day) ?? date.addingTimeInterval(3_600)
    }
}
