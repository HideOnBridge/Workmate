import AppKit
import Foundation

public enum AppFocusCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case creation, browsing, communication, other
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .creation: "深度创作"
        case .browsing: "查阅资料"
        case .communication: "沟通会议"
        case .other: "办公其他"
        }
    }
    public var symbol: String {
        switch self {
        case .creation: "hammer.fill"
        case .browsing: "safari.fill"
        case .communication: "bubble.left.and.bubble.right.fill"
        case .other: "app.fill"
        }
    }
}

public struct AppUsageRecord: Codable, Equatable, Identifiable, Sendable {
    public var id: String { bundleID }
    public let bundleID: String
    public var appName: String
    public var seconds: Int
    public var category: AppFocusCategory

    public var minutes: Int { seconds / 60 }
}

/// Privacy-first local foreground app time tracker (only records bundle/app name & active seconds,
/// never reads window titles, URLs, or screenshots, and pauses automatically when idle).
public struct AppUsageData: Codable, Equatable, Sendable {
    public var enabled: Bool = true
    public var daily: [String: [String: AppUsageRecord]] = [:]

    public init() {}

    public mutating func record(
        bundleID: String,
        appName: String,
        seconds: Int = 1,
        on date: Date = Date(),
        calendar: Calendar = .current
    ) {
        guard enabled, seconds > 0 else { return }
        let cleanID = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanName = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanID.isEmpty, !cleanName.isEmpty else { return }
        let key = SmartPresenceTracker.dayKey(for: date, calendar: calendar)
        var dayMap = daily[key] ?? [:]
        if var existing = dayMap[cleanID] {
            existing.seconds += seconds
            existing.appName = cleanName
            dayMap[cleanID] = existing
        } else {
            dayMap[cleanID] = AppUsageRecord(
                bundleID: cleanID,
                appName: cleanName,
                seconds: seconds,
                category: Self.categorize(bundleID: cleanID, appName: cleanName)
            )
        }
        daily[key] = dayMap
        prune(before: date, calendar: calendar)
    }

    public func topApps(on date: Date = Date(), calendar: Calendar = .current, limit: Int = 6) -> [AppUsageRecord] {
        let key = SmartPresenceTracker.dayKey(for: date, calendar: calendar)
        let records = Array((daily[key] ?? [:]).values)
            .filter { $0.seconds >= 10 }
            .sorted { lhs, rhs in
                if lhs.seconds != rhs.seconds { return lhs.seconds > rhs.seconds }
                return lhs.appName < rhs.appName
            }
        return Array(records.prefix(max(0, limit)))
    }

    public func totalMinutes(on date: Date = Date(), calendar: Calendar = .current) -> Int {
        let key = SmartPresenceTracker.dayKey(for: date, calendar: calendar)
        let totalSeconds = (daily[key] ?? [:]).values.reduce(0) { $0 + $1.seconds }
        return totalSeconds / 60
    }

    public func categoryMinutes(on date: Date = Date(), calendar: Calendar = .current) -> [(category: AppFocusCategory, minutes: Int)] {
        let key = SmartPresenceTracker.dayKey(for: date, calendar: calendar)
        var totals: [AppFocusCategory: Int] = [:]
        for record in (daily[key] ?? [:]).values {
            totals[record.category, default: 0] += record.seconds
        }
        return AppFocusCategory.allCases.compactMap { cat in
            let mins = (totals[cat] ?? 0) / 60
            return mins > 0 ? (cat, mins) : nil
        }.sorted { $0.minutes > $1.minutes }
    }

    public mutating func clearAll() {
        daily.removeAll()
    }

    public static func categorize(bundleID: String, appName: String) -> AppFocusCategory {
        let lower = "\(bundleID.lowercased()) \(appName.lowercased())"
        let creationTokens = ["xcode", "vscode", "code", "cursor", "jetbrains", "intellij", "terminal", "iterm", "ghostty", "warp", "figma", "sketch", "notion", "obsidian", "pages", "numbers", "keynote", "word", "excel", "powerpoint", "wps", "typora", "sublime", "zed", "nova"]
        if creationTokens.contains(where: { lower.contains($0) }) { return .creation }

        let commTokens = ["wechat", "weixin", "feishu", "lark", "slack", "dingtalk", "zoom", "teams", "tencent", "meeting", "mail", "outlook", "telegram", "discord", "qq", "messages", "facetime"]
        if commTokens.contains(where: { lower.contains($0) }) { return .communication }

        let browserTokens = ["safari", "chrome", "firefox", "arc", "edge", "brave", "opera", "vivaldi", "orion"]
        if browserTokens.contains(where: { lower.contains($0) }) { return .browsing }

        return .other
    }

    private mutating func prune(before date: Date, calendar: Calendar) {
        guard let cutoff = calendar.date(byAdding: .day, value: -14, to: date) else { return }
        let cutoffKey = SmartPresenceTracker.dayKey(for: cutoff, calendar: calendar)
        daily = daily.filter { $0.key >= cutoffKey }
    }
}

@MainActor
enum FrontmostAppProbe {
    static func current() -> (bundleID: String, appName: String)? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let name = app.localizedName, !name.isEmpty else { return nil }
        let bundleID = app.bundleIdentifier ?? "app.\(name)"
        return (bundleID, name)
    }
}
