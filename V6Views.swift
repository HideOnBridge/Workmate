import Charts
import SwiftUI

enum ToolboxTab: String, CaseIterable, Identifiable {
    case snippets = "快捷短语"
    case pins = "悬浮贴纸"
    case pulse = "性能监控"
    case worldClock = "时钟与倒数日"

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .snippets: "text.badge.star"
        case .pins: "pin.fill"
        case .pulse: "gauge.with.dots.needle.67percent"
        case .worldClock: "globe.asia.australia.fill"
        }
    }
}

/// Compact V6 milestone countdown strip shown on TodayDashboard when milestones exist.
struct TodayMilestoneStrip: View {
    @EnvironmentObject private var store: WorkmateStore
    let onOpenWorldClock: () -> Void

    var body: some View {
        if let nearest = store.worldClockData.nearestUpcomingMilestone(from: store.now, calendar: store.schedule.calendar) {
            Button(action: onOpenWorldClock) {
                HStack(spacing: 12) {
                    Image(systemName: nearest.milestone.symbol)
                        .font(.system(size: 16))
                        .foregroundStyle(.teal)
                    if nearest.days == 0 {
                        Text("就是今天！\(nearest.milestone.title)")
                            .font(.subheadline.weight(.semibold))
                    } else {
                        Text("距离「\(nearest.milestone.title)」还有")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("\(nearest.days) 天")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.teal)
                            .monospacedDigit()
                    }
                    Spacer()
                    if let sample = store.pulseHistory.latest {
                        Text("CPU \(Int(sample.cpuPercent.rounded()))% · MEM \(Int(sample.memoryPercent.rounded()))%")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 15).padding(.vertical, 11)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
        }
    }
}

/// Unified V6 Efficiency Toolbox workspace housing Snippets, Floating Pins, System Pulse, and World Clock/Countdown.
struct ToolboxWorkspaceView: View {
    @EnvironmentObject private var store: WorkmateStore
    @Binding var activeTab: ToolboxTab

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 8) {
                ForEach(ToolboxTab.allCases) { tab in
                    let selected = activeTab == tab
                    Button { activeTab = tab } label: {
                        Label(tab.rawValue, systemImage: tab.symbol)
                            .font(.system(size: 13, weight: selected ? .semibold : .regular))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(selected ? Color.teal : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(selected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }

            switch activeTab {
            case .snippets: SnippetsPanelView()
            case .pins: FloatingPinsPanelView()
            case .pulse: SystemPulsePanelView()
            case .worldClock: WorldClockPanelView()
            }
        }
    }
}

// MARK: - 1. Dynamic Snippets & Templates

private struct SnippetsPanelView: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var query = ""
    @State private var selectedCategory: SnippetCategory? = nil
    @State private var showingEditor = false
    @State private var editingSnippet: TextSnippet? = nil
    @State private var draftTitle = ""
    @State private var draftShortcut = ""
    @State private var draftBody = ""
    @State private var draftCategory: SnippetCategory = .work

    private var filtered: [TextSnippet] {
        store.snippetsData.filtered(query: query, category: selectedCategory)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("搜索短语标题、/短码 或正文…", text: $query).textFieldStyle(.plain)
                }
                .padding(9)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))

                Button { openNewEditor() } label: {
                    Label("新建短语", systemImage: "plus")
                }.buttonStyle(.borderedProminent).tint(.teal)
            }

            HStack(spacing: 8) {
                categoryChip(nil, title: "全部", symbol: "square.grid.2x2")
                ForEach(SnippetCategory.allCases) { cat in
                    categoryChip(cat, title: cat.title, symbol: cat.symbol)
                }
                Spacer()
            }

            HStack(spacing: 10) {
                Image(systemName: "wand.and.stars").foregroundStyle(.teal)
                Text("支持动态变量：{{date}} 日期、{{time}} 时间、{{weekday}} 星期、{{clipboard}} 当前剪贴板；在 ⌥+空格 极速面板里直接输入 /短码 也能秒复制。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.teal.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))

            if filtered.isEmpty {
                ContentUnavailableView("没有匹配的短语模板", systemImage: "text.badge.star", description: Text("点击右上角「新建短语」保存你的高频文案、汇报骨架或常用指令。"))
                    .frame(minHeight: 180)
            } else {
                VStack(spacing: 10) {
                    ForEach(filtered) { item in
                        let renderedPreview = SnippetRenderer.render(
                            item.body,
                            now: store.now,
                            calendar: store.schedule.calendar,
                            clipboard: store.clipboardData.entries.first?.text
                        )
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: item.category.symbol).foregroundStyle(.teal)
                                Text(item.title).font(.system(size: 14.5, weight: .semibold))
                                if !item.shortcut.isEmpty {
                                    Text(item.shortcut)
                                        .font(.caption.monospaced().weight(.semibold))
                                        .padding(.horizontal, 7).padding(.vertical, 2)
                                        .background(Color.teal.opacity(0.14), in: Capsule())
                                        .foregroundStyle(.teal)
                                }
                                if item.pinned {
                                    Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.orange)
                                }
                                Spacer()
                                if item.usageCount > 0 {
                                    Text("已用 \(item.usageCount) 次").font(.caption2).foregroundStyle(.tertiary)
                                }
                                Button {
                                    store.copyRenderedSnippet(item.id)
                                } label: {
                                    Label("渲染并复制", systemImage: "doc.on.doc").font(.caption)
                                }.buttonStyle(.borderedProminent).tint(.teal).controlSize(.small)
                                Button { openEditEditor(item) } label: {
                                    Image(systemName: "pencil")
                                }.buttonStyle(.borderless).help("编辑")
                                Button { store.togglePinSnippet(item.id) } label: {
                                    Image(systemName: item.pinned ? "pin.fill" : "pin")
                                        .foregroundStyle(item.pinned ? Color.orange : Color.secondary)
                                }.buttonStyle(.borderless).help(item.pinned ? "取消置顶" : "置顶")
                                Button { store.deleteSnippet(item.id) } label: {
                                    Image(systemName: "trash").foregroundStyle(.secondary)
                                }.buttonStyle(.borderless).help("删除")
                            }
                            Text(renderedPreview)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(4)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                                .background(Color(nsColor: .textBackgroundColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .padding(14)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
        .sheet(isPresented: $showingEditor) { snippetEditorSheet }
    }

    private func categoryChip(_ cat: SnippetCategory?, title: String, symbol: String) -> some View {
        let active = selectedCategory == cat
        return Button { selectedCategory = cat } label: {
            Label(title, systemImage: symbol)
                .font(.caption.weight(active ? .semibold : .regular))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(active ? Color.teal.opacity(0.16) : Color(nsColor: .controlBackgroundColor), in: Capsule())
                .foregroundStyle(active ? Color.teal : Color.primary)
        }.buttonStyle(.plain)
    }

    private func openNewEditor() {
        editingSnippet = nil
        draftTitle = ""
        draftShortcut = ""
        draftBody = ""
        draftCategory = selectedCategory ?? .work
        showingEditor = true
    }

    private func openEditEditor(_ snippet: TextSnippet) {
        editingSnippet = snippet
        draftTitle = snippet.title
        draftShortcut = snippet.shortcut
        draftBody = snippet.body
        draftCategory = snippet.category
        showingEditor = true
    }

    private var snippetEditorSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(editingSnippet == nil ? "新建快捷短语" : "编辑快捷短语").font(.headline)
                Spacer()
                Button { showingEditor = false } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
            }
            HStack(spacing: 10) {
                TextField("标题（例如：公司发票抬头）", text: $draftTitle).textFieldStyle(.roundedBorder)
                TextField("短码（例如 /fp）", text: $draftShortcut).textFieldStyle(.roundedBorder).frame(width: 130)
            }
            Picker("分类", selection: $draftCategory) {
                ForEach(SnippetCategory.allCases) { c in Text(c.title).tag(c) }
            }.pickerStyle(.segmented)

            HStack(spacing: 6) {
                Text("插入变量：").font(.caption).foregroundStyle(.secondary)
                ForEach(["{{date}}", "{{time}}", "{{weekday}}", "{{clipboard}}"], id: \.self) { token in
                    Button(token) { draftBody += token }
                        .buttonStyle(.bordered).controlSize(.mini)
                }
            }

            TextEditor(text: $draftBody)
                .font(.system(size: 13))
                .frame(height: 150)
                .padding(6)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12)))

            HStack {
                Spacer()
                Button("取消") { showingEditor = false }.buttonStyle(.bordered)
                Button("保存") {
                    if var existing = editingSnippet {
                        existing.title = draftTitle
                        existing.shortcut = draftShortcut
                        existing.body = draftBody
                        existing.category = draftCategory
                        store.updateSnippet(existing)
                    } else {
                        store.addSnippet(title: draftTitle, shortcut: draftShortcut, body: draftBody, category: draftCategory)
                    }
                    showingEditor = false
                }
                .buttonStyle(.borderedProminent).tint(.teal)
                .disabled(draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || draftBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 500)
        .preferredColorScheme(store.appearance.colorScheme)
    }
}

// MARK: - 2. Floating Desktop Stickies & Clipboard Image Pins

private struct FloatingPinsPanelView: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var newTitle = ""
    @State private var newBody = ""
    @State private var newColor: StickyNoteColor = .amber

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Clipboard Screenshot Pin Card (Snipaste-style)
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(Color.orange.opacity(0.14)).frame(width: 48, height: 48)
                    Image(systemName: "photo.badge.plus").font(.title3).foregroundStyle(.orange)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("一键截图贴图（置顶悬浮在屏幕最上层）").font(.headline)
                    Text("用系统截图（⌘⇧⌃4）或复制任意图片后点右侧按钮，即可钉在桌面对照参考，支持缩放与透明度调节。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.pinClipboardScreenshot()
                } label: {
                    Label("贴剪贴板截图", systemImage: "pin.fill")
                }.buttonStyle(.borderedProminent).tint(.orange)
                if store.activeImagePinCount > 0 {
                    Button("收起贴图 (\(store.activeImagePinCount))") {
                        store.closeAllImagePins()
                    }.buttonStyle(.bordered)
                }
            }
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))

            // Quick Create Floating Text Sticky
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("新建桌面悬浮便利贴", systemImage: "note.text.badge.plus").font(.headline)
                    Spacer()
                    HStack(spacing: 8) {
                        ForEach(StickyNoteColor.allCases) { c in
                            Button { newColor = c } label: {
                                Circle()
                                    .fill(c.accentColor)
                                    .frame(width: 18, height: 18)
                                    .overlay(Circle().strokeBorder(.white, lineWidth: newColor == c ? 2.5 : 0))
                                    .shadow(radius: newColor == c ? 2 : 0)
                            }.buttonStyle(.plain).help(c.title)
                        }
                    }
                }
                TextField("标题（可选，例如：会议核对清单）", text: $newTitle).textFieldStyle(.roundedBorder)
                TextEditor(text: $newBody)
                    .font(.system(size: 13))
                    .frame(height: 82)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12)))
                HStack {
                    Text("也可以在 ⌥+空格 极速面板中输入「贴纸 内容」秒建悬浮贴纸。").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        store.addStickyPin(title: newTitle, body: newBody, color: newColor)
                        newTitle = ""
                        newBody = ""
                    } label: {
                        Label("钉到桌面", systemImage: "pin.fill")
                    }
                    .buttonStyle(.borderedProminent).tint(.teal)
                    .disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && newBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))

            // Saved Text Stickies List
            if store.stickyPinsData.items.isEmpty {
                ContentUnavailableView("还没有桌面便利贴", systemImage: "pin", description: Text("创建的悬浮便利贴可随时折叠、调透明度、改颜色，关闭后再点「钉回桌面」即可恢复。"))
                    .frame(minHeight: 150)
            } else {
                VStack(spacing: 10) {
                    ForEach(store.stickyPinsData.items) { item in
                        HStack(spacing: 12) {
                            Circle().fill(item.color.accentColor).frame(width: 10, height: 10)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(item.title).font(.subheadline.weight(.semibold))
                                    if item.isFloating {
                                        Text("悬浮中").font(.caption2.weight(.semibold)).padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Color.teal.opacity(0.14), in: Capsule()).foregroundStyle(.teal)
                                    }
                                }
                                if !item.body.isEmpty {
                                    Text(item.body).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                }
                            }
                            Spacer()
                            Button(item.isFloating ? "收起" : "钉回桌面") {
                                store.setStickyFloating(item.id, floating: !item.isFloating)
                            }.buttonStyle(.bordered).controlSize(.small)
                            Button { store.deleteStickyPin(item.id) } label: {
                                Image(systemName: "trash").foregroundStyle(.secondary)
                            }.buttonStyle(.borderless)
                        }
                        .padding(13)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
    }
}

// MARK: - 3. Live System Pulse Dashboard

private struct SystemPulsePanelView: View {
    @EnvironmentObject private var store: WorkmateStore
    private let grid = [GridItem(.flexible()), GridItem(.flexible())]

    private var latest: SystemPulseSample? { store.pulseHistory.latest }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if let alert = store.pulseHistory.healthAlert(settings: store.systemPulseSettings) {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(alert).font(.subheadline)
                    Spacer()
                }
                .padding(13)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            }

            LazyVGrid(columns: grid, spacing: 14) {
                metricCard(
                    title: "CPU 实时占用",
                    value: latest.map { String(format: "%.1f%%", $0.cpuPercent) } ?? "--",
                    subtitle: String(format: "近期峰值 %.0f%% · 零权限本机采样", store.pulseHistory.peakCPU),
                    progress: (latest?.cpuPercent ?? 0) / 100.0,
                    symbol: "cpu",
                    tint: (latest?.cpuPercent ?? 0) > 80 ? .orange : .teal
                )
                metricCard(
                    title: "内存使用",
                    value: latest.map { String(format: "%.1f / %.0f GB", $0.memoryUsedGB, $0.memoryTotalGB) } ?? "--",
                    subtitle: latest.map { String(format: "占用 %.0f%%（含常驻与压缩内存）", $0.memoryPercent) } ?? "正在采样…",
                    progress: (latest?.memoryPercent ?? 0) / 100.0,
                    symbol: "memorychip",
                    tint: (latest?.memoryPercent ?? 0) > 85 ? .orange : .blue
                )
                metricCard(
                    title: "磁盘可用空间",
                    value: latest.map { String(format: "%.1f GB", $0.diskFreeGB) } ?? "--",
                    subtitle: latest.map { String(format: "总容量 %.0f GB · 低于 %.0f GB 提醒", $0.diskTotalGB, store.systemPulseSettings.lowDiskWarningGB) } ?? "",
                    progress: latest.map { max(0, min(1, 1.0 - $0.diskFreeGB / max($0.diskTotalGB, 1))) } ?? 0,
                    symbol: "internaldrive",
                    tint: (latest?.diskFreeGB ?? 99) < store.systemPulseSettings.lowDiskWarningGB ? .orange : .purple
                )
                metricCard(
                    title: "电池与供电",
                    value: batteryValue,
                    subtitle: batterySubtitle,
                    progress: Double(latest?.batteryPercent ?? 100) / 100.0,
                    symbol: (latest?.isCharging == true) ? "battery.100.bolt" : "battery.100",
                    tint: (latest?.batteryPercent ?? 100) < 20 ? .orange : .green
                )
            }

            // Live 60-sample CPU & Memory Trend Chart
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("实时走势（最近 60 次采样）", systemImage: "waveform.path.ecg").font(.headline)
                    Spacer()
                    HStack(spacing: 12) {
                        Label("CPU", systemImage: "circle.fill").font(.caption2).foregroundStyle(.teal)
                        Label("内存", systemImage: "circle.fill").font(.caption2).foregroundStyle(.blue)
                    }
                }
                if store.pulseHistory.samples.count >= 2 {
                    Chart {
                        ForEach(Array(store.pulseHistory.samples.enumerated()), id: \.offset) { idx, sample in
                            LineMark(
                                x: .value("采样", idx),
                                y: .value("占用", sample.cpuPercent),
                                series: .value("指标", "CPU")
                            )
                            .foregroundStyle(.teal)
                            .interpolationMethod(.catmullRom)

                            LineMark(
                                x: .value("采样", idx),
                                y: .value("占用", sample.memoryPercent),
                                series: .value("指标", "内存")
                            )
                            .foregroundStyle(.blue.opacity(0.8))
                            .interpolationMethod(.catmullRom)
                        }
                    }
                    .chartYScale(domain: 0...100)
                    .chartXAxis(.hidden)
                    .frame(height: 150)
                } else {
                    Text("正在采集本机实时性能数据，几秒后呈现走势曲线…").font(.caption).foregroundStyle(.secondary).frame(height: 100)
                }
            }
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))

            HStack {
                Toggle("在顶部菜单栏显示精简实时读数（CPU / 内存）", isOn: $store.systemPulseSettings.showInMenuBar)
                Spacer()
                Text("纯本机 Mach / IOKit 采样，无需任何额外权限").font(.caption).foregroundStyle(.secondary)
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private var batteryValue: String {
        guard let pct = latest?.batteryPercent else { return "外接电源" }
        return "\(pct)%"
    }

    private var batterySubtitle: String {
        guard let latest else { return "正在检测电源…" }
        guard latest.batteryPercent != nil else { return "台式 Mac 或电源直连供电中" }
        let state = latest.isCharging ? "充电中" : "电池供电"
        if let mins = latest.batteryRemainingMinutes {
            let h = mins / 60
            let m = mins % 60
            let label = latest.isCharging ? "约 \(h)h\(m)m 充满" : "预计续航 \(h)h\(m)m"
            return "\(state) · \(label)"
        }
        return state
    }

    private func metricCard(title: String, value: String, subtitle: String, progress: Double, symbol: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: symbol).foregroundStyle(tint)
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Spacer()
            }
            Text(value).font(.system(size: 24, weight: .bold, design: .rounded)).monospacedDigit()
            ProgressView(value: min(max(progress, 0), 1)).tint(tint)
            Text(subtitle).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - 4. World Clock Converter & Milestone Countdowns

private struct WorldClockPanelView: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var offsetHours: Double = 0
    @State private var showingAddMilestone = false
    @State private var milestoneTitle = ""
    @State private var milestoneDate = Date().addingTimeInterval(86400 * 7)
    @State private var milestoneRepeat: MilestoneRepeat = .none
    @State private var milestoneSymbol = "flag.fill"

    private var offsetMinutes: Int { Int((offsetHours * 60).rounded()) }

    private var snapshots: [CityTimeSnapshot] {
        WorldClockEngine.snapshots(
            cities: store.worldClockData.cities,
            referenceDate: store.now,
            offsetMinutes: offsetMinutes
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            // World Clock + Time Conversion Slider
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("世界时钟 · 跨时区会议换算", systemImage: "globe.asia.australia.fill").font(.headline)
                    Spacer()
                    Menu {
                        ForEach(WorldClockCatalog.allCities) { city in
                            Button("\(city.name)（\(city.region)）") {
                                store.addWorldCity(city)
                            }
                        }
                    } label: {
                        Label("添加城市", systemImage: "plus")
                    }
                    Button {
                        let text = WorldClockEngine.meetingInviteText(
                            cities: store.worldClockData.cities,
                            referenceDate: store.now,
                            offsetMinutes: offsetMinutes
                        )
                        store.copyToPasteboard(text)
                        store.feedback = "已复制多时区会议时间文案"
                    } label: {
                        Label("复制多时区时间", systemImage: "doc.on.doc")
                    }.buttonStyle(.bordered).tint(.teal)
                }

                // Time Slider
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        let previewDate = store.now.addingTimeInterval(TimeInterval(offsetMinutes * 60))
                        Text(offsetMinutes == 0
                             ? "当前本地时间：\(previewDate.formatted(date: .omitted, time: .shortened))"
                             : "换算本地时间：\(previewDate.formatted(date: .abbreviated, time: .shortened))（\(offsetHours > 0 ? "+" : "")\(String(format: "%.1f", offsetHours)) 小时）")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(offsetMinutes == 0 ? Color.primary : Color.teal)
                        Spacer()
                        if offsetMinutes != 0 {
                            Button("回到现在") { offsetHours = 0 }.buttonStyle(.link).font(.caption)
                        }
                    }
                    Slider(value: $offsetHours, in: -12...12, step: 0.5).tint(.teal)
                }
                .padding(12)
                .background(Color(nsColor: .textBackgroundColor).opacity(0.5), in: RoundedRectangle(cornerRadius: 10))

                if snapshots.isEmpty {
                    Text("点击右上角「添加城市」加入你常协作的海外时区。").font(.caption).foregroundStyle(.secondary)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(snapshots) { snap in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(snap.city.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    Spacer()
                                    Button { store.removeWorldCity(snap.city.id) } label: {
                                        Image(systemName: "xmark").font(.caption2).foregroundStyle(.tertiary)
                                    }.buttonStyle(.plain)
                                }
                                Text(snap.localTimeText)
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                HStack(spacing: 6) {
                                    Image(systemName: snap.dayPhase.symbol)
                                        .font(.caption2)
                                        .foregroundStyle(phaseTint(snap.dayPhase))
                                    Text(snap.dayPhase.label).font(.caption2).foregroundStyle(phaseTint(snap.dayPhase))
                                    Spacer()
                                    Text("\(snap.dateOffsetLabel) · \(snap.hourOffsetLabel)")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            .padding(13)
                            .background(Color(nsColor: .textBackgroundColor).opacity(0.45), in: RoundedRectangle(cornerRadius: 11))
                        }
                    }
                }
            }
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))

            // Milestones Countdown
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label("重要日子与目标倒数", systemImage: "calendar.badge.clock").font(.headline)
                    Spacer()
                    Button { showingAddMilestone = true } label: {
                        Label("添加倒数日", systemImage: "plus")
                    }.buttonStyle(.borderedProminent).tint(.teal)
                }

                if store.worldClockData.milestones.isEmpty {
                    Text("添加发薪日、项目上线、假期或纪念日，最近一条会自动展示在「今日」页。").font(.caption).foregroundStyle(.secondary)
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(store.worldClockData.milestones) { item in
                            let days = item.daysRemaining(from: store.now, calendar: store.schedule.calendar)
                            let nextDate = item.resolvedNextDate(from: store.now, calendar: store.schedule.calendar)
                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10).fill(Color.teal.opacity(0.12)).frame(width: 42, height: 42)
                                    Image(systemName: item.symbol).foregroundStyle(.teal)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    Text("\(nextDate.formatted(date: .abbreviated, time: .omitted)) · \(item.repeatRule.title)")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(days == 0 ? "今天" : (days > 0 ? "\(days) 天" : "已过 \(-days) 天"))
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                        .foregroundStyle(days >= 0 ? Color.teal : Color.secondary)
                                        .monospacedDigit()
                                    Button { store.removeMilestone(item.id) } label: {
                                        Text("删除").font(.caption2).foregroundStyle(.tertiary)
                                    }.buttonStyle(.plain)
                                }
                            }
                            .padding(13)
                            .background(Color(nsColor: .textBackgroundColor).opacity(0.45), in: RoundedRectangle(cornerRadius: 11))
                        }
                    }
                }
            }
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        }
        .sheet(isPresented: $showingAddMilestone) { addMilestoneSheet }
    }

    private func phaseTint(_ phase: CityDayPhase) -> Color {
        switch phase {
        case .work: .green
        case .evening: .orange
        case .night: .indigo
        }
    }

    private var addMilestoneSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("添加重要倒数日").font(.headline)
                Spacer()
                Button { showingAddMilestone = false } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
            }
            TextField("名称（例如：发薪日、版本上线、年假出发）", text: $milestoneTitle).textFieldStyle(.roundedBorder)
            DatePicker("目标日期", selection: $milestoneDate, displayedComponents: .date)
            Picker("循环方式", selection: $milestoneRepeat) {
                ForEach(MilestoneRepeat.allCases) { r in Text(r.title).tag(r) }
            }.pickerStyle(.segmented)
            HStack(spacing: 10) {
                Text("图标").font(.caption).foregroundStyle(.secondary)
                ForEach(["flag.fill", "yensign.circle.fill", "airplane", "sparkles", "gift.fill", "rocket.fill"], id: \.self) { sym in
                    Button { milestoneSymbol = sym } label: {
                        Image(systemName: sym)
                            .padding(8)
                            .background(milestoneSymbol == sym ? Color.teal.opacity(0.2) : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                            .foregroundStyle(milestoneSymbol == sym ? .teal : .primary)
                    }.buttonStyle(.plain)
                }
            }
            HStack {
                Spacer()
                Button("取消") { showingAddMilestone = false }.buttonStyle(.bordered)
                Button("添加") {
                    store.addMilestone(title: milestoneTitle, targetDate: milestoneDate, repeatRule: milestoneRepeat, symbol: milestoneSymbol)
                    milestoneTitle = ""
                    showingAddMilestone = false
                }
                .buttonStyle(.borderedProminent).tint(.teal)
                .disabled(milestoneTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 420)
        .preferredColorScheme(store.appearance.colorScheme)
    }
}
