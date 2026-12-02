import Combine
import SwiftUI
import UniformTypeIdentifiers

/// Compact V5 desk utility controls on TodayDashboard (Keep Awake + Warmth Filter).
struct DeskUtilitiesStrip: View {
    @EnvironmentObject private var store: WorkmateStore

    private var awakeActive: Bool {
        store.keepAwake.isActive(at: store.now, focusActive: store.focusSession.phase == .focusing)
    }
    private var warmActive: Bool {
        let i = store.warmFilter.effectiveIntensity(at: store.now, calendar: store.schedule.calendar)
        return i.warmth > 0.005 || i.dim > 0.005
    }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: awakeActive ? "cup.and.saucer.fill" : "cup.and.saucer")
                    .foregroundStyle(awakeActive ? .orange : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("防休眠亮屏").font(.caption.weight(.semibold))
                    Text(store.keepAwake.statusText(at: store.now, focusActive: store.focusSession.phase == .focusing))
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                if store.keepAwake.manuallyActive {
                    Button("关闭") { store.stopKeepAwake() }.buttonStyle(.bordered).controlSize(.small)
                } else {
                    Menu("开启") {
                        Button("保持 30 分钟") { store.startKeepAwake(minutes: 30) }
                        Button("保持 1 小时") { store.startKeepAwake(minutes: 60) }
                        Button("保持 2 小时") { store.startKeepAwake(minutes: 120) }
                        Button("一直保持（手动关闭）") { store.startKeepAwake(minutes: nil) }
                    }.controlSize(.small)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity)
            .background(awakeActive ? Color.orange.opacity(0.09) : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))

            HStack(spacing: 10) {
                Image(systemName: warmActive ? "sun.horizon.fill" : "moon.haze")
                    .foregroundStyle(warmActive ? Color.amberTint : Color.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("护眼暖光滤镜").font(.caption.weight(.semibold))
                    Text(warmActive ? "已开启 · \(store.warmFilter.preset == .off ? "夜间自动" : store.warmFilter.preset.title)" : "点击切换柔和护眼色温")
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                Menu(store.warmFilter.preset.title) {
                    ForEach(WarmFilterPreset.allCases) { preset in
                        Button(preset.title) { store.setWarmFilterPreset(preset) }
                    }
                }.controlSize(.small)
            }
            .padding(13)
            .frame(maxWidth: .infinity)
            .background(warmActive ? Color.orange.opacity(0.08) : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

private extension Color {
    static let amberTint = Color(red: 0.92, green: 0.56, blue: 0.16)
}

/// Local privacy-first foreground app usage breakdown in InsightsView.
struct AppUsageInsightsCard: View {
    @EnvironmentObject private var store: WorkmateStore

    private var topApps: [AppUsageRecord] {
        store.appUsage.topApps(on: store.now, calendar: store.schedule.calendar, limit: 6)
    }
    private var totalMinutes: Int {
        store.appUsage.totalMinutes(on: store.now, calendar: store.schedule.calendar)
    }
    private var categories: [(category: AppFocusCategory, minutes: Int)] {
        store.appUsage.categoryMinutes(on: store.now, calendar: store.schedule.calendar)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Label("今日办公时间分布", systemImage: "chart.bar.doc.horizontal").font(.system(size: 17, weight: .semibold))
                    Text("仅统计本机前台应用活跃时长（离开自动暂停，不读取窗口标题或内容）。").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("已记录 \(totalMinutes) 分钟").font(.caption.weight(.semibold)).foregroundStyle(.teal).monospacedDigit()
            }

            if !categories.isEmpty {
                HStack(spacing: 10) {
                    ForEach(categories, id: \.category.id) { item in
                        HStack(spacing: 6) {
                            Image(systemName: item.category.symbol).font(.caption).foregroundStyle(tint(item.category))
                            Text("\(item.category.title) \(item.minutes)m").font(.caption.weight(.medium)).monospacedDigit()
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(tint(item.category).opacity(0.1), in: Capsule())
                    }
                }
            }

            if topApps.isEmpty {
                Text("正常使用你的常用办公软件一会儿，这里就会自动呈现今天的注意力分布。")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                let maxSec = max(topApps.map(\.seconds).max() ?? 1, 60)
                VStack(spacing: 10) {
                    ForEach(topApps) { app in
                        HStack(spacing: 12) {
                            Image(systemName: app.category.symbol)
                                .foregroundStyle(tint(app.category))
                                .frame(width: 18)
                            Text(app.appName)
                                .font(.system(size: 13, weight: .medium))
                                .frame(width: 128, alignment: .leading)
                                .lineLimit(1)
                            GeometryReader { geo in
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(tint(app.category).gradient)
                                    .frame(width: max(8, geo.size.width * CGFloat(app.seconds) / CGFloat(maxSec)), height: 10)
                                    .frame(maxHeight: .infinity, alignment: .center)
                            }
                            .frame(height: 16)
                            Text(durationLabel(app.seconds))
                                .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                                .frame(width: 62, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }

    private func durationLabel(_ seconds: Int) -> String {
        if seconds < 60 { return "\(seconds) 秒" }
        let mins = seconds / 60
        if mins < 60 { return "\(mins) 分钟" }
        return "\(mins / 60)h \(mins % 60)m"
    }

    private func tint(_ category: AppFocusCategory) -> Color {
        switch category {
        case .creation: .teal
        case .browsing: .blue
        case .communication: .orange
        case .other: .purple
        }
    }
}

/// V5 Settings card: Keep Awake, Warmth Filter, Mini Focus Pill, App Time, and Full JSON Backup/Restore.
struct V5SettingsCard: View {
    @EnvironmentObject private var store: WorkmateStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("V5 桌面效率工具与数据备份", systemImage: "macbook.and.iphone").font(.headline)

            // 1. Keep Awake
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("防休眠保持亮屏")
                    Spacer()
                    Text(store.keepAwake.statusText(at: store.now, focusActive: store.focusSession.phase == .focusing))
                        .font(.caption).foregroundStyle(.secondary)
                    if store.keepAwake.manuallyActive {
                        Button("关闭防休眠") { store.stopKeepAwake() }.buttonStyle(.bordered)
                    } else {
                        Menu("开启防休眠") {
                            Button("30 分钟") { store.startKeepAwake(minutes: 30) }
                            Button("1 小时") { store.startKeepAwake(minutes: 60) }
                            Button("2 小时") { store.startKeepAwake(minutes: 120) }
                            Button("一直保持（手动关闭）") { store.startKeepAwake(minutes: nil) }
                        }
                    }
                }
                Toggle("专注计时期间自动防止屏幕休眠", isOn: $store.keepAwake.autoWithFocus).font(.caption)
            }

            Divider()

            // 2. Warm Filter
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("深夜护眼暖光滤镜")
                    Spacer()
                    Picker("暖光滤镜", selection: Binding(
                        get: { store.warmFilter.preset },
                        set: { store.setWarmFilterPreset($0) }
                    )) {
                        ForEach(WarmFilterPreset.allCases) { p in Text(p.title).tag(p) }
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 280)
                }
                if store.warmFilter.preset == .custom {
                    HStack(spacing: 12) {
                        Text("暖色浓度").font(.caption).frame(width: 60, alignment: .leading)
                        Slider(value: $store.warmFilter.customWarmth, in: 0...0.55).tint(.orange)
                        Text("\(Int(store.warmFilter.customWarmth * 100))%").font(.caption2).monospacedDigit().frame(width: 34)
                    }
                    HStack(spacing: 12) {
                        Text("柔光降亮").font(.caption).frame(width: 60, alignment: .leading)
                        Slider(value: $store.warmFilter.customDim, in: 0...0.40).tint(.orange)
                        Text("\(Int(store.warmFilter.customDim * 100))%").font(.caption2).monospacedDigit().frame(width: 34)
                    }
                }
                Toggle("晚间（20:00 – 07:00）自动启用微暖护眼", isOn: $store.warmFilter.autoNightEnabled).font(.caption)
            }

            Divider()

            // 3. Mini Focus Pill & App Time Insights
            Toggle("专注时显示桌面迷你悬浮倒计时胶囊（可自由拖动）", isOn: $store.focusPillEnabled)
            HStack {
                Toggle("统计今日前台应用使用时长（100% 本地）", isOn: Binding(
                    get: { store.appUsage.enabled },
                    set: { store.setAppUsageEnabled($0) }
                ))
                Spacer()
                Button("清空应用时长") { store.clearAppUsage() }.buttonStyle(.link).font(.caption)
            }

            Divider()

            // 4. Full Local Backup & Restore
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("一键本地全量备份与恢复")
                        Text("包含提醒计划、健康历史、今日大事、随手便签、置顶剪贴板、应用时长、游戏成绩与故事存档。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                HStack(spacing: 10) {
                    Button { store.exportFullBackup() } label: {
                        Label("导出备份 (.json)", systemImage: "square.and.arrow.up")
                    }.buttonStyle(.borderedProminent).tint(.teal)
                    Button { store.importFullBackup() } label: {
                        Label("从备份恢复", systemImage: "square.and.arrow.down")
                    }.buttonStyle(.bordered)
                }
            }
        }
        .padding(18)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// V5.1 Rest Gallery Workspace: User-supplied HTTPS Image/JSON Links + Local Folder + Boss Key & Auto-Blur Shield.
struct RestGalleryWorkspaceView: View {
    @EnvironmentObject private var store: WorkmateStore
    @StateObject private var loader = GalleryImageLoader()
    @State private var selectedID: UUID?
    @State private var filterMode: GalleryFilterMode = .all
    @State private var isVeiled = false
    @State private var showingAddURL = false
    @State private var urlInput = ""
    @State private var titleInput = ""
    @State private var selectedKind: GallerySourceKind = .randomFeedURL
    @State private var slideshowTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @State private var slideshowElapsed = 0

    let onBossEscape: () -> Void

    private var visibleItems: [GalleryItem] {
        store.galleryData.filtered(mode: filterMode)
    }

    private var activeItem: GalleryItem? {
        if let selectedID, let found = visibleItems.first(where: { $0.id == selectedID }) { return found }
        return visibleItems.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            toolbar
            filterBar

            if visibleItems.isEmpty {
                emptyState
            } else {
                stageViewer
                thumbnailStrip
            }

            if !isVeiled, let item = activeItem, item.kind == .bundledAsset,
               let credit = GalleryBuiltInCatalog.preset(forFilename: item.location)?.credit {
                HStack(spacing: 8) {
                    Text("摄影：\(credit.author) · \(credit.license)")
                        .foregroundStyle(.secondary)
                    Link("查看图片来源", destination: credit.sourceURL)
                }
                .font(.caption)
            }

            HStack(spacing: 10) {
                Image(systemName: "eye.slash.fill").foregroundStyle(.teal)
                Text("开启「离焦模糊」后，切换应用会遮住画面。按 ⌘B 返回「今日」。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.teal.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
        }
        .onAppear {
            if let first = activeItem {
                selectedID = first.id
                loader.load(item: first)
            }
        }
        .onChange(of: selectedID) { _, _ in
            slideshowElapsed = 0
            if let item = activeItem { loader.load(item: item) }
        }
        .onChange(of: filterMode) { _, _ in
            slideshowElapsed = 0
            if let item = activeItem {
                let same = (selectedID == item.id)
                selectedID = item.id
                if same { loader.load(item: item) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
            if store.galleryData.privacyBlurEnabled && !visibleItems.isEmpty { isVeiled = true }
        }
        .onReceive(slideshowTimer) { _ in
            let interval = store.galleryData.slideshowSeconds
            guard interval > 0, !isVeiled, let current = activeItem else { return }
            slideshowElapsed += 1
            if slideshowElapsed >= interval {
                slideshowElapsed = 0
                if current.kind == .randomFeedURL && visibleItems.count == 1 {
                    loader.load(item: current, forceRefresh: true)
                } else {
                    step(1)
                }
            }
        }
        .sheet(isPresented: $showingAddURL) { addURLSheet }
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Button { showingAddURL = true } label: {
                Label("添加 HTTPS 链接", systemImage: "link.badge.plus")
            }.buttonStyle(.borderedProminent).tint(.teal)

            Button { importLocalPhotos() } label: {
                Label("导入本地图/文件夹", systemImage: "folder.badge.plus")
            }.buttonStyle(.bordered)

            Menu {
                Button("关闭自动换图") { store.setGallerySlideshow(0) }
                Button("每 10 秒换一张") { store.setGallerySlideshow(10) }
                Button("每 20 秒换一张") { store.setGallerySlideshow(20) }
                Button("每 30 秒换一张") { store.setGallerySlideshow(30) }
                Divider()
                Button("恢复全部内置图包") {
                    let added = store.restoreGalleryBuiltIns()
                    if added > 0 {
                        filterMode = .all
                        if let first = store.galleryData.items.first(where: { $0.kind == .bundledAsset }) {
                            selectedID = first.id
                            isVeiled = false
                        }
                    }
                }
            } label: {
                Label(store.galleryData.slideshowSeconds == 0 ? "手动切换" : "轮播 \(store.galleryData.slideshowSeconds)s", systemImage: "play.rectangle")
            }

            Spacer()

            Toggle("离焦模糊", isOn: Binding(
                get: { store.galleryData.privacyBlurEnabled },
                set: { store.setGalleryPrivacyBlur($0) }
            )).toggleStyle(.switch).font(.caption)

            Button {
                isVeiled = true
                onBossEscape()
            } label: {
                Label("老板键", systemImage: "shield.lefthalf.filled")
            }
            .buttonStyle(.bordered)
            .tint(.orange)
            .keyboardShortcut("b", modifiers: [.command])
            .help("一键遮罩并立刻切回「今日」工作页（快捷键 ⌘B）")
        }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(GalleryFilterMode.allCases) { mode in
                    let count = store.galleryData.filtered(mode: mode).count
                    let active = filterMode == mode
                    Button {
                        filterMode = mode
                    } label: {
                        HStack(spacing: 5) {
                            Text(mode.title).font(.caption.weight(active ? .semibold : .regular))
                            Text("\(count)").font(.caption2.monospacedDigit()).opacity(active ? 0.9 : 0.6)
                        }
                        .padding(.horizontal, 11).padding(.vertical, 5)
                        .background(active ? Color.teal : Color(nsColor: .controlBackgroundColor), in: Capsule())
                        .foregroundStyle(active ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle.angled").font(.system(size: 42)).foregroundStyle(.teal)
            Text(filterMode == .favorites ? "还没有收藏的图片或链接" : filterMode == .custom ? "还没有添加自定义链接或本地照片" : "当前分类暂无图片")
                .font(.system(size: 18, weight: .semibold))
            Text("粘贴任意 HTTPS 图片直链、随机美图/壁纸 API 链接（支持直接返回图片或 JSON 列表），或直接导入本机图片文件夹。")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 460)
            HStack(spacing: 12) {
                Button { showingAddURL = true } label: {
                    Label("粘贴 HTTPS 链接", systemImage: "link")
                }.buttonStyle(.borderedProminent).tint(.teal).controlSize(.large)
                Button { importLocalPhotos() } label: {
                    Label("选择本地文件夹", systemImage: "folder")
                }.buttonStyle(.bordered).controlSize(.large)
            }
        }
        .padding(36)
        .frame(maxWidth: .infinity, minHeight: 340)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
    }

    private var stageViewer: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(nsColor: .controlBackgroundColor))

            if let image = loader.currentImage {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: 410)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(12)
                    .blur(radius: isVeiled ? 36 : 0)
            } else if loader.isLoading {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("正在从你配置的链接加载图片…").font(.caption).foregroundStyle(.secondary)
                }
            } else if let err = loader.errorMessage {
                VStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(.orange)
                    Text(err).font(.subheadline).foregroundStyle(.secondary)
                    if let item = activeItem {
                        Button("重试加载") { loader.load(item: item, forceRefresh: true) }.buttonStyle(.bordered)
                    }
                }.padding()
            }

            if isVeiled {
                VStack(spacing: 12) {
                    Image(systemName: "lock.shield.fill").font(.system(size: 36)).foregroundStyle(.teal)
                    Text("画廊已自动模糊保护").font(.headline)
                    Text("专注办公中，点击下方按钮恢复画面").font(.caption).foregroundStyle(.secondary)
                    Button("解锁查看") { isVeiled = false }.buttonStyle(.borderedProminent).tint(.teal)
                }
                .padding(26)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 420, maxHeight: 440)
        .overlay(alignment: .bottom) {
            if !isVeiled, let item = activeItem {
                HStack(spacing: 10) {
                    Button { step(-1) } label: { Image(systemName: "chevron.left") }.buttonStyle(.bordered).disabled(visibleItems.count <= 1)
                    Button {
                        if item.kind == .randomFeedURL {
                            loader.load(item: item, forceRefresh: true)
                        } else if visibleItems.count > 1, let pick = visibleItems.filter({ $0.id != item.id }).randomElement() {
                            selectedID = pick.id
                        } else {
                            loader.load(item: item, forceRefresh: true)
                        }
                    } label: {
                        Label("换一张", systemImage: "shuffle")
                    }.buttonStyle(.borderedProminent).tint(.teal)
                    Button { step(1) } label: { Image(systemName: "chevron.right") }.buttonStyle(.bordered).disabled(visibleItems.count <= 1)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title).font(.caption.weight(.semibold)).lineLimit(1)
                        Text(loader.resolvedCaption ?? item.kind.title).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }.padding(.leading, 4)

                    Spacer()

                    Button { store.toggleGalleryFavorite(item.id) } label: {
                        Image(systemName: item.favorite ? "star.fill" : "star").foregroundStyle(item.favorite ? .orange : .primary)
                    }.buttonStyle(.bordered).help(item.favorite ? "取消收藏" : "收藏")

                    Button { setAsWallpaper() } label: {
                        Image(systemName: "desktopcomputer")
                    }.buttonStyle(.bordered).disabled(loader.currentImage == nil).help("设为桌面壁纸")

                    Button { isVeiled = true } label: {
                        Image(systemName: "eye.slash")
                    }.buttonStyle(.bordered).help("立刻模糊遮罩")

                    Button {
                        let nextID = visibleItems.first(where: { $0.id != item.id })?.id
                        store.deleteGalleryItem(item.id)
                        selectedID = nextID
                    } label: {
                        Image(systemName: "trash")
                    }.buttonStyle(.bordered).help("移除此项")
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding(12)
            }
        }
    }

    private var thumbnailStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) {
                ForEach(visibleItems) { item in
                    let isSelected = activeItem?.id == item.id
                    Button {
                        isVeiled = false
                        selectedID = item.id
                    } label: {
                        HStack(spacing: 8) {
                            if let thumb = loader.thumbnail(for: item) {
                                Image(nsImage: thumb)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 40, height: 24)
                                    .clipShape(RoundedRectangle(cornerRadius: 5))
                                    .blur(radius: isVeiled ? 6 : 0)
                            } else {
                                Image(systemName: item.kind == .bundledAsset ? "sparkles" : item.kind == .localFile ? "photo" : item.kind == .randomFeedURL ? "sparkles.tv" : "link")
                                    .foregroundStyle(isSelected ? .white : .teal)
                            }
                            Text(item.title).font(.caption.weight(isSelected ? .semibold : .regular)).lineLimit(1)
                            if item.favorite { Image(systemName: "star.fill").font(.caption2).foregroundStyle(.orange) }
                        }
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(isSelected ? Color.teal : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
                        .foregroundStyle(isSelected ? .white : .primary)
                    }.buttonStyle(.plain)
                }
            }
        }
    }

    private var addURLSheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("添加自定义 HTTPS 图片链接", systemImage: "link.badge.plus").font(.headline)
                Spacer()
                Button { showingAddURL = false } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
            }
            Picker("链接类型", selection: $selectedKind) {
                Text("随机图 API / JSON 列表（点「换一张」每次刷新）").tag(GallerySourceKind.randomFeedURL)
                Text("单张或多行图片直链（每行一个 HTTPS 链接）").tag(GallerySourceKind.imageURL)
            }.pickerStyle(.radioGroup)

            TextField("名称备注（可选，例如：我的养眼图源）", text: $titleInput)
                .textFieldStyle(.roundedBorder)

            VStack(alignment: .leading, spacing: 4) {
                Text("HTTPS 链接地址").font(.caption).foregroundStyle(.secondary)
                TextEditor(text: $urlInput)
                    .font(.system(size: 13, design: .monospaced))
                    .frame(height: 84)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12)))
            }

            Text("仅支持 https:// 链接；Workmate 不内置第三方图源，仅在你主动查看或点击「换一张」时请求你填写的地址。")
                .font(.caption2).foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("取消") { showingAddURL = false }.buttonStyle(.bordered)
                Button("添加并查看") {
                    let lines = urlInput.split(whereSeparator: \.isNewline).map(String.init)
                    var lastAdded: GalleryItem?
                    for line in lines {
                        if let added = store.addGalleryRemoteURL(line, title: lines.count == 1 ? titleInput : nil, kind: selectedKind) {
                            lastAdded = added
                        }
                    }
                    if let lastAdded {
                        let sameSelection = (selectedID == lastAdded.id)
                        selectedID = lastAdded.id
                        if sameSelection { loader.load(item: lastAdded, forceRefresh: true) }
                        isVeiled = false
                        urlInput = ""
                        titleInput = ""
                        showingAddURL = false
                    } else {
                        store.feedback = "请输入有效的 https:// 图片或图源链接"
                    }
                }.buttonStyle(.borderedProminent).tint(.teal)
                    .disabled(urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 480)
        .preferredColorScheme(store.appearance.colorScheme)
    }

    private func step(_ delta: Int) {
        guard !visibleItems.isEmpty, let current = activeItem,
              let idx = visibleItems.firstIndex(where: { $0.id == current.id }) else { return }
        let next = (idx + delta + visibleItems.count) % visibleItems.count
        selectedID = visibleItems[next].id
    }

    private func importLocalPhotos() {
        let panel = NSOpenPanel()
        panel.title = "选择本地图片或相册文件夹"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .folder]
        panel.begin { response in
            guard response == .OK else { return }
            let urls = panel.urls
            Task { @MainActor in
                var addedCount = 0
                var firstID: UUID?
                for url in urls {
                    var isDir: ObjCBool = false
                    if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                        if let files = try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) {
                            for file in files where GalleryURLParser.supportedExtensions.contains(file.pathExtension.lowercased()) {
                                if let item = store.addGalleryLocalFile(path: file.path) {
                                    if firstID == nil { firstID = item.id }
                                    addedCount += 1
                                }
                            }
                        }
                    } else if GalleryURLParser.supportedExtensions.contains(url.pathExtension.lowercased()) {
                        if let item = store.addGalleryLocalFile(path: url.path) {
                            if firstID == nil { firstID = item.id }
                            addedCount += 1
                        }
                    }
                }
                if addedCount > 0 {
                    selectedID = firstID
                    isVeiled = false
                    store.feedback = "已导入 \(addedCount) 张本地图片"
                } else {
                    store.feedback = "所选位置未找到支持的图片（JPG/PNG/WebP/HEIC）"
                }
            }
        }
    }

    private func setAsWallpaper() {
        guard let img = loader.currentImage, let tiff = img.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) else { return }
        do {
            let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
                .appendingPathComponent("Workmate", isDirectory: true)
            try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
            let target = support.appendingPathComponent("wallpaper-\(Int(Date().timeIntervalSince1970)).png")
            try png.write(to: target, options: .atomic)
            if let screen = NSScreen.main {
                try NSWorkspace.shared.setDesktopImageURL(target, for: screen, options: [:])
                store.feedback = "已设为当前桌面壁纸"
            }
        } catch {
            store.feedback = "设置壁纸失败：\(error.localizedDescription)"
        }
    }
}
