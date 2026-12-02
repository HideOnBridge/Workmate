import EventKit
import Foundation

public struct CalendarMeeting: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let startDate: Date
    public let endDate: Date
    public let location: String?
    public let isAllDay: Bool

    public init(id: String, title: String, startDate: Date, endDate: Date, location: String? = nil, isAllDay: Bool = false) {
        self.id = id
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.location = location
        self.isAllDay = isAllDay
    }
}

/// Pure deterministic advisor for active meetings, upcoming list, and 5-minute pre-meeting water/break nudges.
public enum CalendarAdvisor {
    public static func activeMeeting(in meetings: [CalendarMeeting], at now: Date) -> CalendarMeeting? {
        meetings
            .filter { !$0.isAllDay && $0.startDate <= now && $0.endDate > now }
            .sorted { $0.startDate < $1.startDate }
            .first
    }

    public static func upcomingMeetings(in meetings: [CalendarMeeting], at now: Date, limit: Int = 3) -> [CalendarMeeting] {
        Array(
            meetings
                .filter { !$0.isAllDay && $0.startDate > now }
                .sorted { $0.startDate < $1.startDate }
                .prefix(max(0, limit))
        )
    }

    /// Returns a meeting starting within the next 1...5 minutes that hasn't been alerted yet.
    public static func preMeetingAlert(
        in meetings: [CalendarMeeting],
        at now: Date,
        alertedIDs: Set<String>
    ) -> CalendarMeeting? {
        meetings
            .filter { meeting in
                guard !meeting.isAllDay, !alertedIDs.contains(meeting.id) else { return false }
                let lead = meeting.startDate.timeIntervalSince(now)
                return lead >= 45 && lead <= 5 * 60 + 15
            }
            .sorted { $0.startDate < $1.startDate }
            .first
    }
}

public enum CalendarAuthState: String, Sendable {
    case notDetermined = "未开启"
    case authorized = "已连接"
    case denied = "未授权"
    case restricted = "受限"
}

/// Opt-in, read-only macOS EventKit bridge. Never requests permission until user clicks enable.
@MainActor
final class SystemCalendarService {
    private let store = EKEventStore()

    func authorizationState() -> CalendarAuthState {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess, .authorized: .authorized
        case .notDetermined: .notDetermined
        case .denied, .writeOnly: .denied
        case .restricted: .restricted
        @unknown default: .denied
        }
    }

    func requestReadAccess() async -> CalendarAuthState {
        let current = authorizationState()
        if current == .authorized || current == .denied || current == .restricted {
            return current
        }
        do {
            let granted = try await store.requestFullAccessToEvents()
            return granted ? .authorized : authorizationState()
        } catch {
            return authorizationState()
        }
    }

    func fetchTodayMeetings(now: Date = Date(), calendar: Calendar = .current) -> [CalendarMeeting] {
        guard authorizationState() == .authorized else { return [] }
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate)
            .filter { $0.status != .canceled }
            .map { event in
                let rawID = event.eventIdentifier ?? "\(event.title ?? "")-\(event.startDate.timeIntervalSince1970)"
                return CalendarMeeting(
                    id: "\(rawID)-\(Int(event.startDate.timeIntervalSince1970))",
                    title: (event.title?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "未命名日程",
                    startDate: event.startDate,
                    endDate: event.endDate,
                    location: event.location,
                    isAllDay: event.isAllDay
                )
            }
            .sorted { $0.startDate < $1.startDate }
    }
}
