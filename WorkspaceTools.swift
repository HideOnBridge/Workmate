import Foundation

public struct DailyTask: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var isCompleted: Bool
    public var focusMinutes: Int
    public var pomodoros: Int
    public var dayKey: String

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        focusMinutes: Int = 0,
        pomodoros: Int = 0,
        dayKey: String
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.focusMinutes = max(0, focusMinutes)
        self.pomodoros = max(0, pomodoros)
        self.dayKey = dayKey
    }
}

public struct QuickNote: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var text: String
    public var updatedAt: Date
    public var pinned: Bool

    public init(id: UUID = UUID(), text: String, updatedAt: Date = Date(), pinned: Bool = false) {
        self.id = id
        self.text = text
        self.updatedAt = updatedAt
        self.pinned = pinned
    }
}

/// Pure, Codable local store for today's top priorities (bound to Focus sessions)
/// and menu-bar scratchpad notes.
public struct WorkspaceToolsData: Codable, Equatable, Sendable {
    public var tasks: [DailyTask] = []
    public var activeTaskID: UUID?
    public var notes: [QuickNote] = []
    public var scratchpadDraft: String = ""

    public static let maxTodayTasks = 5
    public static let maxNotes = 24

    public init() {}

    public func todayTasks(on date: Date, calendar: Calendar = .current) -> [DailyTask] {
        let key = SmartPresenceTracker.dayKey(for: date, calendar: calendar)
        return tasks.filter { $0.dayKey == key }
    }

    public func unfinishedPreviousTasks(before date: Date, calendar: Calendar = .current) -> [DailyTask] {
        let key = SmartPresenceTracker.dayKey(for: date, calendar: calendar)
        return tasks.filter { $0.dayKey < key && !$0.isCompleted }
    }

    public func activeTask(on date: Date, calendar: Calendar = .current) -> DailyTask? {
        guard let activeTaskID else { return nil }
        return todayTasks(on: date, calendar: calendar).first { $0.id == activeTaskID && !$0.isCompleted }
    }

    @discardableResult
    public mutating func addTask(_ rawTitle: String, on date: Date, calendar: Calendar = .current) -> DailyTask? {
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let key = SmartPresenceTracker.dayKey(for: date, calendar: calendar)
        guard tasks.filter({ $0.dayKey == key }).count < Self.maxTodayTasks else { return nil }
        let task = DailyTask(title: String(trimmed.prefix(80)), dayKey: key)
        tasks.append(task)
        if activeTask(on: date, calendar: calendar) == nil {
            activeTaskID = task.id
        }
        pruneOldTasks(before: date, calendar: calendar)
        return task
    }

    public mutating func toggleTask(_ id: UUID, on date: Date, calendar: Calendar = .current) {
        guard let idx = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[idx].isCompleted.toggle()
        if tasks[idx].isCompleted && activeTaskID == id {
            activeTaskID = todayTasks(on: date, calendar: calendar).first(where: { !$0.isCompleted })?.id
        }
    }

    public mutating func selectActiveTask(_ id: UUID?, on date: Date, calendar: Calendar = .current) {
        guard let id else { activeTaskID = nil; return }
        if todayTasks(on: date, calendar: calendar).contains(where: { $0.id == id && !$0.isCompleted }) {
            activeTaskID = id
        }
    }

    public mutating func deleteTask(_ id: UUID) {
        tasks.removeAll { $0.id == id }
        if activeTaskID == id { activeTaskID = nil }
    }

    @discardableResult
    public mutating func carryOverUnfinished(to date: Date, calendar: Calendar = .current) -> Int {
        let key = SmartPresenceTracker.dayKey(for: date, calendar: calendar)
        let currentCount = tasks.filter { $0.dayKey == key }.count
        var budget = max(0, Self.maxTodayTasks - currentCount)
        var moved = 0
        for idx in tasks.indices where budget > 0 {
            if tasks[idx].dayKey < key && !tasks[idx].isCompleted {
                tasks[idx].dayKey = key
                moved += 1
                budget -= 1
            }
        }
        if activeTask(on: date, calendar: calendar) == nil {
            activeTaskID = todayTasks(on: date, calendar: calendar).first(where: { !$0.isCompleted })?.id
        }
        return moved
    }

    @discardableResult
    public mutating func recordFocusOnActiveTask(minutes: Int, on date: Date, calendar: Calendar = .current) -> String? {
        guard minutes > 0, let active = activeTask(on: date, calendar: calendar),
              let idx = tasks.firstIndex(where: { $0.id == active.id }) else { return nil }
        tasks[idx].focusMinutes += minutes
        tasks[idx].pomodoros += 1
        return tasks[idx].title
    }

    @discardableResult
    public mutating func saveDraftAsNote(at now: Date = Date()) -> QuickNote? {
        let trimmed = scratchpadDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let note = QuickNote(text: String(trimmed.prefix(1000)), updatedAt: now)
        notes.insert(note, at: 0)
        sortAndTrimNotes()
        scratchpadDraft = ""
        return note
    }

    public mutating func togglePin(_ id: UUID) {
        guard let idx = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[idx].pinned.toggle()
        sortAndTrimNotes()
    }

    public mutating func deleteNote(_ id: UUID) {
        notes.removeAll { $0.id == id }
    }

    private mutating func sortAndTrimNotes() {
        notes.sort { lhs, rhs in
            if lhs.pinned != rhs.pinned { return lhs.pinned }
            return lhs.updatedAt > rhs.updatedAt
        }
        if notes.count > Self.maxNotes {
            notes = Array(notes.prefix(Self.maxNotes))
        }
    }

    private mutating func pruneOldTasks(before date: Date, calendar: Calendar) {
        guard let cutoff = calendar.date(byAdding: .day, value: -14, to: date) else { return }
        let cutoffKey = SmartPresenceTracker.dayKey(for: cutoff, calendar: calendar)
        tasks.removeAll { $0.dayKey < cutoffKey }
    }
}
