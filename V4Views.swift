import AppKit
import SwiftUI

/// Privacy-first local clipboard history and pinned snippets workspace.
struct ClipboardWorkspaceView: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var query = ""

    private var entries: [ClipboardEntry] {
        store.clipboardData.filtered(query: query)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("搜索复制过的文字、代码或来源应用…", text: $query).textFieldStyle(.plain)
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain)
                    }
                }
                .padding(10)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))

                Toggle(isOn: Binding(
                    get: { store.clipboardData.enabled },
                    set: { store.setClipboardEnabled($0) }
                )) {
                    Label(store.clipboardData.enabled ? "记录中" : "已暂停", systemImage: store.clipboardData.enabled ? "record.circle" : "pause.circle")
                }
                .toggleStyle(.button)
                .tint(store.clipboardData.enabled ? .teal : .secondary)

                Menu("清理") {
                    Button("清空未置顶记录") { store.clearUnpinnedClipboard() }
                    Button("清空全部记录", role: .destructive) { store.clearAllClipboard() }
                }
                .disabled(store.clipboardData.entries.isEmpty)
            }

            HStack(spacing: 10) {
                Image(systemName: "lock.shield.fill").foregroundStyle(.teal)
                Text("隐私保护已开启：自动忽略密码管理器（1Password / 钥匙串等）复制的私密内容，仅保存最近 \(ClipboardStoreData.maxEntries) 条纯文本于本机。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.teal.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))

            if entries.isEmpty {
                ContentUnavailableView(
                    query.isEmpty ? "剪贴板历史还是空的" : "没有找到匹配片段",
                    systemImage: "doc.on.clipboard",
                    description: Text(query.isEmpty ? "正常在任何应用里 ⌘C 复制文字后，会自动出现在这里。常用邮箱或模板可点图钉置顶。" : "换个关键词试试。")
                )
                .frame(minHeight: 200)
            } else {
                VStack(spacing: 10) {
                    ForEach(entries) { entry in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(entry.text)
                                .font(.system(size: 13))
                                .lineLimit(4)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            HStack(spacing: 12) {
                                if entry.pinned {
                                    Label("常用置顶", systemImage: "pin.fill").font(.caption2.weight(.semibold)).foregroundStyle(.orange)
                                }
                                if let app = entry.sourceApp {
                                    Text(app).font(.caption2).foregroundStyle(.secondary)
                                }
                                Text(entry.copiedAt.formatted(date: .omitted, time: .shortened)).font(.caption2).foregroundStyle(.tertiary)
                                Spacer()
                                Button {
                                    store.copyToPasteboard(entry.text)
                                } label: {
                                    Label("一键复制", systemImage: "doc.on.doc").font(.caption)
                                }.buttonStyle(.bordered).tint(.teal).controlSize(.small)
                                Button { store.togglePinClipboard(entry.id) } label: {
                                    Image(systemName: entry.pinned ? "pin.fill" : "pin")
                                        .foregroundStyle(entry.pinned ? Color.orange : Color.secondary)
                                }.buttonStyle(.borderless).help(entry.pinned ? "取消置顶" : "置顶为常用片段")
                                Button { store.deleteClipboard(entry.id) } label: {
                                    Image(systemName: "trash").foregroundStyle(.secondary)
                                }.buttonStyle(.borderless).help("删除")
                            }
                        }
                        .padding(14)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(entry.pinned ? Color.orange.opacity(0.35) : .clear))
                    }
                }
            }
        }
    }
}

/// Optional read-only macOS Calendar agenda card on Today Dashboard.
struct TodayCalendarCard: View {
    @EnvironmentObject private var store: WorkmateStore

    private var activeMeeting: CalendarMeeting? {
        CalendarAdvisor.activeMeeting(in: store.todayMeetings, at: store.now)
    }
    private var upcoming: [CalendarMeeting] {
        CalendarAdvisor.upcomingMeetings(in: store.todayMeetings, at: store.now, limit: 3)
    }

    var body: some View {
        if store.calendarEnabled && store.calendarAuth == .authorized {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("今日日历日程", systemImage: "calendar").font(.system(size: 16, weight: .semibold))
                    Spacer()
                    Button { store.refreshCalendarNow() } label: {
                        Image(systemName: "arrow.clockwise").font(.caption)
                    }.buttonStyle(.plain).foregroundStyle(.secondary).help("刷新日历")
                }

                if let active = activeMeeting {
                    HStack(spacing: 10) {
                        Circle().fill(.indigo).frame(width: 8, height: 8)
                        Text("进行中：\(active.title)").font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("至 \(active.endDate.formatted(date: .omitted, time: .shortened)) · 自动静默").font(.caption).foregroundStyle(.indigo)
                    }
                    .padding(10)
                    .background(Color.indigo.opacity(0.1), in: RoundedRectangle(cornerRadius: 9))
                }

                if upcoming.isEmpty && activeMeeting == nil {
                    Text("今天接下来没有安排会议，安心保持自己的工作节奏吧。").font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(upcoming) { meeting in
                        HStack(spacing: 12) {
                            Text(meeting.startDate.formatted(date: .omitted, time: .shortened))
                                .font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.teal)
                                .frame(width: 48, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(meeting.title).font(.system(size: 13.5, weight: .medium)).lineLimit(1)
                                if let loc = meeting.location, !loc.isEmpty {
                                    Text(loc).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            Spacer()
                            Text(relativeCountdown(to: meeting.startDate)).font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func relativeCountdown(to date: Date) -> String {
        let mins = max(1, Int(ceil(date.timeIntervalSince(store.now) / 60)))
        if mins < 60 { return "\(mins) 分钟后" }
        return "\(mins / 60) 小时 \(mins % 60) 分后"
    }
}

/// Shareable weekly rhythm report preview + PNG export inside InsightsView.
struct WeeklyReportInsightsCard: View {
    @EnvironmentObject private var store: WorkmateStore

    private var report: WeeklyReportSummary {
        WeeklyReportSummary.build(
            from: store.history,
            dailyWaterGoal: store.settings.dailyWaterGoal,
            ending: store.now,
            calendar: store.schedule.calendar
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Label("本周节奏周报", systemImage: "sparkles.rectangle.stack").font(.system(size: 17, weight: .semibold))
                    Text("\(report.periodText) · \(report.headline)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.exportWeeklyReportPNG()
                } label: {
                    Label("导出周报图片 (PNG)", systemImage: "photo.badge.arrow.down")
                }.buttonStyle(.borderedProminent).tint(.teal)
            }

            HStack(spacing: 12) {
                statPill("节奏评分", "\(report.rhythmScore) 分", .teal)
                statPill("本周专注", "\(report.totalFocusMinutes) 分", .indigo)
                statPill("喝水达标", "\(report.waterGoalDays) / 7 天", .blue)
                statPill("最佳专注日", report.bestFocusDayLabel, .orange)
            }
        }
        .padding(18)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }

    private func statPill(_ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(tint).monospacedDigit()
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }
}

/// V4 Settings card: Global Command Palette Hotkey, Reminder Persona, and EventKit Calendar Link.
struct V4SettingsCard: View {
    @EnvironmentObject private var store: WorkmateStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("V4 极速指令、人格语气与日历联动", systemImage: "bolt.shield.fill").font(.headline)

            // 1. Global Shortcut
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("极速命令面板全局快捷键")
                    Text("在任意应用随时呼出，一键记喝水、开专注、存便签或启动小游戏，无需辅助功能权限。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Picker("全局快捷键", selection: $store.shortcutPreset) {
                    ForEach(GlobalShortcutPreset.allCases) { p in Text(p.title).tag(p) }
                }.labelsHidden().frame(width: 150)
                Button("立即体验") { store.toggleCommandPalette() }.buttonStyle(.bordered)
            }

            Divider()

            // 2. Reminder Persona
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("提醒人格与语气")
                    Spacer()
                    Picker("提醒语气", selection: $store.persona) {
                        ForEach(ReminderPersona.allCases) { p in Text(p.title).tag(p) }
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 340)
                }
                Text("语气预览：「\(store.persona.previewQuote)」")
                    .font(.caption).foregroundStyle(.teal)
            }

            Divider()

            // 3. System Calendar (EventKit opt-in)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Label("macOS 系统日历联动（只读）", systemImage: "calendar")
                        Text("状态：\(store.calendarAuth.rawValue) · 会前 5 分钟提醒喝水，会议中自动静默提醒。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if store.calendarAuth == .authorized {
                        Toggle("启用日历联动", isOn: $store.calendarEnabled).labelsHidden().toggleStyle(.switch)
                    } else {
                        Button("开启并授权日历") { store.enableAndAuthorizeCalendar() }.buttonStyle(.borderedProminent).tint(.teal)
                    }
                }
                if store.calendarEnabled && store.calendarAuth == .authorized {
                    Toggle("会议开始前 5 分钟发送喝水/休息提示", isOn: $store.calendarPreMeetingAlertEnabled)
                        .font(.caption)
                }
            }
        }
        .padding(18)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }
}

private final class CommandPalettePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var onDismiss: (() -> Void)?

    override func resignKey() {
        super.resignKey()
        onDismiss?()
    }
    override func cancelOperation(_ sender: Any?) {
        onDismiss?()
    }
}

@MainActor
final class CommandPaletteController {
    private var panel: CommandPalettePanel?
    private(set) var isVisible = false

    func toggle(store: WorkmateStore, openMainWindow: @escaping () -> Void) {
        if isVisible {
            dismiss()
        } else {
            show(store: store, openMainWindow: openMainWindow)
        }
    }

    func show(store: WorkmateStore, openMainWindow: @escaping () -> Void) {
        let panel: CommandPalettePanel
        if let existing = self.panel {
            panel = existing
        } else {
            panel = CommandPalettePanel(
                contentRect: NSRect(x: 0, y: 0, width: 580, height: 420),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.isReleasedWhenClosed = false
            panel.onDismiss = { [weak self] in self?.dismiss() }
            self.panel = panel
        }

        let root = CommandPaletteView(store: store, dismiss: { [weak self] in self?.dismiss() }, openMainWindow: openMainWindow)
        panel.contentView = NSHostingView(rootView: root)

        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let width: CGFloat = 580
        let height: CGFloat = 430
        let x = visible.midX - width / 2
        let y = visible.maxY - height - 110
        panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        isVisible = true
    }

    func dismiss() {
        isVisible = false
        panel?.orderOut(nil)
    }
}

private struct CommandPaletteView: View {
    @ObservedObject var store: WorkmateStore
    let dismiss: () -> Void
    let openMainWindow: () -> Void

    @State private var query = ""
    @State private var selectedIndex = 0
    @FocusState private var searchFocused: Bool

    private var gameSummaries: [(id: String, title: String, icon: String)] {
        ((try? ArcadeCatalog.load()) ?? ArcadeCatalog.nativeGames).map { ($0.id, $0.title, $0.icon) }
    }

    private var items: [PaletteItem] {
        CommandPaletteEngine.items(
            query: query,
            isAmbientPlaying: store.ambientPlaying,
            isQuietActive: store.quietSession.active(at: store.now),
            isKeepAwakeActive: store.keepAwake.manuallyActive,
            warmFilterTitle: store.warmFilter.preset.title,
            recentClipboard: store.clipboardData.entries,
            snippets: store.snippetsData.snippets,
            games: gameSummaries
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "bolt.circle.fill").font(.title2).foregroundStyle(.teal)
                TextField("输入指令：/rb 日报、贴图、专注、白噪音，或「贴纸 内容」…", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .focused($searchFocused)
                    .onSubmit { executeSelected() }
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain)
                }
                Text("Esc").font(.caption2).padding(.horizontal, 6).padding(.vertical, 3).background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 5)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18).padding(.vertical, 15)

            Divider()

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        Button {
                            execute(item.action)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 15))
                                    .foregroundStyle(index == selectedIndex ? .white : .teal)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.system(size: 13.5, weight: .medium)).lineLimit(1)
                                    Text(item.subtitle).font(.caption2).foregroundStyle(index == selectedIndex ? .white.opacity(0.8) : .secondary).lineLimit(1)
                                }
                                Spacer()
                                if index == selectedIndex {
                                    Text("↵").font(.caption.weight(.bold)).foregroundStyle(.white.opacity(0.85))
                                }
                            }
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(index == selectedIndex ? Color.teal : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                            .foregroundStyle(index == selectedIndex ? .white : .primary)
                            .contentShape(RoundedRectangle(cornerRadius: 9))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(10)
            }

            Divider()
            HStack {
                Text("↑↓ 选择 · 回车执行 · 输入「记 内容」速存便签 · 「大事 内容」加任务")
                    .font(.caption2).foregroundStyle(.secondary)
                Spacer()
                Text("Workmate 极速面板").font(.caption2).foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16).padding(.vertical, 9)
        }
        .frame(width: 580, height: 430)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.14)))
        .preferredColorScheme(store.appearance.colorScheme)
        .onAppear { searchFocused = true; selectedIndex = 0 }
        .onChange(of: query) { _, _ in selectedIndex = 0 }
        .onKeyPress(.downArrow) {
            if !items.isEmpty { selectedIndex = (selectedIndex + 1) % items.count }
            return .handled
        }
        .onKeyPress(.upArrow) {
            if !items.isEmpty { selectedIndex = (selectedIndex - 1 + items.count) % items.count }
            return .handled
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
    }

    private func executeSelected() {
        guard items.indices.contains(selectedIndex) else { return }
        execute(items[selectedIndex].action)
    }

    private func execute(_ action: PaletteAction) {
        dismiss()
        switch action {
        case .completeReminder(let kind):
            store.complete(kind)
            store.feedback = "已记录一次\(kind.shortLabel)"
        case .startFocus(let minutes):
            store.startFocus(minutes: minutes)
            store.feedback = "已开始 \(minutes) 分钟专注"
        case .startQuiet(let minutes):
            store.startQuiet(minutes: minutes)
            store.feedback = "已开启 \(minutes) 分钟会议免打扰"
        case .endQuiet:
            store.endQuiet()
        case .toggleAmbient:
            store.toggleAmbientPlayback()
        case .applyAmbientPreset(let id):
            if let preset = AmbientPreset.all.first(where: { $0.id == id }) { store.applyAmbientPreset(preset) }
        case .openEyeBreakOverlay:
            store.previewEyeBreakOverlay()
        case .openWrapUp:
            openMainWindow()
            store.showsWrapUp = true
        case .openMainWindow:
            openMainWindow()
        case .addQuickNote(let text):
            store.addDirectQuickNote(text)
        case .addDailyTask(let title):
            store.addDailyTask(title)
            store.feedback = "已加入今日大事：\(title)"
        case .copyClipboard(let text):
            store.copyToPasteboard(text)
        case .openGame(let id):
            store.requestedGameID = id
            openMainWindow()
        case .toggleKeepAwake:
            if store.keepAwake.manuallyActive { store.stopKeepAwake() } else { store.startKeepAwake(minutes: 60) }
        case .cycleWarmFilter:
            store.cycleWarmFilterPreset()
        case .exportBackup:
            openMainWindow()
            store.exportFullBackup()
        case .copySnippet(let id):
            store.copyRenderedSnippet(id)
        case .pinClipboardImage:
            store.pinClipboardScreenshot()
        case .createStickyNote(let body):
            store.addStickyPin(title: "", body: body, color: .amber)
        case .openToolbox:
            store.requestedToolboxTab = .snippets
            openMainWindow()
        case .openBookReader:
            store.requestedOpenBookReader = true
            openMainWindow()
        }
    }
}
