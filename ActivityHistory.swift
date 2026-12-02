import Foundation

/// A real action, recorded when the user completes it. Legacy totals are kept
/// separately because V1 did not retain individual completion times.
public struct ActivityEvent: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let date: Date
    public let kind: ReminderKind?
    public let focusMinutes: Int

    public init(id: UUID = UUID(), date: Date, kind: ReminderKind?, focusMinutes: Int = 0) {
        self.id = id
        self.date = date
        self.kind = kind
        self.focusMinutes = kind == nil ? max(0, focusMinutes) : 0
    }

    private enum CodingKeys: String, CodingKey { case id, date, kind, focusMinutes }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try values.decode(UUID.self, forKey: .id),
            date: try values.decode(Date.self, forKey: .date),
            kind: try values.decodeIfPresent(ReminderKind.self, forKey: .kind),
            focusMinutes: try values.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 0
        )
    }
}

public struct DailyActivitySummary: Codable, Identifiable, Equatable, Sendable {
    public var day: Date
    public var counts: [ReminderKind: Int]
    public var focusMinutes: Int
    public var focusSessions: Int
    public var id: Date { day }
    public var totalActivities: Int { ReminderKind.allCases.reduce(0) { $0 + max(0, counts[$1] ?? 0) } }
    public var hasActivity: Bool { totalActivities > 0 || focusMinutes > 0 }

    public init(day: Date, counts: [ReminderKind: Int] = [:], focusMinutes: Int = 0, focusSessions: Int = 0) {
        self.day = day
        self.counts = Dictionary(uniqueKeysWithValues: ReminderKind.allCases.map { ($0, max(0, counts[$0] ?? 0)) })
        self.focusMinutes = max(0, focusMinutes)
        self.focusSessions = max(0, focusSessions)
    }

    public func count(for kind: ReminderKind) -> Int { max(0, counts[kind] ?? 0) }
}

/// Local history has no network dependency. Calendar arguments make day boundaries
/// explicit and allow deterministic tests (including DST and time-zone changes).
public struct ActivityHistory: Codable, Equatable, Sendable {
    public private(set) var events: [ActivityEvent]
    public private(set) var importedDays: [DailyActivitySummary]

    public init(events: [ActivityEvent] = [], importedDays: [DailyActivitySummary] = []) {
        self.events = events
        self.importedDays = importedDays
    }

    /// Import V1's aggregate at most once per local day. A zero baseline also acts
    /// as an import marker. No individual events or fabricated times are generated.
    @discardableResult
    public mutating func importLegacy(
        counts: [ReminderKind: Int], day: Date, now: Date = Date(), calendar: Calendar = .current
    ) -> Bool {
        let localDay = calendar.startOfDay(for: day)
        guard localDay <= calendar.startOfDay(for: now),
              !importedDays.contains(where: { calendar.isDate($0.day, inSameDayAs: localDay) }) else { return false }
        importedDays.append(DailyActivitySummary(day: localDay, counts: counts))
        importedDays.sort { $0.day < $1.day }
        return true
    }

    @discardableResult
    public mutating func record(_ kind: ReminderKind, at date: Date = Date()) -> UUID {
        let event = ActivityEvent(date: date, kind: kind)
        events.append(event)
        return event.id
    }

    /// Only completed focus sessions should call this method. Cancelling or pausing
    /// a focus timer must not produce a completed session in the history.
    @discardableResult
    public mutating func recordFocus(minutes: Int, at date: Date = Date()) -> UUID {
        let event = ActivityEvent(date: date, kind: nil, focusMinutes: minutes)
        // Zero-minute sessions are not part of a user's progress.
        if event.focusMinutes > 0 { events.append(event) }
        return event.id
    }

    public func canUndoReminder(on now: Date = Date(), calendar: Calendar = .current) -> Bool {
        lastReminderIndex(on: now, calendar: calendar) != nil
    }

    /// Undo only a real reminder event completed on this local day. Focus sessions,
    /// imported aggregate totals, prior days and future events cannot be removed.
    @discardableResult
    public mutating func undoLastReminder(on now: Date = Date(), calendar: Calendar = .current) -> ReminderKind? {
        guard let index = lastReminderIndex(on: now, calendar: calendar) else { return nil }
        return events.remove(at: index).kind
    }

    private func lastReminderIndex(on now: Date, calendar: Calendar) -> Int? {
        events.indices.filter {
            events[$0].kind != nil && events[$0].date <= now && calendar.isDate(events[$0].date, inSameDayAs: now)
        }.max { lhs, rhs in
            events[lhs].date == events[rhs].date ? lhs < rhs : events[lhs].date < events[rhs].date
        }
    }

    public func summary(on day: Date, calendar: Calendar = .current) -> DailyActivitySummary {
        var summary = DailyActivitySummary(day: calendar.startOfDay(for: day))
        for baseline in importedDays where calendar.isDate(baseline.day, inSameDayAs: day) {
            for kind in ReminderKind.allCases { summary.counts[kind, default: 0] += baseline.count(for: kind) }
            summary.focusMinutes += max(0, baseline.focusMinutes)
            summary.focusSessions += max(0, baseline.focusSessions)
        }
        for event in events where calendar.isDate(event.date, inSameDayAs: day) {
            if let kind = event.kind {
                summary.counts[kind, default: 0] += 1
            } else if event.focusMinutes > 0 {
                summary.focusMinutes += event.focusMinutes
                summary.focusSessions += 1
            }
        }
        return summary
    }

    /// Returns every local day in the range, oldest first, including empty days so
    /// a chart does not hide missed days. The upper bound avoids accidental huge arrays.
    public func summaries(days: Int, ending end: Date = Date(), calendar: Calendar = .current) -> [DailyActivitySummary] {
        let count = min(max(days, 0), 3660)
        guard count > 0 else { return [] }
        let lastDay = calendar.startOfDay(for: end)
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: lastDay) else { return nil }
            return summary(on: day, calendar: calendar)
        }
    }

    /// Today may still be in progress: when it has no activity, a streak through
    /// yesterday stays visible. At least one reminder or a completed focus is enough.
    public func streak(asOf now: Date = Date(), calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: now)
        if !summary(on: day, calendar: calendar).hasActivity {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = previous
        }
        var count = 0
        while summary(on: day, calendar: calendar).hasActivity {
            count += 1
            guard count < 3660, let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// Daily aggregates are exported with stable ISO calendar dates and CRLF rows.
    /// Including imported baselines preserves V1 totals without inventing timestamps.
    public func csv(calendar: Calendar = .current) -> String {
        let days = Set(events.map { calendar.startOfDay(for: $0.date) } + importedDays.map { calendar.startOfDay(for: $0.day) }).sorted()
        var rows = [["日期", "喝水次数", "活动次数", "护眼次数", "专注分钟", "完成专注次数"]]
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        for day in days {
            let daily = summary(on: day, calendar: calendar)
            rows.append([
                formatter.string(from: day), String(daily.count(for: .water)), String(daily.count(for: .movement)),
                String(daily.count(for: .eyes)), String(daily.focusMinutes), String(daily.focusSessions)
            ])
        }
        return rows.map { $0.map(Self.csvField).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    /// Explicit retention keeps exported history predictable; the app chooses when
    /// to prune and can disclose its retention window in settings.
    public mutating func prune(now: Date = Date(), calendar: Calendar = .current, days: Int = 365) {
        let retainedDays = max(1, days)
        guard let cutoff = calendar.date(byAdding: .day, value: -(retainedDays - 1), to: calendar.startOfDay(for: now)) else { return }
        events.removeAll { $0.date < cutoff }
        importedDays.removeAll { calendar.startOfDay(for: $0.day) < cutoff }
    }

    private static func csvField(_ value: String) -> String {
        guard value.contains(",") || value.contains("\"") || value.contains("\n") || value.contains("\r") else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
