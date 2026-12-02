import AppKit
import Foundation
import SwiftUI

public enum ReminderPersona: String, CaseIterable, Codable, Identifiable, Sendable {
    case gentle, minimal, friend, tough
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .gentle: "温和陪伴"
        case .minimal: "极简专业"
        case .friend: "朋友唠叨"
        case .tough: "毒舌督促"
        }
    }

    public var previewQuote: String {
        switch self {
        case .gentle: "给自己倒一杯温水，慢慢补充能量。"
        case .minimal: "补水提醒 · 建议饮用 200ml。"
        case .friend: "嘿，别光顾着敲键盘啦，先喝口水喘口气！"
        case .tough: "嘴唇都要起皮了还在写？立刻去喝水，别等身体抗议。"
        }
    }

    public func notificationTitle(for kind: ReminderKind) -> String {
        switch (self, kind) {
        case (.gentle, .water): "喝口水吧"
        case (.gentle, .movement): "起来活动一下"
        case (.gentle, .eyes): "让眼睛休息片刻"
        case (.minimal, .water): "补水提醒"
        case (.minimal, .movement): "久坐活动提醒"
        case (.minimal, .eyes): "20-20-20 护眼提醒"
        case (.friend, .water): "喂，该喝水啦"
        case (.friend, .movement): "起来晃两圈吧"
        case (.friend, .eyes): "眼睛累了吧，看看窗外"
        case (.tough, .water): "立刻去喝水"
        case (.tough, .movement): "椅子黏住你了吗？"
        case (.tough, .eyes): "别盯屏幕了，抬头！"
        }
    }

    public func notificationBody(for kind: ReminderKind) -> String {
        switch (self, kind) {
        case (.gentle, .water): "给自己倒一杯水，慢慢补充能量。"
        case (.gentle, .movement): "站起来走几步，顺便舒展肩颈。"
        case (.gentle, .eyes): "看看窗外或远处，让眼睛放松一下。"
        case (.minimal, .water): "定时补水，保持精力与专注。"
        case (.minimal, .movement): "起身站立或舒展 1 分钟，缓解久坐压力。"
        case (.minimal, .eyes): "远眺 6 米外 20 秒，放松睫状肌。"
        case (.friend, .water): "别光顾着忙啦，先咕咚喝几口水润润嗓子～"
        case (.friend, .movement): "坐太久腰都要僵啦，去接杯水顺便伸个大懒腰！"
        case (.friend, .eyes): "盯着代码和文档这么久，快看看远处绿树歇 20 秒。"
        case (.tough, .water): "咖啡不算水！现在就去倒一杯，别拿脱水换进度。"
        case (.tough, .movement): "颈椎已经在发警告了。站起来走十步，少找借口。"
        case (.tough, .eyes): "再瞪着屏幕也不会多出一行灵感，闭眼远眺 20 秒！"
        }
    }

    public var eyeOverlayHeadline: String {
        switch self {
        case .gentle: "把视线移向 6 米外的远处"
        case .minimal: "远眺 20 秒 · 放松视线"
        case .friend: "快抬头看看窗外，让眼睛喘口气～"
        case .tough: "手离键盘，头抬起来，盯远处 20 秒！"
        }
    }

    public var eyeOverlaySubtitle: String {
        switch self {
        case .gentle: "轻轻眨眼，放松眼周与肩膀，暂时离开屏幕 20 秒。"
        case .minimal: "20-20-20 护眼法则 · 完成后自动计入今日记录。"
        case .friend: "别心疼这 20 秒啦，眨眨眼回来思路反而更清晰。"
        case .tough: "这 20 秒耽误不了大事，保护好眼睛才能继续战斗。"
        }
    }

    public func focusCompletedBody(minutes: Int, taskTitle: String?) -> String {
        let taskPart = taskTitle.map { "「\($0)」" } ?? ""
        switch self {
        case .gentle: return "完成 \(minutes) 分钟\(taskPart)专注。站起来活动一下，给自己一个短休息。"
        case .minimal: return "已完成 \(minutes) 分钟\(taskPart)专注，建议短休 3–5 分钟。"
        case .friend: return "漂亮！一口气专注了 \(minutes) 分钟\(taskPart)，快起来溜达一下犒劳自己！"
        case .tough: return "\(minutes) 分钟\(taskPart)拿下了。别恋战，立刻站起来活动，不然下轮掉链子。"
        }
    }

    public var wrapUpHeadline: String {
        switch self {
        case .gentle: "今天辛苦了，准备收工吧"
        case .minimal: "今日工作与健康总结"
        case .friend: "收工啦！今天表现很稳哦"
        case .tough: "到点了，合上电脑赶紧下班！"
        }
    }

    public var wrapUpSubtitle: String {
        switch self {
        case .gentle: "工作做不完可以留给明天，喝完最后一杯水，好好享受下班时光。"
        case .minimal: "复盘今日专注与健康节奏，可一键暂停今日剩余提醒。"
        case .friend: "剩下的活明天再干，今晚记得吃顿好的、早点休息～"
        case .tough: "加班不会让你变成超人，把最后一杯水喝完立刻撤退！"
        }
    }
}

/// Deterministic 7-day summary used for both Insights UI and Retina PNG weekly report export.
public struct WeeklyReportSummary: Equatable, Sendable {
    public let periodText: String
    public let totalFocusMinutes: Int
    public let totalFocusSessions: Int
    public let totalWater: Int
    public let totalMovement: Int
    public let totalEyes: Int
    public let activeDays: Int
    public let waterGoalDays: Int
    public let streakDays: Int
    public let bestFocusMinutes: Int
    public let bestFocusDayLabel: String
    public let rhythmScore: Int
    public let headline: String
    public let dailyFocus: [(label: String, minutes: Int)]

    public static func == (lhs: WeeklyReportSummary, rhs: WeeklyReportSummary) -> Bool {
        lhs.periodText == rhs.periodText &&
        lhs.totalFocusMinutes == rhs.totalFocusMinutes &&
        lhs.totalFocusSessions == rhs.totalFocusSessions &&
        lhs.totalWater == rhs.totalWater &&
        lhs.totalMovement == rhs.totalMovement &&
        lhs.totalEyes == rhs.totalEyes &&
        lhs.activeDays == rhs.activeDays &&
        lhs.waterGoalDays == rhs.waterGoalDays &&
        lhs.streakDays == rhs.streakDays &&
        lhs.bestFocusMinutes == rhs.bestFocusMinutes &&
        lhs.bestFocusDayLabel == rhs.bestFocusDayLabel &&
        lhs.rhythmScore == rhs.rhythmScore &&
        lhs.headline == rhs.headline
    }

    public static func build(
        from history: ActivityHistory,
        dailyWaterGoal: Int,
        ending now: Date = Date(),
        calendar: Calendar = .current
    ) -> WeeklyReportSummary {
        let days = history.summaries(days: 7, ending: now, calendar: calendar)
        let goal = max(1, dailyWaterGoal)
        let focusMinutes = days.reduce(0) { $0 + $1.focusMinutes }
        let focusSessions = days.reduce(0) { $0 + $1.focusSessions }
        let water = days.reduce(0) { $0 + $1.count(for: .water) }
        let movement = days.reduce(0) { $0 + $1.count(for: .movement) }
        let eyes = days.reduce(0) { $0 + $1.count(for: .eyes) }
        let activeDays = days.filter { $0.hasActivity }.count
        let waterGoalDays = days.filter { $0.count(for: .water) >= goal }.count
        let streak = history.streak(asOf: now, calendar: calendar)

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M/d"

        let startText = days.first.map { formatter.string(from: $0.day) } ?? ""
        let endText = days.last.map { formatter.string(from: $0.day) } ?? ""
        let periodText = "\(startText) – \(endText)"

        let bestDay = days.max { $0.focusMinutes < $1.focusMinutes }
        let bestMinutes = bestDay?.focusMinutes ?? 0
        let bestLabel = bestMinutes > 0 && bestDay != nil ? formatter.string(from: bestDay!.day) : "暂无"

        // Balanced 0...100 score: active consistency (40) + care volume (35) + focus effort (25)
        let activePart = min(40, Int(round(Double(activeDays) / 5.0 * 40.0)))
        let carePart = min(35, Int(round(Double(water + movement + eyes) / Double(goal * 5) * 35.0)))
        let focusPart = min(25, Int(round(Double(focusMinutes) / 300.0 * 25.0)))
        let score = min(100, activePart + carePart + focusPart)

        let headline: String
        if score >= 85 { headline = "节奏大师 · 工作与身体同样在线" }
        else if score >= 60 { headline = "稳步前行 · 正在养成好习惯" }
        else if activeDays > 0 { headline = "温和起步 · 每次小休息都算数" }
        else { headline = "新的一周 · 从第一杯水开始" }

        let dailyFocus = days.map { (label: formatter.string(from: $0.day), minutes: $0.focusMinutes) }

        return WeeklyReportSummary(
            periodText: periodText,
            totalFocusMinutes: focusMinutes,
            totalFocusSessions: focusSessions,
            totalWater: water,
            totalMovement: movement,
            totalEyes: eyes,
            activeDays: activeDays,
            waterGoalDays: waterGoalDays,
            streakDays: streak,
            bestFocusMinutes: bestMinutes,
            bestFocusDayLabel: bestLabel,
            rhythmScore: score,
            headline: headline,
            dailyFocus: dailyFocus
        )
    }
}

/// Shareable Retina PNG card rendered offscreen via SwiftUI ImageRenderer.
struct WeeklyReportPosterView: View {
    let report: WeeklyReportSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .center) {
                HStack(spacing: 10) {
                    Image(systemName: "heart.text.square.fill").font(.system(size: 30)).foregroundStyle(.teal)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Workmate 每周节奏周报").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        Text(report.periodText).font(.caption).foregroundStyle(.white.opacity(0.68))
                    }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(report.rhythmScore)").font(.system(size: 36, weight: .bold, design: .rounded)).foregroundStyle(.teal).monospacedDigit()
                    Text("本周节奏分").font(.caption2).foregroundStyle(.white.opacity(0.68))
                }
            }

            Text(report.headline)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white.opacity(0.92))
                .padding(.horizontal, 14).padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))

            HStack(spacing: 12) {
                posterTile("累计专注", "\(report.totalFocusMinutes) 分钟", "\(report.totalFocusSessions) 次完成", .indigo)
                posterTile("喝水照顾", "\(report.totalWater) 杯", "达标 \(report.waterGoalDays) 天", .blue)
                posterTile("活动与护眼", "\(report.totalMovement + report.totalEyes) 次", "连续 \(report.streakDays) 天", .orange)
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("每日专注分布").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    Text("最佳专注日：\(report.bestFocusDayLabel) (\(report.bestFocusMinutes)m)")
                        .font(.caption2).foregroundStyle(.teal)
                }
                let maxMin = max(report.dailyFocus.map(\.minutes).max() ?? 1, 25)
                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(Array(report.dailyFocus.enumerated()), id: \.offset) { _, day in
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(day.minutes > 0 ? Color.teal : Color.white.opacity(0.12))
                                .frame(height: max(6, CGFloat(day.minutes) / CGFloat(maxMin) * 64))
                            Text(day.label).font(.system(size: 10)).foregroundStyle(.white.opacity(0.65))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 86, alignment: .bottom)
            }
            .padding(14)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))

            HStack {
                Text("离线本地统计 · Workmate 4.0").font(.caption2).foregroundStyle(.white.opacity(0.5))
                Spacer()
                Text("照顾好身体，工作才能更持久").font(.caption2).foregroundStyle(.white.opacity(0.65))
            }
        }
        .padding(28)
        .frame(width: 560)
        .background(
            LinearGradient(colors: [Color(red: 0.08, green: 0.11, blue: 0.16), Color(red: 0.11, green: 0.17, blue: 0.22)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24)
        )
    }

    private func posterTile(_ title: String, _ value: String, _ sub: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption2).foregroundStyle(.white.opacity(0.65))
            Text(value).font(.system(size: 19, weight: .bold, design: .rounded)).foregroundStyle(.white).monospacedDigit()
            Text(sub).font(.caption2).foregroundStyle(tint)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
    }
}

@MainActor
enum WeeklyReportExporter {
    static func renderPNG(report: WeeklyReportSummary) -> Data? {
        let renderer = ImageRenderer(content: WeeklyReportPosterView(report: report))
        renderer.scale = 2.0
        guard let cgImage = renderer.cgImage else { return nil }
        let bitmap = NSBitmapImageRep(cgImage: cgImage)
        return bitmap.representation(using: .png, properties: [:])
    }
}
