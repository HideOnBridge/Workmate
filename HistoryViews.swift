import Charts
import SwiftUI

struct QuietControlsView: View {
    @EnvironmentObject private var store: WorkmateStore

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: store.quietSession.active(at: store.now) ? "moon.zzz.fill" : "person.line.dotted.person")
                .font(.system(size: 22)).foregroundStyle(.indigo).frame(width: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(store.quietSession.active(at: store.now) ? "会议免打扰中" : "马上要开会？")
                    .font(.system(size: 14, weight: .semibold))
                Text(quietSubtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if store.quietSession.active(at: store.now) {
                Button("提前结束") { store.endQuiet() }.buttonStyle(.bordered)
            } else {
                Menu {
                    Button("30 分钟") { store.startQuiet(minutes: 30) }
                    Button("60 分钟") { store.startQuiet(minutes: 60) }
                    Button("90 分钟") { store.startQuiet(minutes: 90) }
                } label: {
                    Label("开始免打扰", systemImage: "moon.zzz")
                }.buttonStyle(.bordered)
            }
        }
        .padding(17)
        .background(Color.indigo.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
    }

    private var quietSubtitle: String {
        guard let until = store.quietSession.until, store.quietSession.active(at: store.now) else {
            return "暂缓桌面与系统提醒，结束后继续原有计划。"
        }
        return "提醒已暂缓至 \(until.formatted(date: .omitted, time: .shortened))"
    }
}

struct ReminderPresetView: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var selectedPreset = "自定义"

    private let presets: [(name: String, intervals: [ReminderKind: Int])] = [
        ("温和", [.water: 90, .movement: 90, .eyes: 45]),
        ("均衡", [.water: 60, .movement: 60, .eyes: 30]),
        ("多休息", [.water: 45, .movement: 45, .eyes: 20])
    ]

    var body: some View {
        HStack(spacing: 12) {
            Label("提醒节奏", systemImage: "slider.horizontal.3").font(.subheadline.weight(.medium))
            Spacer()
            Picker("提醒节奏", selection: $selectedPreset) {
                ForEach(presets.map(\.name) + ["自定义"], id: \.self) { name in Text(name).tag(name) }
            }
            .labelsHidden().pickerStyle(.segmented).frame(width: 250)
            .onChange(of: selectedPreset) { _, selection in
                guard let preset = presets.first(where: { $0.name == selection }) else { return }
                store.updateSettings { $0.intervalMinutes = preset.intervals }
            }
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .onAppear { selectedPreset = presets.first(where: { $0.intervals == store.settings.intervalMinutes })?.name ?? "自定义" }
        .onChange(of: store.settings.intervalMinutes) { _, intervals in
            selectedPreset = presets.first(where: { $0.intervals == intervals })?.name ?? "自定义"
        }
    }
}

private struct DailyChartMetric: Identifiable {
    let day: Date
    let label: String
    let value: Int
    var id: String { "\(day.timeIntervalSince1970)-\(label)" }
}

struct InsightsView: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var selectedDays = 7

    private var summaries: [DailyActivitySummary] {
        store.history.summaries(days: selectedDays, ending: store.now, calendar: store.schedule.calendar)
    }
    private var activityMetrics: [DailyChartMetric] {
        summaries.map { DailyChartMetric(day: $0.day, label: "活动", value: $0.totalActivities) }
    }
    private var focusMetrics: [DailyChartMetric] {
        summaries.map { DailyChartMetric(day: $0.day, label: "专注", value: $0.focusMinutes) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                SummaryTile(title: "连续照顾自己", value: "\(store.history.streak(asOf: store.now, calendar: store.schedule.calendar)) 天", symbol: "flame.fill", tint: .orange)
                SummaryTile(title: "今日健康活动", value: "\(store.todaySummary.totalActivities) 次", symbol: "sparkles", tint: .teal)
                SummaryTile(title: "今日专注", value: "\(store.todaySummary.focusMinutes) 分", symbol: "timer", tint: .indigo)
            }

            WeeklyReportInsightsCard()
            AppUsageInsightsCard()

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("习惯趋势").font(.system(size: 17, weight: .semibold))
                    Text("每天完成一点点就很好。空白日期代表当天没有记录。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("统计周期", selection: $selectedDays) {
                    Text("7 天").tag(7)
                    Text("30 天").tag(30)
                }.pickerStyle(.segmented).frame(width: 130)
            }

            VStack(alignment: .leading, spacing: 10) {
                Label("健康活动", systemImage: "figure.walk").font(.subheadline.weight(.medium))
                Chart(activityMetrics) { metric in
                    BarMark(x: .value("日期", metric.day, unit: .day), y: .value("次数", metric.value))
                        .foregroundStyle(Color.teal.gradient)
                        .cornerRadius(3)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: selectedDays == 7 ? 7 : 6)) { value in
                        AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day(), centered: true)
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) }
                .frame(height: 170)
            }
            .padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 10) {
                Label("专注分钟", systemImage: "timer").font(.subheadline.weight(.medium))
                Chart(focusMetrics) { metric in
                    BarMark(x: .value("日期", metric.day, unit: .day), y: .value("分钟", metric.value))
                        .foregroundStyle(Color.indigo.gradient)
                        .cornerRadius(3)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: selectedDays == 7 ? 7 : 6)) { value in
                        AxisGridLine().foregroundStyle(Color.secondary.opacity(0.12))
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day(), centered: true)
                    }
                }
                .chartYAxis { AxisMarks(position: .leading) }
                .frame(height: 150)
            }
            .padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 0) {
                Text("今天").font(.system(size: 16, weight: .semibold)).padding(.bottom, 8)
                ForEach(ReminderKind.allCases) { kind in
                    HStack(spacing: 12) {
                        Image(systemName: kind.symbol).foregroundStyle(kind.tint).frame(width: 22)
                        Text(kind.shortLabel)
                        Spacer()
                        Text("\(store.todaySummary.count(for: kind)) 次").foregroundStyle(.secondary)
                    }.font(.subheadline).padding(.vertical, 11)
                    if kind != ReminderKind.allCases.last { Divider() }
                }
                HStack {
                    Label("完成专注", systemImage: "timer")
                    Spacer()
                    Text("\(store.todaySummary.focusSessions) 次 · \(store.todaySummary.focusMinutes) 分钟").foregroundStyle(.secondary)
                }.font(.subheadline).padding(.vertical, 11)
            }
            .padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))

            HStack {
                Button { store.exportHistory() } label: { Label("导出 CSV", systemImage: "square.and.arrow.up") }
                    .buttonStyle(.bordered)
                Spacer()
                Text("保存最近一年 · 仅此 Mac 可见").font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct SummaryTile: View {
    let title: String
    let value: String
    let symbol: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(tint)
            Text(value).font(.system(size: 21, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8)
            Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
        .padding(15).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }
}
