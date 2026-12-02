import Foundation

public struct WorldCity: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var name: String
    public var region: String
    public var timeZoneID: String

    public init(id: String? = nil, name: String, region: String, timeZoneID: String) {
        self.id = id ?? "\(timeZoneID)-\(name)"
        self.name = name
        self.region = region
        self.timeZoneID = timeZoneID
    }
}

public enum CityDayPhase: String, Equatable, Sendable {
    case work      // 09:00 - 18:59
    case evening   // 19:00 - 22:59 or 07:00 - 08:59
    case night     // 23:00 - 06:59

    public var label: String {
        switch self {
        case .work: "办公时段"
        case .evening: "早晚休闲"
        case .night: "深夜休息"
        }
    }

    public var symbol: String {
        switch self {
        case .work: "sun.max.fill"
        case .evening: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }
}

public struct CityTimeSnapshot: Identifiable, Equatable, Sendable {
    public var id: String { city.id }
    public let city: WorldCity
    public let localTimeText: String
    public let dateOffsetLabel: String
    public let hourOffsetLabel: String
    public let dayPhase: CityDayPhase
}

public enum MilestoneRepeat: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case monthly
    case yearly

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .none: "单次节点"
        case .monthly: "每月循环"
        case .yearly: "每年循环"
        }
    }
}

public struct MilestoneCountdown: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var targetDate: Date
    public var repeatRule: MilestoneRepeat
    public var symbol: String

    public init(
        id: UUID = UUID(),
        title: String,
        targetDate: Date,
        repeatRule: MilestoneRepeat = .none,
        symbol: String = "flag.fill"
    ) {
        self.id = id
        self.title = title
        self.targetDate = targetDate
        self.repeatRule = repeatRule
        self.symbol = symbol
    }

    /// Computes whole calendar days remaining (0 means today; negative for past one-shot milestones).
    public func daysRemaining(from now: Date, calendar: Calendar = .current) -> Int {
        let todayStart = calendar.startOfDay(for: now)
        let nextDate = resolvedNextDate(from: todayStart, calendar: calendar)
        return calendar.dateComponents([.day], from: todayStart, to: calendar.startOfDay(for: nextDate)).day ?? 0
    }

    public func resolvedNextDate(from now: Date, calendar: Calendar = .current) -> Date {
        let todayStart = calendar.startOfDay(for: now)
        let targetStart = calendar.startOfDay(for: targetDate)
        switch repeatRule {
        case .none:
            return targetStart
        case .monthly:
            let desiredDay = calendar.component(.day, from: targetStart)
            let todayComps = calendar.dateComponents([.year, .month], from: todayStart)
            if let candidate = clampedDate(year: todayComps.year ?? 2026, month: todayComps.month ?? 1, day: desiredDay, calendar: calendar),
               candidate >= todayStart {
                return candidate
            }
            let nextMonth = calendar.date(byAdding: .month, value: 1, to: todayStart) ?? todayStart
            let nextComps = calendar.dateComponents([.year, .month], from: nextMonth)
            return clampedDate(year: nextComps.year ?? 2026, month: nextComps.month ?? 1, day: desiredDay, calendar: calendar) ?? targetStart
        case .yearly:
            let desiredMonth = calendar.component(.month, from: targetStart)
            let desiredDay = calendar.component(.day, from: targetStart)
            let year = calendar.component(.year, from: todayStart)
            if let candidate = clampedDate(year: year, month: desiredMonth, day: desiredDay, calendar: calendar),
               candidate >= todayStart {
                return candidate
            }
            return clampedDate(year: year + 1, month: desiredMonth, day: desiredDay, calendar: calendar) ?? targetStart
        }
    }

    private func clampedDate(year: Int, month: Int, day: Int, calendar: Calendar) -> Date? {
        guard let firstOfMonth = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = calendar.range(of: .day, in: .month, for: firstOfMonth) else { return nil }
        let safeDay = min(max(day, 1), range.count)
        return calendar.date(from: DateComponents(year: year, month: month, day: safeDay))
    }
}

public enum WorldClockCatalog {
    public static let allCities: [WorldCity] = [
        WorldCity(name: "北京 / 上海", region: "中国", timeZoneID: "Asia/Shanghai"),
        WorldCity(name: "香港 / 台北", region: "中国", timeZoneID: "Asia/Hong_Kong"),
        WorldCity(name: "东京", region: "日本", timeZoneID: "Asia/Tokyo"),
        WorldCity(name: "新加坡", region: "新加坡", timeZoneID: "Asia/Singapore"),
        WorldCity(name: "悉尼", region: "澳大利亚", timeZoneID: "Australia/Sydney"),
        WorldCity(name: "班加罗尔", region: "印度", timeZoneID: "Asia/Kolkata"),
        WorldCity(name: "迪拜", region: "阿联酋", timeZoneID: "Asia/Dubai"),
        WorldCity(name: "伦敦", region: "英国", timeZoneID: "Europe/London"),
        WorldCity(name: "柏林 / 巴黎", region: "欧洲", timeZoneID: "Europe/Berlin"),
        WorldCity(name: "纽约", region: "美国东部", timeZoneID: "America/New_York"),
        WorldCity(name: "多伦多", region: "加拿大", timeZoneID: "America/Toronto"),
        WorldCity(name: "旧金山 / 西雅图", region: "美国西部", timeZoneID: "America/Los_Angeles"),
    ]

    public static let defaultCities: [WorldCity] = [
        WorldCity(name: "东京", region: "日本", timeZoneID: "Asia/Tokyo"),
        WorldCity(name: "伦敦", region: "英国", timeZoneID: "Europe/London"),
        WorldCity(name: "旧金山 / 西雅图", region: "美国西部", timeZoneID: "America/Los_Angeles"),
    ]
}

public enum WorldClockEngine {
    public static func snapshots(
        cities: [WorldCity],
        referenceDate: Date,
        offsetMinutes: Int = 0,
        localTimeZone: TimeZone = .current
    ) -> [CityTimeSnapshot] {
        let targetDate = referenceDate.addingTimeInterval(TimeInterval(offsetMinutes * 60))
        var localCal = Calendar(identifier: .gregorian)
        localCal.timeZone = localTimeZone
        let localDay = localCal.startOfDay(for: targetDate)
        let localOffset = localTimeZone.secondsFromGMT(for: targetDate)

        return cities.compactMap { city in
            guard let tz = TimeZone(identifier: city.timeZoneID) else { return nil }
            var cityCal = Calendar(identifier: .gregorian)
            cityCal.timeZone = tz
            let comps = cityCal.dateComponents([.year, .month, .day, .hour, .minute], from: targetDate)
            let hour = comps.hour ?? 0
            let minute = comps.minute ?? 0
            let timeStr = String(format: "%02d:%02d", hour, minute)

            let cityDayInLocal = localCal.date(from: DateComponents(year: comps.year, month: comps.month, day: comps.day)) ?? localDay
            let dayDiff = localCal.dateComponents([.day], from: localDay, to: cityDayInLocal).day ?? 0
            let dateOffsetLabel = dayDiff == 0 ? "今天" : (dayDiff > 0 ? "明天" : "昨天")

            let diffSec = tz.secondsFromGMT(for: targetDate) - localOffset
            let diffHours = Double(diffSec) / 3600.0
            let hourOffsetLabel: String
            if abs(diffHours) < 0.01 {
                hourOffsetLabel = "同时区"
            } else if abs(diffHours.rounded() - diffHours) < 0.01 {
                let h = Int(diffHours.rounded())
                hourOffsetLabel = h > 0 ? "+\(h)h" : "\(h)h"
            } else {
                hourOffsetLabel = diffHours > 0 ? String(format: "+%.1fh", diffHours) : String(format: "%.1fh", diffHours)
            }

            let phase: CityDayPhase
            if (9...18).contains(hour) {
                phase = .work
            } else if (7...8).contains(hour) || (19...22).contains(hour) {
                phase = .evening
            } else {
                phase = .night
            }
            return CityTimeSnapshot(
                city: city,
                localTimeText: timeStr,
                dateOffsetLabel: dateOffsetLabel,
                hourOffsetLabel: hourOffsetLabel,
                dayPhase: phase
            )
        }
    }

    public static func meetingInviteText(
        cities: [WorldCity],
        referenceDate: Date,
        offsetMinutes: Int,
        localTimeZone: TimeZone = .current
    ) -> String {
        let targetDate = referenceDate.addingTimeInterval(TimeInterval(offsetMinutes * 60))
        var localCal = Calendar(identifier: .gregorian)
        localCal.timeZone = localTimeZone
        let lc = localCal.dateComponents([.month, .day, .hour, .minute], from: targetDate)
        var lines = [String(format: "会议时间参考（本地 %02d/%02d %02d:%02d）：", lc.month ?? 1, lc.day ?? 1, lc.hour ?? 0, lc.minute ?? 0)]
        for snap in snapshots(cities: cities, referenceDate: referenceDate, offsetMinutes: offsetMinutes, localTimeZone: localTimeZone) {
            lines.append("- \(snap.city.name)：\(snap.dateOffsetLabel) \(snap.localTimeText)（\(snap.hourOffsetLabel)）")
        }
        return lines.joined(separator: "\n")
    }
}

public struct WorldClockStoreData: Codable, Equatable, Sendable {
    public var cities: [WorldCity]
    public var milestones: [MilestoneCountdown]

    public static let maxCities = 12
    public static let maxMilestones = 24

    public init(cities: [WorldCity] = WorldClockCatalog.defaultCities, milestones: [MilestoneCountdown] = WorldClockStoreData.defaultMilestones) {
        self.cities = cities
        self.milestones = milestones
    }

    public static var defaultMilestones: [MilestoneCountdown] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let payday = cal.date(from: DateComponents(year: 2026, month: 1, day: 10)) ?? Date()
        let newYear = cal.date(from: DateComponents(year: 2027, month: 1, day: 1)) ?? Date()
        return [
            MilestoneCountdown(title: "发薪日", targetDate: payday, repeatRule: .monthly, symbol: "yensign.circle.fill"),
            MilestoneCountdown(title: "元旦假期", targetDate: newYear, repeatRule: .yearly, symbol: "sparkles")
        ]
    }

    public mutating func addCity(_ city: WorldCity) {
        guard !cities.contains(where: { $0.timeZoneID == city.timeZoneID && $0.name == city.name }) else { return }
        cities.append(city)
        if cities.count > Self.maxCities {
            cities = Array(cities.prefix(Self.maxCities))
        }
    }

    public mutating func removeCity(_ id: String) {
        cities.removeAll { $0.id == id }
    }

    @discardableResult
    public mutating func addMilestone(title: String, targetDate: Date, repeatRule: MilestoneRepeat, symbol: String = "flag.fill") -> MilestoneCountdown? {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let item = MilestoneCountdown(title: String(clean.prefix(40)), targetDate: targetDate, repeatRule: repeatRule, symbol: symbol)
        milestones.append(item)
        if milestones.count > Self.maxMilestones {
            milestones = Array(milestones.prefix(Self.maxMilestones))
        }
        return item
    }

    public mutating func removeMilestone(_ id: UUID) {
        milestones.removeAll { $0.id == id }
    }

    public func nearestUpcomingMilestone(from now: Date, calendar: Calendar = .current) -> (milestone: MilestoneCountdown, days: Int)? {
        milestones
            .map { ($0, $0.daysRemaining(from: now, calendar: calendar)) }
            .filter { $0.1 >= 0 }
            .sorted { $0.1 < $1.1 }
            .first
    }
}
