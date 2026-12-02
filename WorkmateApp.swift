import AppKit
import SwiftUI
import UserNotifications
import ServiceManagement
import UniformTypeIdentifiers

@main
struct WorkmateApp: App {
    @NSApplicationDelegateAdaptor(WorkmateAppDelegate.self) private var appDelegate
    @StateObject private var store = WorkmateStore.shared

    var body: some Scene {
        WindowGroup("Workmate", id: "main") {
            MainView()
                .environmentObject(store)
                .preferredColorScheme(store.appearance.colorScheme)
                .frame(minWidth: 900, minHeight: 660)
        }
        .defaultSize(width: 1120, height: 760)

        MenuBarExtra {
            MenuBarView()
                .environmentObject(store)
                .preferredColorScheme(store.appearance.colorScheme)
                .frame(width: 330)
        } label: {
            Label(store.menuBarTitle, systemImage: store.focusSession.phase == .focusing ? "timer" : "heart.text.square")
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class WorkmateAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        WorkmateStore.shared.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ notification: Notification) {
        WorkmateStore.shared.shutdown()
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
}

@MainActor
final class WorkmateStore: ObservableObject {
    static let shared = WorkmateStore()
    private let stateKey = "workmate.schedule.v1"
    private let wellnessKey = "workmate.wellness.v2"
    private let presenceKey = "workmate.v3.presence"
    private let workspaceKey = "workmate.v3.workspace"
    private let ambientKey = "workmate.v3.ambient"
    private let wrapUpDayKey = "workmate.v3.lastWrapUpDay"
    private let personaKey = "workmate.v4.persona"
    private let clipboardKey = "workmate.v4.clipboard"
    private let shortcutKey = "workmate.v4.shortcut"
    private let calendarEnabledKey = "workmate.v4.calendarEnabled"
    private let calendarPreAlertKey = "workmate.v4.calendarPreAlert"
    private let keepAwakeKey = "workmate.v5.keepAwake"
    private let warmFilterKey = "workmate.v5.warmFilter"
    private let focusPillKey = "workmate.v5.focusPill"
    private let appUsageKey = "workmate.v5.appUsage"
    private let galleryKey = "workmate.v5.gallery"
    private let snippetsKey = "workmate.v6.snippets"
    private let stickyPinsKey = "workmate.v6.stickyPins"
    private let worldClockKey = "workmate.v6.worldClock"
    private let systemPulseKey = "workmate.v6.systemPulse"
    private let bookReaderKey = "workmate.v6.bookReader"
    private let center = UNUserNotificationCenter.current()
    @Published private(set) var schedule: ReminderSchedule
    @Published var now = Date()
    @Published private(set) var notificationStatus = "检查中"
    @Published private(set) var notificationDetail = ""
    @Published private(set) var notificationError: String?
    @Published private(set) var activeReminders: [ReminderKind] = []
    @Published private(set) var isTestingReminder = false
    @Published private(set) var isPaused: Bool
    @Published private(set) var history: ActivityHistory
    @Published private(set) var focusSession: FocusSession
    @Published private(set) var quietSession: TimedQuiet
    @Published var showsWelcome: Bool
    @Published private(set) var launchAtLogin = false
    @Published private(set) var launchAtLoginDetail = ""
    @Published var feedback: String?
    @Published var presenceSettings: SmartPresenceSettings {
        didSet {
            if let data = try? JSONEncoder().encode(presenceSettings) {
                UserDefaults.standard.set(data, forKey: presenceKey)
            }
        }
    }
    @Published private(set) var autoQuietReason: AutoQuietReason?
    @Published private(set) var continuousActiveMinutes = 0
    @Published private(set) var workspaceData: WorkspaceToolsData
    @Published var ambientState: AmbientMixerState {
        didSet {
            if let data = try? JSONEncoder().encode(ambientState) {
                UserDefaults.standard.set(data, forKey: ambientKey)
            }
            ambientAudio.sync(state: ambientState, playing: ambientPlaying)
        }
    }
    @Published private(set) var ambientPlaying = false
    @Published var showsWrapUp = false
    @Published var persona: ReminderPersona {
        didSet {
            UserDefaults.standard.set(persona.rawValue, forKey: personaKey)
            refreshNotifications()
        }
    }
    @Published private(set) var clipboardData: ClipboardStoreData
    @Published var shortcutPreset: GlobalShortcutPreset {
        didSet {
            UserDefaults.standard.set(shortcutPreset.rawValue, forKey: shortcutKey)
            if didStart { registerGlobalHotKey() }
        }
    }
    @Published var calendarEnabled: Bool {
        didSet {
            UserDefaults.standard.set(calendarEnabled, forKey: calendarEnabledKey)
            if calendarEnabled { refreshCalendarNow() } else { todayMeetings = [] }
        }
    }
    @Published var calendarPreMeetingAlertEnabled: Bool {
        didSet { UserDefaults.standard.set(calendarPreMeetingAlertEnabled, forKey: calendarPreAlertKey) }
    }
    @Published private(set) var calendarAuth: CalendarAuthState = .notDetermined
    @Published private(set) var todayMeetings: [CalendarMeeting] = []
    @Published var requestedGameID: String?
    @Published var keepAwake: KeepAwakeState {
        didSet {
            if let data = try? JSONEncoder().encode(keepAwake) { UserDefaults.standard.set(data, forKey: keepAwakeKey) }
            syncKeepAwake()
        }
    }
    @Published var warmFilter: WarmFilterSettings {
        didSet {
            if let data = try? JSONEncoder().encode(warmFilter) { UserDefaults.standard.set(data, forKey: warmFilterKey) }
            syncWarmFilter()
        }
    }
    @Published var focusPillEnabled: Bool {
        didSet {
            UserDefaults.standard.set(focusPillEnabled, forKey: focusPillKey)
            syncFocusMiniPill()
        }
    }
    @Published private(set) var appUsage: AppUsageData
    @Published private(set) var galleryData: GalleryStoreData
    @Published private(set) var snippetsData: SnippetsStoreData
    @Published private(set) var stickyPinsData: StickyPinsStoreData
    @Published private(set) var worldClockData: WorldClockStoreData
    @Published var systemPulseSettings: SystemPulseSettings {
        didSet {
            if let data = try? JSONEncoder().encode(systemPulseSettings) {
                UserDefaults.standard.set(data, forKey: systemPulseKey)
            }
        }
    }
    @Published private(set) var pulseHistory = SystemPulseHistory()
    @Published private(set) var activeImagePinCount = 0
    @Published var requestedToolboxTab: ToolboxTab?
    @Published private(set) var bookReaderData: BookReaderStoreData
    @Published private(set) var isBookSpeaking = false
    @Published private(set) var isFloatingReaderBarVisible = false
    @Published var requestedOpenBookReader = false
    var openMainWindowAction: (() -> Void)?
    @Published var appearance: AppAppearance {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: "workmate.appearance")
            NSApp.appearance = appearance.nativeAppearance
        }
    }
    @Published var desktopRemindersEnabled: Bool {
        didSet {
            UserDefaults.standard.set(desktopRemindersEnabled, forKey: "workmate.desktopReminders")
            updateDesktopPanel()
        }
    }
    @Published var soundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(soundEnabled, forKey: "workmate.sound")
            refreshNotifications()
        }
    }
    private let desktopPanel = ReminderPanelController()
    private let eyeBreakOverlay = EyeBreakOverlayController()
    private let ambientAudio = AmbientAudioController()
    private let pasteboardMonitor = PasteboardMonitor()
    private let calendarService = SystemCalendarService()
    private let hotKeyManager = GlobalHotKeyManager()
    private let commandPalette = CommandPaletteController()
    private let keepAwakeController = KeepAwakeController()
    private let warmFilterOverlay = WarmFilterOverlayController()
    private let focusMiniPill = FocusMiniPillController()
    private let floatingPins = FloatingPinManager()
    private let systemPulseProbe = SystemPulseProbe()
    private let bookTTS = BookTTSController()
    private let floatingReaderBar = FloatingReaderBarController()
    private var presenceTracker: SmartPresenceTracker
    private var ambientAutoStartedByFocus = false
    private var lastCalendarRefresh = Date.distantPast
    private var lastAppUsagePersist = Date.distantPast
    private var lastPulseSample = Date.distantPast
    private var alertedMeetingIDs: Set<String> = []
    private lazy var notificationScheduler = SystemNotificationScheduler(center: center) { [weak self] error in
        self?.notificationError = error
    }
    private var timer: Timer?
    private var observers: [NSObjectProtocol] = []
    private var backgroundActivity: NSObjectProtocol?
    private var didStart = false
    private var systemNotificationsAllowed = false
    private var lastPermissionCheck = Date.distantPast
    private var activeOccurrences: [ReminderKind: Date] = [:]
    private var remindersWereHeld = false

    private struct WellnessData: Codable {
        var history: ActivityHistory
        var focusSession: FocusSession
        var quietSession: TimedQuiet
    }

    private init() {
        showsWelcome = !UserDefaults.standard.bool(forKey: "workmate.welcome.v2")
        appearance = AppAppearance(rawValue: UserDefaults.standard.string(forKey: "workmate.appearance") ?? "system") ?? .system
        desktopRemindersEnabled = UserDefaults.standard.object(forKey: "workmate.desktopReminders") as? Bool ?? true
        soundEnabled = UserDefaults.standard.object(forKey: "workmate.sound") as? Bool ?? true
        if let data = UserDefaults.standard.data(forKey: presenceKey),
           let restored = try? JSONDecoder().decode(SmartPresenceSettings.self, from: data) {
            presenceSettings = restored
        } else {
            presenceSettings = SmartPresenceSettings()
        }
        if let data = UserDefaults.standard.data(forKey: workspaceKey),
           let restored = try? JSONDecoder().decode(WorkspaceToolsData.self, from: data) {
            workspaceData = restored
        } else {
            workspaceData = WorkspaceToolsData()
        }
        if let data = UserDefaults.standard.data(forKey: ambientKey),
           let restored = try? JSONDecoder().decode(AmbientMixerState.self, from: data) {
            ambientState = restored
        } else {
            ambientState = AmbientMixerState()
        }
        persona = ReminderPersona(rawValue: UserDefaults.standard.string(forKey: personaKey) ?? "gentle") ?? .gentle
        if let data = UserDefaults.standard.data(forKey: clipboardKey),
           let restored = try? JSONDecoder().decode(ClipboardStoreData.self, from: data) {
            clipboardData = restored
        } else {
            clipboardData = ClipboardStoreData()
        }
        shortcutPreset = GlobalShortcutPreset(rawValue: UserDefaults.standard.string(forKey: shortcutKey) ?? "optionSpace") ?? .optionSpace
        calendarEnabled = UserDefaults.standard.bool(forKey: calendarEnabledKey)
        calendarPreMeetingAlertEnabled = UserDefaults.standard.object(forKey: calendarPreAlertKey) as? Bool ?? true
        if let data = UserDefaults.standard.data(forKey: keepAwakeKey),
           let restored = try? JSONDecoder().decode(KeepAwakeState.self, from: data) {
            keepAwake = restored
        } else {
            keepAwake = KeepAwakeState()
        }
        if let data = UserDefaults.standard.data(forKey: warmFilterKey),
           let restored = try? JSONDecoder().decode(WarmFilterSettings.self, from: data) {
            warmFilter = restored
        } else {
            warmFilter = WarmFilterSettings()
        }
        focusPillEnabled = UserDefaults.standard.object(forKey: focusPillKey) as? Bool ?? true
        if let data = UserDefaults.standard.data(forKey: appUsageKey),
           let restored = try? JSONDecoder().decode(AppUsageData.self, from: data) {
            appUsage = restored
        } else {
            appUsage = AppUsageData()
        }
        var initialGallery: GalleryStoreData
        if let data = UserDefaults.standard.data(forKey: galleryKey),
           let restored = try? JSONDecoder().decode(GalleryStoreData.self, from: data) {
            initialGallery = restored
        } else {
            initialGallery = GalleryStoreData()
        }
        let previousGalleryPackVersion = initialGallery.seededPackVersion
        initialGallery.seedBuiltInsIfNeeded()
        if initialGallery.seededPackVersion != previousGalleryPackVersion,
           let data = try? JSONEncoder().encode(initialGallery) {
            UserDefaults.standard.set(data, forKey: galleryKey)
        }
        galleryData = initialGallery
        if let data = UserDefaults.standard.data(forKey: snippetsKey),
           let restored = try? JSONDecoder().decode(SnippetsStoreData.self, from: data) {
            snippetsData = restored
        } else {
            snippetsData = SnippetsStoreData()
        }
        if let data = UserDefaults.standard.data(forKey: stickyPinsKey),
           let restored = try? JSONDecoder().decode(StickyPinsStoreData.self, from: data) {
            stickyPinsData = restored
        } else {
            stickyPinsData = StickyPinsStoreData()
        }
        if let data = UserDefaults.standard.data(forKey: worldClockKey),
           let restored = try? JSONDecoder().decode(WorldClockStoreData.self, from: data) {
            worldClockData = restored
        } else {
            worldClockData = WorldClockStoreData()
        }
        if let data = UserDefaults.standard.data(forKey: systemPulseKey),
           let restored = try? JSONDecoder().decode(SystemPulseSettings.self, from: data) {
            systemPulseSettings = restored
        } else {
            systemPulseSettings = SystemPulseSettings()
        }
        var initialReader: BookReaderStoreData
        if let data = UserDefaults.standard.data(forKey: bookReaderKey),
           let restored = try? JSONDecoder().decode(BookReaderStoreData.self, from: data) {
            initialReader = restored
        } else {
            initialReader = BookReaderStoreData()
        }
        if initialReader.ensureBuiltInStudyGuide(),
           let data = try? JSONEncoder().encode(initialReader) {
            UserDefaults.standard.set(data, forKey: bookReaderKey)
        }
        bookReaderData = initialReader
        presenceTracker = SmartPresenceTracker(lastWrapUpDay: UserDefaults.standard.string(forKey: wrapUpDayKey))
        let restoredSchedule: ReminderSchedule
        if let data = UserDefaults.standard.data(forKey: stateKey),
           let restored = try? JSONDecoder().decode(ReminderSchedule.self, from: data) {
            restoredSchedule = restored
        } else {
            restoredSchedule = ReminderSchedule(settings: .workmateDefaults, now: Date())
        }
        schedule = restoredSchedule
        isPaused = restoredSchedule.paused
        if let data = UserDefaults.standard.data(forKey: wellnessKey),
           let restored = try? JSONDecoder().decode(WellnessData.self, from: data) {
            history = restored.history
            focusSession = restored.focusSession
            quietSession = restored.quietSession
        } else {
            var migrated = ActivityHistory()
            migrated.importLegacy(counts: restoredSchedule.completedToday, day: restoredSchedule.completionDay, now: Date(), calendar: restoredSchedule.calendar)
            history = migrated
            focusSession = FocusSession()
            quietSession = TimedQuiet()
        }
    }

    var settings: ReminderSettings { schedule.settings }
    var banner: ReminderKind? { activeReminders.first }
    var todayTotal: Int { ReminderKind.allCases.reduce(0) { $0 + (schedule.completedToday[$1] ?? 0) } }
    var nextReminder: (kind: ReminderKind, date: Date)? {
        remindersHeld ? nil : schedule.upcomingReminders(now: now, limit: 1).first
    }
    var activeCalendarMeeting: CalendarMeeting? {
        guard calendarEnabled && calendarAuth == .authorized else { return nil }
        return CalendarAdvisor.activeMeeting(in: todayMeetings, at: now)
    }
    var remindersHeld: Bool {
        focusSession.phase == .focusing || focusSession.phase == .paused || quietSession.active(at: now) || autoQuietReason != nil || activeCalendarMeeting != nil
    }
    var menuBarTitle: String {
        if focusSession.phase == .focusing { return focusCountdown }
        if quietSession.active(at: now) || autoQuietReason != nil || activeCalendarMeeting != nil { return "免打扰" }
        if systemPulseSettings.showInMenuBar, let sample = pulseHistory.latest { return sample.compactMenuBarLabel }
        return "Workmate"
    }
    var focusCountdown: String {
        let seconds = focusSession.remainingSeconds(at: now)
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
    var activeFocusTaskTitle: String? {
        workspaceData.activeTask(on: now, calendar: schedule.calendar)?.title
    }
    var todaySummary: DailyActivitySummary { history.summary(on: now, calendar: schedule.calendar) }
    var canUndoActivity: Bool { history.canUndoReminder(on: now, calendar: schedule.calendar) }
    var skippedToday: Bool {
        schedule.skippedDate.map { schedule.calendar.isDate($0, inSameDayAs: now) } ?? false
    }
    var reminderStatus: String {
        if isPaused { return "提醒已暂停" }
        if skippedToday { return "今天的提醒已跳过" }
        if quietSession.active(at: now), let until = quietSession.until {
            return "免打扰至 \(until.formatted(date: .omitted, time: .shortened))"
        }
        if let meeting = activeCalendarMeeting { return "日历会议中：\(meeting.title)" }
        if let reason = autoQuietReason { return reason.rawValue }
        if focusSession.phase == .focusing { return "专注中 · \(focusCountdown)" }
        if focusSession.phase == .paused { return "专注计时已暂停" }
        if !ReminderKind.allCases.contains(where: settings.isEnabled) { return "所有提醒已关闭" }
        return "正在温柔守护"
    }

    func shutdown() {
        hotKeyManager.unregister()
        commandPalette.dismiss()
        ambientAudio.stop()
        eyeBreakOverlay.dismiss()
        keepAwakeController.release()
        warmFilterOverlay.dismiss()
        focusMiniPill.dismiss()
        floatingPins.closeAll()
        bookTTS.stop()
        floatingReaderBar.dismiss()
        persistAppUsage()
    }

    // MARK: - V5 Keep Awake, Warm Filter, Focus Mini Pill, App Usage & Backup/Restore
    func startKeepAwake(minutes: Int?) {
        now = Date()
        keepAwake.start(minutes: minutes, now: now)
        syncKeepAwake()
        feedback = minutes.map { "已开启防休眠（\($0) 分钟）" } ?? "已开启防休眠（手动保持亮屏）"
    }

    func stopKeepAwake() {
        keepAwake.stop()
        syncKeepAwake()
        feedback = "已关闭防休眠，恢复系统正常休眠"
    }

    private func syncKeepAwake() {
        let active = keepAwake.isActive(at: now, focusActive: focusSession.phase == .focusing)
        keepAwakeController.sync(active: active)
    }

    func setWarmFilterPreset(_ preset: WarmFilterPreset) {
        warmFilter.preset = preset
        syncWarmFilter()
    }

    func cycleWarmFilterPreset() {
        let next: WarmFilterPreset
        switch warmFilter.preset {
        case .off: next = .mild
        case .mild: next = .deep
        case .deep, .custom: next = .off
        }
        setWarmFilterPreset(next)
        feedback = "护眼暖光滤镜：\(next.title)"
    }

    private func syncWarmFilter() {
        guard didStart else { return }
        let intensity = warmFilter.effectiveIntensity(at: now, calendar: schedule.calendar)
        warmFilterOverlay.sync(warmth: intensity.warmth, dim: intensity.dim)
    }

    private func syncFocusMiniPill() {
        guard didStart else { return }
        focusMiniPill.sync(store: self, enabled: focusPillEnabled)
    }

    func setAppUsageEnabled(_ enabled: Bool) { appUsage.enabled = enabled; persistAppUsage() }
    func clearAppUsage() { appUsage.clearAll(); persistAppUsage(); feedback = "已清空应用时长记录" }
    private func persistAppUsage() {
        lastAppUsagePersist = Date()
        if let data = try? JSONEncoder().encode(appUsage) {
            UserDefaults.standard.set(data, forKey: appUsageKey)
        }
    }

    @discardableResult
    func addGalleryRemoteURL(_ raw: String, title: String?, kind: GallerySourceKind) -> GalleryItem? {
        let item = galleryData.addRemoteURL(raw, title: title, kind: kind, now: Date())
        if item != nil { persistGallery() }
        return item
    }
    @discardableResult
    func addGalleryLocalFile(path: String) -> GalleryItem? {
        let item = galleryData.addLocalFile(path: path, now: Date())
        if item != nil { persistGallery() }
        return item
    }
    func toggleGalleryFavorite(_ id: UUID) { galleryData.toggleFavorite(id); persistGallery() }
    func deleteGalleryItem(_ id: UUID) { galleryData.delete(id); persistGallery() }
    func setGalleryPrivacyBlur(_ enabled: Bool) { galleryData.privacyBlurEnabled = enabled; persistGallery() }
    func setGallerySlideshow(_ seconds: Int) { galleryData.slideshowSeconds = seconds; persistGallery() }
    @discardableResult
    func restoreGalleryBuiltIns() -> Int {
        let added = galleryData.restoreBuiltIns(now: Date())
        if added > 0 {
            persistGallery()
            feedback = "已恢复 \(added) 张内置精选图片"
        } else {
            feedback = "内置精选图包已全部在列表中"
        }
        return added
    }
    private func persistGallery() {
        if let data = try? JSONEncoder().encode(galleryData) {
            UserDefaults.standard.set(data, forKey: galleryKey)
        }
    }

    func exportFullBackup() {
        now = Date()
        let defaults = UserDefaults.standard
        let allDict = defaults.dictionaryRepresentation()
        var bestScores: [String: Int] = [:]
        for (key, value) in allDict where (key.hasPrefix("workmate.games.") || (key.hasPrefix("workmate.arcade.") && key.hasSuffix(".best"))) {
            if let score = value as? Int, score > 0 { bestScores[key] = score }
        }
        var storySaves: [String: Data] = [:]
        for id in ArcadeSaveStore.gameIDs {
            if let blob = defaults.data(forKey: ArcadeSaveStore.key(for: id)) { storySaves[id] = blob }
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "5.0.0"
        let snapshot = WorkmateBackupSnapshot(
            exportedAt: now,
            appVersion: version,
            schedule: schedule,
            history: history,
            presenceSettings: presenceSettings,
            workspaceData: workspaceData,
            ambientState: ambientState,
            persona: persona,
            clipboardData: clipboardData,
            shortcutPreset: shortcutPreset,
            warmFilter: warmFilter,
            keepAwakeAutoWithFocus: keepAwake.autoWithFocus,
            focusPillEnabled: focusPillEnabled,
            appUsage: appUsage,
            gameBestScores: bestScores,
            storySaves: storySaves,
            snippetsData: snippetsData,
            stickyPinsData: stickyPinsData,
            worldClockData: worldClockData,
            systemPulseSettings: systemPulseSettings,
            bookReaderData: bookReaderData
        )
        guard let data = try? WorkmateBackupCodec.encode(snapshot) else {
            feedback = "生成备份数据失败"
            return
        }
        let panel = NSSavePanel()
        panel.title = "导出 Workmate 全量备份"
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Workmate-Backup-\(SmartPresenceTracker.dayKey(for: now)).json"
        panel.begin { [weak self] response in
            Task { @MainActor in
                guard let self, response == .OK, let url = panel.url else { return }
                do {
                    try data.write(to: url, options: .atomic)
                    self.feedback = "全量备份已成功导出"
                } catch {
                    self.feedback = "导出失败：\(error.localizedDescription)"
                }
            }
        }
    }

    func importFullBackup() {
        let panel = NSOpenPanel()
        panel.title = "选择 Workmate 备份文件 (.json)"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in
            Task { @MainActor in
                guard let self, response == .OK, let url = panel.url else { return }
                do {
                    let data = try Data(contentsOf: url)
                    let snapshot = try WorkmateBackupCodec.decode(data)
                    self.applyBackup(snapshot)
                    self.feedback = "备份已成功恢复（来源版本 \(snapshot.appVersion)）"
                } catch {
                    self.feedback = "恢复失败：\(error.localizedDescription)"
                }
            }
        }
    }

    private func applyBackup(_ snapshot: WorkmateBackupSnapshot) {
        now = Date()
        schedule = snapshot.schedule
        schedule.recoverExpired(now: now)
        isPaused = schedule.paused
        history = snapshot.history
        presenceSettings = snapshot.presenceSettings
        workspaceData = snapshot.workspaceData
        ambientState = snapshot.ambientState
        persona = snapshot.persona
        clipboardData = snapshot.clipboardData
        shortcutPreset = snapshot.shortcutPreset
        warmFilter = snapshot.warmFilter
        keepAwake.autoWithFocus = snapshot.keepAwakeAutoWithFocus
        focusPillEnabled = snapshot.focusPillEnabled
        appUsage = snapshot.appUsage
        if let s = snapshot.snippetsData { snippetsData = s; persistSnippets() }
        if let p = snapshot.stickyPinsData { stickyPinsData = p; persistStickyPins(); syncFloatingStickies() }
        if let w = snapshot.worldClockData { worldClockData = w; persistWorldClock() }
        if let pulseSet = snapshot.systemPulseSettings { systemPulseSettings = pulseSet }
        if let reader = snapshot.bookReaderData { bookReaderData = reader; persistBookReader() }

        let defaults = UserDefaults.standard
        for (key, score) in snapshot.gameBestScores {
            defaults.set(max(score, defaults.integer(forKey: key)), forKey: key)
        }
        for (id, blob) in snapshot.storySaves where ArcadeSaveStore.gameIDs.contains(id) && blob.count <= ArcadeSaveStore.maximumBytes {
            defaults.set(blob, forKey: ArcadeSaveStore.key(for: id))
        }
        persistWorkspace()
        persistClipboard()
        persistAppUsage()
        persistAndRefresh()
        syncKeepAwake()
        syncWarmFilter()
        syncFocusMiniPill()
        sampleSystemPulseIfDue()
    }

    // MARK: - V6 Snippets, Floating Pins, System Pulse & World Clock
    func addSnippet(title: String, shortcut: String, body: String, category: SnippetCategory) {
        if snippetsData.add(title: title, shortcut: shortcut, body: body, category: category, now: Date()) != nil {
            persistSnippets()
            feedback = "已保存快捷短语「\(title)」"
        }
    }
    func updateSnippet(_ snippet: TextSnippet) {
        snippetsData.update(snippet, now: Date())
        persistSnippets()
        feedback = "已更新快捷短语"
    }
    func deleteSnippet(_ id: UUID) { snippetsData.delete(id); persistSnippets() }
    func togglePinSnippet(_ id: UUID) { snippetsData.togglePin(id); persistSnippets() }
    func copyRenderedSnippet(_ id: UUID) {
        guard let item = snippetsData.snippets.first(where: { $0.id == id }) else { return }
        now = Date()
        let clipText = NSPasteboard.general.string(forType: .string) ?? clipboardData.entries.first?.text
        let rendered = SnippetRenderer.render(item.body, now: now, calendar: schedule.calendar, clipboard: clipText)
        snippetsData.markUsed(id, now: now)
        persistSnippets()
        copyToPasteboard(rendered)
        feedback = "已渲染并复制短语「\(item.title)」"
    }
    private func persistSnippets() {
        if let data = try? JSONEncoder().encode(snippetsData) { UserDefaults.standard.set(data, forKey: snippetsKey) }
    }

    func addStickyPin(title: String, body: String, color: StickyNoteColor) {
        if stickyPinsData.add(title: title, body: body, color: color, now: Date()) != nil {
            persistStickyPins()
            syncFloatingStickies()
            feedback = "已将便利贴钉在桌面最上层"
        }
    }
    func updateStickyPin(_ item: StickyPinItem) {
        stickyPinsData.update(item, now: Date())
        persistStickyPins()
        syncFloatingStickies()
    }
    func setStickyFloating(_ id: UUID, floating: Bool) {
        stickyPinsData.setFloating(id, floating: floating)
        persistStickyPins()
        syncFloatingStickies()
    }
    func deleteStickyPin(_ id: UUID) {
        stickyPinsData.delete(id)
        persistStickyPins()
        syncFloatingStickies()
    }
    func pinClipboardScreenshot() {
        if floatingPins.pinClipboardImage(appearance: appearance.nativeAppearance) {
            activeImagePinCount = floatingPins.activeImagePinCount
            feedback = "已将剪贴板图片置顶钉在桌面"
        } else {
            feedback = "剪贴板里暂无图片，先截图（⌘⇧⌃4）或复制一张图片后再试"
        }
    }
    func closeAllImagePins() {
        floatingPins.closeAllImagePins()
        activeImagePinCount = floatingPins.activeImagePinCount
        feedback = "已收起全部桌面贴图"
    }
    private func syncFloatingStickies() {
        floatingPins.syncTextStickies(
            stickyPinsData.items,
            appearance: appearance.nativeAppearance,
            onUpdate: { [weak self] updated in
                self?.stickyPinsData.update(updated, now: Date())
                self?.persistStickyPins()
            },
            onHide: { [weak self] id in
                self?.setStickyFloating(id, floating: false)
            }
        )
    }
    private func persistStickyPins() {
        if let data = try? JSONEncoder().encode(stickyPinsData) { UserDefaults.standard.set(data, forKey: stickyPinsKey) }
    }

    func addWorldCity(_ city: WorldCity) { worldClockData.addCity(city); persistWorldClock() }
    func removeWorldCity(_ id: String) { worldClockData.removeCity(id); persistWorldClock() }
    func addMilestone(title: String, targetDate: Date, repeatRule: MilestoneRepeat, symbol: String) {
        if worldClockData.addMilestone(title: title, targetDate: targetDate, repeatRule: repeatRule, symbol: symbol) != nil {
            persistWorldClock()
            feedback = "已添加倒数日「\(title)」"
        }
    }
    func removeMilestone(_ id: UUID) { worldClockData.removeMilestone(id); persistWorldClock() }
    private func persistWorldClock() {
        if let data = try? JSONEncoder().encode(worldClockData) { UserDefaults.standard.set(data, forKey: worldClockKey) }
    }

    private func sampleSystemPulseIfDue(force: Bool = false) {
        guard force || now.timeIntervalSince(lastPulseSample) >= 2.0 else { return }
        lastPulseSample = now
        let sample = systemPulseProbe.sample(now: now)
        pulseHistory.append(sample)
        activeImagePinCount = floatingPins.activeImagePinCount
    }

    // MARK: - V6 Online Book Reader, Micro-Reader & Audiobook TTS
    func setActiveOnlineBookURL(_ url: String) {
        guard bookReaderData.activeOnlineURL != url else { return }
        bookReaderData.activeOnlineURL = url
        persistBookReader()
    }
    func bookmarkCurrentOnlineSite(title: String, urlString: String) {
        if bookReaderData.addCustomSite(title: title, rawURL: urlString) != nil {
            persistBookReader()
            feedback = "已收藏该阅读网址到快捷书城栏"
        } else {
            feedback = "仅支持收藏有效的 https:// 网址"
        }
    }
    func recordBookReadingMinutes(_ minutes: Int) {
        now = Date()
        bookReaderData.recordReadingMinutes(minutes, on: now, calendar: schedule.calendar)
        persistBookReader()
    }
    func setBookDailyGoal(_ minutes: Int) {
        bookReaderData.dailyGoalMinutes = min(max(minutes, 5), 180)
        persistBookReader()
    }
    func setBookTheme(_ theme: ReaderTheme) { bookReaderData.theme = theme; persistBookReader() }
    func setBookFontSize(_ size: Double) { bookReaderData.fontSize = min(max(size, 13), 26); persistBookReader() }
    func setBookSpeechRate(_ rate: Double) { bookReaderData.speechRate = min(max(rate, 0.35), 0.70); persistBookReader() }

    @discardableResult
    func addBookToShelf(title: String, author: String, totalPages: Int, onlineURL: String?, localFilePath: String?, inlineText: String? = nil, totalChunks: Int = 0) -> BookShelfItem? {
        let item = bookReaderData.addBook(title: title, author: author, totalPages: totalPages, onlineURL: onlineURL, localFilePath: localFilePath, inlineText: inlineText, totalChunks: totalChunks, now: Date())
        if item != nil { persistBookReader() }
        return item
    }
    func updateBookProgress(_ id: UUID, currentPage: Int? = nil, currentChunk: Int? = nil, totalChunks: Int? = nil) {
        bookReaderData.updateBookProgress(id, currentPage: currentPage, currentChunk: currentChunk, totalChunks: totalChunks, now: Date())
        persistBookReader()
    }
    func deleteBook(_ id: UUID) { bookReaderData.deleteBook(id); persistBookReader() }
    func addBookNote(bookTitle: String, text: String) {
        if bookReaderData.addNote(bookTitle: bookTitle, text: text, now: Date()) != nil {
            persistBookReader()
            feedback = "已记录这条读书摘录"
        }
    }
    func deleteBookNote(_ id: UUID) { bookReaderData.deleteNote(id); persistBookReader() }

    func speakBookChunk(bookID: UUID, chunks: [BookTextParser.MicroChunk], startIndex: Int) {
        guard chunks.indices.contains(startIndex) else { stopBookSpeech(); return }
        updateBookProgress(bookID, currentChunk: startIndex, totalChunks: chunks.count)
        isBookSpeaking = true
        bookTTS.onFinishedChunk = { [weak self] in
            guard let self else { return }
            let next = startIndex + 1
            if chunks.indices.contains(next) {
                self.speakBookChunk(bookID: bookID, chunks: chunks, startIndex: next)
                if self.isFloatingReaderBarVisible {
                    self.refreshFloatingReaderBar(bookID: bookID, chunks: chunks)
                }
            } else {
                self.isBookSpeaking = false
                self.feedback = "本书语音朗读已到末尾"
            }
        }
        bookTTS.speak(chunks[startIndex].body, rate: bookReaderData.speechRate)
        if isFloatingReaderBarVisible {
            refreshFloatingReaderBar(bookID: bookID, chunks: chunks)
        }
    }

    func stopBookSpeech() {
        bookTTS.onFinishedChunk = nil
        bookTTS.stop()
        isBookSpeaking = false
    }

    func toggleFloatingReaderBar(book: BookShelfItem, chunks: [BookTextParser.MicroChunk]) {
        if floatingReaderBar.isVisible {
            dismissFloatingReaderBar()
        } else {
            refreshFloatingReaderBar(bookID: book.id, chunks: chunks)
            isFloatingReaderBarVisible = true
        }
    }

    func refreshFloatingReaderBar(bookID: UUID, chunks: [BookTextParser.MicroChunk]) {
        guard !chunks.isEmpty,
              let book = bookReaderData.books.first(where: { $0.id == bookID }) else { return }
        let idx = min(max(0, book.currentChunkIndex), chunks.count - 1)
        let chunk = chunks[idx]
        floatingReaderBar.show(
            title: book.title,
            text: chunk.body,
            progressLabel: "\(idx + 1)/\(chunks.count)",
            appearance: appearance.nativeAppearance,
            onPrev: { [weak self] in
                guard let self else { return }
                let prev = max(0, idx - 1)
                self.updateBookProgress(bookID, currentChunk: prev, totalChunks: chunks.count)
                self.refreshFloatingReaderBar(bookID: bookID, chunks: chunks)
            },
            onNext: { [weak self] in
                guard let self else { return }
                let next = min(chunks.count - 1, idx + 1)
                self.updateBookProgress(bookID, currentChunk: next, totalChunks: chunks.count)
                self.refreshFloatingReaderBar(bookID: bookID, chunks: chunks)
            },
            onToggleSpeak: { [weak self] in
                guard let self else { return }
                if self.isBookSpeaking {
                    self.stopBookSpeech()
                    self.refreshFloatingReaderBar(bookID: bookID, chunks: chunks)
                } else {
                    self.speakBookChunk(bookID: bookID, chunks: chunks, startIndex: idx)
                }
            },
            isSpeaking: isBookSpeaking,
            onClose: { [weak self] in self?.dismissFloatingReaderBar() }
        )
        isFloatingReaderBarVisible = true
    }

    func dismissFloatingReaderBar() {
        floatingReaderBar.dismiss()
        isFloatingReaderBarVisible = false
    }

    private func persistBookReader() {
        if let data = try? JSONEncoder().encode(bookReaderData) {
            UserDefaults.standard.set(data, forKey: bookReaderKey)
        }
    }

    // MARK: - V4 Command Palette, Clipboard, Calendar & Weekly PNG Report
    func registerGlobalHotKey() {
        hotKeyManager.register(shortcutPreset) { [weak self] in
            self?.toggleCommandPalette()
        }
    }

    func toggleCommandPalette() {
        commandPalette.toggle(store: self) { [weak self] in
            self?.bringMainWindowToFront()
        }
    }

    func bringMainWindowToFront() {
        openMainWindowAction?()
        NSApp.windows.first { $0.title == "Workmate" && !($0 is NSPanel) }?.deminiaturize(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func addDirectQuickNote(_ text: String) {
        now = Date()
        let prev = workspaceData.scratchpadDraft
        workspaceData.scratchpadDraft = text
        if workspaceData.saveDraftAsNote(at: now) != nil {
            feedback = "已存为随手便签"
        }
        workspaceData.scratchpadDraft = prev
        persistWorkspace()
    }

    func setClipboardEnabled(_ enabled: Bool) { clipboardData.enabled = enabled; persistClipboard() }
    func togglePinClipboard(_ id: UUID) { clipboardData.togglePin(id); persistClipboard() }
    func deleteClipboard(_ id: UUID) { clipboardData.delete(id); persistClipboard() }
    func clearUnpinnedClipboard() { clipboardData.clearUnpinned(); persistClipboard(); feedback = "已清空未置顶剪贴板记录" }
    func clearAllClipboard() { clipboardData.clearAll(); persistClipboard(); feedback = "已清空全部剪贴板记录" }
    private func persistClipboard() {
        if let data = try? JSONEncoder().encode(clipboardData) {
            UserDefaults.standard.set(data, forKey: clipboardKey)
        }
    }

    func enableAndAuthorizeCalendar() {
        Task { @MainActor in
            let state = await calendarService.requestReadAccess()
            calendarAuth = state
            if state == .authorized {
                calendarEnabled = true
                refreshCalendarNow()
                feedback = "已连接 macOS 系统日历（只读）"
            } else {
                calendarEnabled = false
                feedback = "未获得日历访问权限，可在系统设置 → 隐私与安全性 → 日历中开启。"
            }
        }
    }

    func refreshCalendarNow() {
        calendarAuth = calendarService.authorizationState()
        lastCalendarRefresh = Date()
        if calendarEnabled && calendarAuth == .authorized {
            todayMeetings = calendarService.fetchTodayMeetings(now: now, calendar: schedule.calendar)
        } else {
            todayMeetings = []
        }
    }

    func exportWeeklyReportPNG() {
        let report = WeeklyReportSummary.build(
            from: history,
            dailyWaterGoal: settings.dailyWaterGoal,
            ending: now,
            calendar: schedule.calendar
        )
        guard let pngData = WeeklyReportExporter.renderPNG(report: report) else {
            feedback = "周报图片生成失败"
            return
        }
        let panel = NSSavePanel()
        panel.title = "导出本周节奏周报"
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "Workmate-本周周报.png"
        panel.begin { [weak self] response in
            Task { @MainActor in
                guard let self, response == .OK, let url = panel.url else { return }
                do {
                    try pngData.write(to: url, options: .atomic)
                    self.feedback = "高清周报图片已保存"
                } catch {
                    self.feedback = "保存失败：\(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - V3 Workspace Tools, Ambient Mixer & Eye Break Overlay
    func addDailyTask(_ title: String) {
        now = Date()
        if workspaceData.addTask(title, on: now, calendar: schedule.calendar) != nil {
            persistWorkspace()
        }
    }
    func toggleDailyTask(_ id: UUID) {
        now = Date()
        workspaceData.toggleTask(id, on: now, calendar: schedule.calendar)
        persistWorkspace()
    }
    func selectActiveTask(_ id: UUID?) {
        now = Date()
        workspaceData.selectActiveTask(id, on: now, calendar: schedule.calendar)
        persistWorkspace()
    }
    func deleteDailyTask(_ id: UUID) {
        workspaceData.deleteTask(id)
        persistWorkspace()
    }
    func carryOverUnfinishedTasks() {
        now = Date()
        let moved = workspaceData.carryOverUnfinished(to: now, calendar: schedule.calendar)
        if moved > 0 { feedback = "已将 \(moved) 件昨日未完成事项带入今日"; persistWorkspace() }
    }
    func updateScratchpadDraft(_ text: String) {
        workspaceData.scratchpadDraft = text
        persistWorkspace()
    }
    func saveDraftNote() {
        now = Date()
        if workspaceData.saveDraftAsNote(at: now) != nil {
            feedback = "已存为本机便签"
            persistWorkspace()
        }
    }
    func togglePinNote(_ id: UUID) { workspaceData.togglePin(id); persistWorkspace() }
    func deleteNote(_ id: UUID) { workspaceData.deleteNote(id); persistWorkspace() }
    func copyToPasteboard(_ text: String) {
        guard !text.isEmpty else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        pasteboardMonitor.markSelfCopy()
        feedback = "已复制到剪贴板"
    }
    private func persistWorkspace() {
        if let data = try? JSONEncoder().encode(workspaceData) {
            UserDefaults.standard.set(data, forKey: workspaceKey)
        }
    }

    func toggleAmbientPlayback() {
        ambientAutoStartedByFocus = false
        if ambientPlaying {
            ambientPlaying = false
            ambientAudio.sync(state: ambientState, playing: false)
        } else {
            if !ambientState.hasActiveChannel { ambientState.apply(preset: AmbientPreset.all[0]) }
            ambientPlaying = true
            ambientAudio.sync(state: ambientState, playing: true)
        }
    }
    func applyAmbientPreset(_ preset: AmbientPreset) {
        ambientState.apply(preset: preset)
        ambientPlaying = true
        ambientAudio.sync(state: ambientState, playing: true)
    }
    func setAmbientLevel(_ value: Double, for channel: AmbientChannel) {
        ambientState.setLevel(value, for: channel)
        if value > 0.01 && !ambientPlaying {
            ambientPlaying = true
            ambientAudio.sync(state: ambientState, playing: true)
        } else if !ambientState.hasActiveChannel && ambientPlaying {
            ambientPlaying = false
            ambientAudio.sync(state: ambientState, playing: false)
        }
    }
    func setAmbientMasterVolume(_ value: Double) { ambientState.masterVolume = value }
    func setAmbientAutoPlay(_ enabled: Bool) { ambientState.autoPlayWithFocus = enabled }

    func previewEyeBreakOverlay() {
        eyeBreakOverlay.show(store: self, isPreview: true)
    }
    func dismissEyeBreakOverlay() {
        eyeBreakOverlay.dismiss()
        removeActiveReminder(.eyes)
    }

    func finishWelcome(profile: String) {
        if profile != "keep" {
            updateSettings {
                $0.enabled = [.water: true, .movement: true, .eyes: true]
                $0.intervalMinutes = profile == "gentle" ? [.water: 90, .movement: 90, .eyes: 45] : [.water: 60, .movement: 60, .eyes: 30]
            }
        }
        UserDefaults.standard.set(true, forKey: "workmate.welcome.v2")
        showsWelcome = false
    }

    func requestNotifications() { refreshPermission(requestIfNeeded: true) }

    func snoozeFocusRest() {
        now = Date()
        focusSession.acknowledgeCompletion()
        startQuiet(minutes: 10)
        updateDesktopPanel()
        persistAndRefresh()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            refreshLoginStatus()
            launchAtLoginDetail = "无法更改登录项：\(error.localizedDescription)"
            return
        }
        refreshLoginStatus()
    }

    private func refreshLoginStatus() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
        switch SMAppService.mainApp.status {
        case .enabled: launchAtLoginDetail = "登录 Mac 后自动启动，关窗后继续在菜单栏陪伴。"
        case .requiresApproval: launchAtLoginDetail = "请在系统设置 → 通用 → 登录项中允许 Workmate。"
        case .notRegistered: launchAtLoginDetail = "安装到“应用程序”后，可开启登录时启动。"
        default: launchAtLoginDetail = "请先将 Workmate 安装到“应用程序”。"
        }
    }

    func undoLastActivity() {
        now = Date()
        guard let kind = history.undoLastReminder(on: now, calendar: schedule.calendar) else { return }
        schedule.refreshDay(now: now)
        schedule.completedToday[kind] = history.summary(on: now, calendar: schedule.calendar).count(for: kind)
        feedback = "已撤销最近一次\(kind.title)记录"
        persistAndRefresh()
    }

    func exportHistory() {
        let panel = NSSavePanel()
        panel.title = "导出我的习惯记录"
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.nameFieldStringValue = "Workmate-习惯记录.csv"
        panel.begin { [weak self] response in
            Task { @MainActor in
                guard let self, response == .OK, let url = panel.url else { return }
                do {
                    try self.history.csv(calendar: self.schedule.calendar).write(to: url, atomically: true, encoding: .utf8)
                    self.feedback = "记录已导出"
                } catch { self.feedback = "导出失败：\(error.localizedDescription)" }
            }
        }
    }

    func startFocus(minutes: Int) {
        now = Date()
        guard focusSession.phase == .idle || focusSession.phase == .finished else { return }
        focusSession.start(minutes: minutes, now: now)
        dismissDesktopReminders()
        eyeBreakOverlay.dismiss()
        activeOccurrences = [:]
        remindersWereHeld = remindersHeld
        if ambientState.autoPlayWithFocus && ambientState.hasActiveChannel && !ambientPlaying {
            ambientAutoStartedByFocus = true
            ambientPlaying = true
            ambientAudio.sync(state: ambientState, playing: true)
        }
        syncKeepAwake()
        syncFocusMiniPill()
        persistAndRefresh()
    }

    func pauseFocus() {
        now = Date()
        if let minutes = focusSession.tick(now: now) { recordFocusCompletion(minutes) }
        focusSession.pause(now: now)
        if ambientAutoStartedByFocus && ambientPlaying {
            ambientPlaying = false
            ambientAudio.sync(state: ambientState, playing: false)
        }
        persistAndRefresh()
    }

    func resumeFocus() {
        now = Date()
        focusSession.resume(now: now)
        if ambientAutoStartedByFocus && ambientState.autoPlayWithFocus && ambientState.hasActiveChannel {
            ambientPlaying = true
            ambientAudio.sync(state: ambientState, playing: true)
        }
        persistAndRefresh()
    }

    func cancelFocus() {
        now = Date()
        focusSession.cancel()
        if ambientAutoStartedByFocus {
            ambientAutoStartedByFocus = false
            ambientPlaying = false
            ambientAudio.sync(state: ambientState, playing: false)
        }
        releaseReminderHoldIfNeeded()
        updateDesktopPanel()
        syncKeepAwake()
        syncFocusMiniPill()
        persistAndRefresh()
    }

    func finishFocusRest() { cancelFocus() }

    func startQuiet(minutes: Int) {
        now = Date()
        quietSession.start(minutes: minutes, now: now)
        dismissDesktopReminders()
        eyeBreakOverlay.dismiss()
        activeOccurrences = [:]
        remindersWereHeld = remindersHeld
        persistAndRefresh()
    }

    func endQuiet() {
        now = Date()
        quietSession.end()
        releaseReminderHoldIfNeeded()
        persistAndRefresh()
    }

    private func releaseReminderHoldIfNeeded() {
        if remindersWereHeld && !remindersHeld { schedule.recoverExpired(now: now) }
        remindersWereHeld = remindersHeld
    }

    private func recordFocusCompletion(_ minutes: Int) {
        history.recordFocus(minutes: minutes, at: focusSession.completedAt ?? now)
        let boundTitle = workspaceData.recordFocusOnActiveTask(minutes: minutes, on: now, calendar: schedule.calendar)
        if boundTitle != nil { persistWorkspace() }
        if ambientAutoStartedByFocus {
            ambientAutoStartedByFocus = false
            ambientPlaying = false
            ambientAudio.sync(state: ambientState, playing: false)
        }
        releaseReminderHoldIfNeeded()
        updateDesktopPanel()
        if systemNotificationsAllowed {
            let content = UNMutableNotificationContent()
            content.title = "这段专注完成了"
            content.body = persona.focusCompletedBody(minutes: minutes, taskTitle: boundTitle)
            content.sound = soundEnabled ? .default : nil
            let request = UNNotificationRequest(identifier: "focus-complete-\(UUID().uuidString)", content: content, trigger: nil)
            Task { try? await center.add(request) }
        } else if desktopRemindersEnabled && soundEnabled { NSSound(named: "Glass")?.play() }
    }

    func resumeToday() {
        now = Date()
        schedule.skippedDate = nil
        schedule.recoverExpired(now: now)
        persistAndRefresh()
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        now = Date()
        schedule.recoverExpired(now: now)
        history.prune(now: now, calendar: schedule.calendar, days: 365)
        remindersWereHeld = remindersHeld
        refreshLoginStatus()
        NSApp.appearance = appearance.nativeAppearance
        center.delegate = NotificationBridge.shared
        NotificationBridge.shared.onAction = { [weak self] kind, fireDate, action in
            Task { @MainActor in self?.handleNotification(kind, fireDate: fireDate, action: action) }
        }
        NotificationBridge.shared.onDelivered = { [weak self] _, _ in
            Task { @MainActor in self?.pulse() }
        }
        let clock = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pulse() }
        }
        clock.tolerance = 0.2
        RunLoop.main.add(clock, forMode: .common)
        timer = clock
        // Keep deadline checks responsive while working in another app, while still
        // allowing the Mac to sleep normally.
        backgroundActivity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "按时显示办公健康提醒")
        observers.append(NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshLoginStatus(); self?.refreshPermission(); self?.pulse() }
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshPermission(); self?.pulse() }
        })
        refreshPermission()
        registerGlobalHotKey()
        refreshCalendarNow()
        syncKeepAwake()
        syncWarmFilter()
        syncFocusMiniPill()
        sampleSystemPulseIfDue()
        syncFloatingStickies()
        sampleSystemPulseIfDue(force: true)
        pulse()
        if focusSession.phase == .finished { updateDesktopPanel() }
        persistAndRefresh()
    }

    func updateSettings(_ change: (inout ReminderSettings) -> Void) {
        now = Date()
        var updated = settings
        change(&updated)
        schedule.applySettings(updated, now: now)
        activeReminders.removeAll { !updated.isEnabled($0) }
        activeOccurrences = activeOccurrences.filter { updated.isEnabled($0.key) }
        updateDesktopPanel()
        persistAndRefresh()
    }

    func complete(_ kind: ReminderKind) {
        now = Date()
        schedule.complete(kind, now: now)
        history.record(kind, at: now)
        removeActiveReminder(kind)
        persistAndRefresh()
    }

    func snooze(_ kind: ReminderKind, minutes: Int = 10) {
        now = Date()
        schedule.snooze(kind, minutes: minutes, now: now)
        removeActiveReminder(kind)
        persistAndRefresh()
    }

    func skipToday() {
        now = Date()
        schedule.skipToday(now: now)
        dismissDesktopReminders()
        activeOccurrences = [:]
        persistAndRefresh()
    }

    func setPaused(_ paused: Bool) {
        now = Date()
        schedule.setPaused(paused, now: now)
        isPaused = schedule.paused
        if paused { dismissDesktopReminders(); activeOccurrences = [:] }
        persistAndRefresh()
    }

    func testReminder() {
        isTestingReminder = activeReminders.isEmpty
        desktopPanel.show(store: self)
        if soundEnabled { NSSound(named: "Glass")?.play() }
    }

    func dismissDesktopReminders() {
        activeReminders = []
        isTestingReminder = false
        desktopPanel.dismiss()
    }

    private func removeActiveReminder(_ kind: ReminderKind) {
        activeReminders.removeAll { $0 == kind }
        activeOccurrences[kind] = nil
        isTestingReminder = false
        updateDesktopPanel()
    }

    private func updateDesktopPanel() {
        if desktopRemindersEnabled && !quietSession.active(at: now) && (!activeReminders.isEmpty || focusSession.phase == .finished) {
            desktopPanel.show(store: self)
        } else {
            desktopPanel.dismiss()
        }
    }

    func openSystemNotificationSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    private func refreshPermission(requestIfNeeded: Bool = false) {
        lastPermissionCheck = Date()
        Task { @MainActor in
            var permission = await center.notificationSettings()
            if permission.authorizationStatus == .notDetermined && requestIfNeeded {
                do {
                    _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                    permission = await center.notificationSettings()
                } catch {
                    notificationError = error.localizedDescription
                }
            }
            switch permission.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                systemNotificationsAllowed = true
                notificationStatus = "已允许"
                notificationDetail = permission.alertSetting == .enabled ? "系统横幅已开启；桌面提醒也会独立显示。" : "系统横幅未开启，建议开启桌面悬浮提醒。"
            case .denied:
                systemNotificationsAllowed = false
                notificationStatus = "未允许"
                notificationDetail = "可在系统设置中允许通知；桌面悬浮提醒仍可使用。"
            case .notDetermined:
                systemNotificationsAllowed = false
                notificationStatus = "未授权"
                notificationDetail = "桌面悬浮提醒可直接使用，系统通知可在系统设置中开启。"
            @unknown default:
                systemNotificationsAllowed = false
                notificationStatus = "不可用"
                notificationDetail = "请开启桌面悬浮提醒。"
            }
            refreshNotifications()
        }
    }

    private func pulse() {
        now = Date()
        if now.timeIntervalSince(lastPermissionCheck) >= 60 { refreshPermission() }
        if now.timeIntervalSince(lastCalendarRefresh) >= 300 { refreshCalendarNow() }
        if let clipped = pasteboardMonitor.poll(),
           clipboardData.ingest(text: clipped.text, sourceApp: clipped.sourceApp, isConcealed: clipped.isConcealed, now: now) {
            persistClipboard()
        }
        if calendarEnabled && calendarAuth == .authorized && calendarPreMeetingAlertEnabled,
           let soonMeeting = CalendarAdvisor.preMeetingAlert(in: todayMeetings, at: now, alertedIDs: alertedMeetingIDs) {
            alertedMeetingIDs.insert(soonMeeting.id)
            feedback = "5 分钟后开会「\(soonMeeting.title)」，趁现在喝口水、活动一下吧"
            if systemNotificationsAllowed {
                let content = UNMutableNotificationContent()
                content.title = "即将开会：\(soonMeeting.title)"
                content.body = "距离开始不到 5 分钟，趁现在喝口水或起身活动一下，会议期间将自动静默。"
                content.sound = soundEnabled ? .default : nil
                let req = UNNotificationRequest(identifier: "pre-meeting-\(soonMeeting.id)", content: content, trigger: nil)
                Task { try? await center.add(req) }
            }
        }
        let previousDay = schedule.completionDay
        schedule.refreshDay(now: now)
        let didDefer = schedule.normalizeDeferredDeadlines(now: now)

        let idleSec = SystemPresenceProbe.idleSeconds()
        if idleSec < 45, let front = FrontmostAppProbe.current() {
            appUsage.record(bundleID: front.bundleID, appName: front.appName, seconds: 1, on: now, calendar: schedule.calendar)
            if now.timeIntervalSince(lastAppUsagePersist) >= 30 { persistAppUsage() }
        }
        if keepAwake.pruneIfExpired(at: now) { feedback = "防休眠定时已结束，已恢复系统休眠" }
        syncKeepAwake()
        syncWarmFilter()
        syncFocusMiniPill()
        sampleSystemPulseIfDue()

        // V3 Smart Presence: idle-return reset, fullscreen/microphone auto-quiet, end-of-day ritual
        let presence = presenceTracker.evaluate(
            settings: presenceSettings,
            idleSeconds: idleSec,
            isFullscreenApp: SystemPresenceProbe.isAnotherAppFullscreen(),
            isMicrophoneInUse: SystemPresenceProbe.isAnyMicrophoneActive(),
            now: now,
            calendar: schedule.calendar
        )
        let previousAutoQuiet = autoQuietReason
        autoQuietReason = presence.autoQuietReason
        continuousActiveMinutes = Int(presence.continuousActiveSeconds / 60)

        var didResetFromAway = false
        if presence.returnedFromBreak {
            schedule.resetDeadline(for: .movement, now: now)
            schedule.resetDeadline(for: .eyes, now: now)
            activeReminders.removeAll { $0 == .movement || $0 == .eyes }
            eyeBreakOverlay.dismiss()
            feedback = "欢迎回来，已自动为你重置活动与护眼计时"
            didResetFromAway = true
        }
        if presence.autoQuietReason != nil {
            dismissDesktopReminders()
            eyeBreakOverlay.dismiss()
        }
        if presence.triggerEndOfDay {
            if let day = presenceTracker.lastWrapUpDay {
                UserDefaults.standard.set(day, forKey: wrapUpDayKey)
            }
            showsWrapUp = true
        }

        let wasHeld = remindersWereHeld
        let focusCompletion = focusSession.tick(now: now)
        if let minutes = focusCompletion { recordFocusCompletion(minutes) }
        releaseReminderHoldIfNeeded()
        let holdEnded = (wasHeld && !remindersHeld) || (previousAutoQuiet != nil && autoQuietReason == nil)
        if holdEnded { updateDesktopPanel() }
        // Local delivery is independent of system notification authorization or Focus.
        let deadlines = schedule.deadlines
        let due = (remindersHeld || presence.isIdleAway) ? [] : schedule.takeDueReminders(now: now)
        if !due.isEmpty {
            isTestingReminder = false
            for kind in due {
                activeOccurrences[kind] = deadlines[kind]
                if !activeReminders.contains(kind) { activeReminders.append(kind) }
            }
            if due.contains(.eyes) && presenceSettings.eyeBreakOverlayEnabled && desktopRemindersEnabled {
                eyeBreakOverlay.show(store: self, isPreview: false)
                if soundEnabled && !systemNotificationsAllowed { NSSound(named: "Glass")?.play() }
            } else {
                updateDesktopPanel()
                if desktopRemindersEnabled && soundEnabled && !systemNotificationsAllowed { NSSound(named: "Glass")?.play() }
            }
        }
        if !due.isEmpty || didDefer || holdEnded || didResetFromAway || previousDay != schedule.completionDay || focusCompletion != nil {
            persistAndRefresh()
        }
    }

    private func handleNotification(_ kind: ReminderKind, fireDate: Date, action: String) {
        now = Date()
        let matchesDeadline = schedule.deadlines[kind].map { abs($0.timeIntervalSince(fireDate)) < 1 } ?? false
        let matchesActive = activeOccurrences[kind].map { abs($0.timeIntervalSince(fireDate)) < 1 } ?? false
        guard schedule.settings.isEnabled(kind), !isPaused, !skippedToday, !remindersHeld, matchesDeadline || matchesActive else { return }
        switch action {
        case NotificationBridge.completeAction: complete(kind)
        case NotificationBridge.snoozeAction: snooze(kind)
        default: pulse()
        }
    }

    private func persistAndRefresh() {
        if let data = try? JSONEncoder().encode(schedule) { UserDefaults.standard.set(data, forKey: stateKey) }
        let wellness = WellnessData(history: history, focusSession: focusSession, quietSession: quietSession)
        if let data = try? JSONEncoder().encode(wellness) { UserDefaults.standard.set(data, forKey: wellnessKey) }
        refreshNotifications()
    }

    private func refreshNotifications() {
        guard didStart else { return }
        if schedule.normalizeDeferredDeadlines(now: Date()),
           let data = try? JSONEncoder().encode(schedule) {
            UserDefaults.standard.set(data, forKey: stateKey)
        }
        let future = systemNotificationsAllowed && !remindersHeld ? schedule.projectedReminders(now: Date(), limitPerKind: 6) : []
        let retained = systemNotificationsAllowed && !isPaused && !skippedToday && !remindersHeld ? activeOccurrences : [:]
        notificationScheduler.replace(future, sound: soundEnabled, persona: persona, retaining: retained)
    }
}

final class NotificationBridge: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationBridge()
    static let category = "WORKMATE_REMINDER"
    static let completeAction = "WORKMATE_COMPLETE"
    static let snoozeAction = "WORKMATE_SNOOZE"
    var onAction: ((ReminderKind, Date, String) -> Void)?
    var onDelivered: ((ReminderKind, Date) -> Void)?

    override init() {
        super.init()
        let complete = UNNotificationAction(identifier: Self.completeAction, title: "完成", options: [])
        let snooze = UNNotificationAction(identifier: Self.snoozeAction, title: "稍后 10 分钟", options: [])
        UNUserNotificationCenter.current().setNotificationCategories([UNNotificationCategory(identifier: Self.category, actions: [complete, snooze], intentIdentifiers: [])])
    }

    private func reminder(in notification: UNNotification) -> (ReminderKind, Date)? {
        guard let raw = notification.request.content.userInfo["kind"] as? String,
              let kind = ReminderKind(rawValue: raw),
              let fireDate = notification.request.content.userInfo["fireDate"] as? NSNumber else { return nil }
        return (kind, Date(timeIntervalSince1970: fireDate.doubleValue))
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        if let (kind, date) = reminder(in: notification) { onDelivered?(kind, date) }
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        if let (kind, date) = reminder(in: response.notification) { onAction?(kind, date, response.actionIdentifier) }
        completionHandler()
    }
}

private enum AppPage: String, CaseIterable, Identifiable {
    case today = "今日", focus = "专注与休息", toolbox = "效率百宝箱", reader = "在线读书", notes = "随手便签", clipboard = "剪贴板", gallery = "休息画廊", games = "休息小游戏", reminders = "提醒计划", insights = "习惯记录", settings = "设置"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .today: "sun.max"; case .focus: "timer"; case .toolbox: "briefcase"; case .reader: "book.pages"; case .notes: "note.text"; case .clipboard: "doc.on.clipboard"; case .gallery: "photo.on.rectangle.angled"; case .games: "gamecontroller"
        case .reminders: "bell.badge"; case .insights: "chart.bar"; case .settings: "slider.horizontal.3"
        }
    }
}

struct MainView: View {
    @EnvironmentObject private var store: WorkmateStore
    @Environment(\.openWindow) private var openWindow
    @State private var selection: AppPage = .today
    @State private var toolboxTab: ToolboxTab = .snippets

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    switch selection {
                    case .today: TodayDashboard(onOpenWorldClock: { toolboxTab = .worldClock; selection = .toolbox })
                    case .focus: FocusWorkspaceView()
                    case .toolbox: ToolboxWorkspaceView(activeTab: $toolboxTab)
                    case .reader: BookReaderWorkspaceView(onBossEscape: { selection = .today })
                    case .notes: QuickNotesWorkspaceView()
                    case .clipboard: ClipboardWorkspaceView()
                    case .gallery: RestGalleryWorkspaceView(onBossEscape: { selection = .today })
                    case .games: MiniGamesView()
                    case .reminders: ReminderPlanView()
                    case .insights: InsightsView()
                    case .settings: SettingsView()
                    }
                }
                .padding(.horizontal, 38).padding(.vertical, 30)
                .frame(maxWidth: 900, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            store.openMainWindowAction = { openWindow(id: "main") }
        }
        .onChange(of: store.requestedGameID) { _, newValue in
            if newValue != nil { selection = .games }
        }
        .onChange(of: store.requestedToolboxTab) { _, newTab in
            if let newTab {
                toolboxTab = newTab
                selection = .toolbox
                store.requestedToolboxTab = nil
            }
        }
        .onChange(of: store.requestedOpenBookReader) { _, shouldOpen in
            if shouldOpen {
                selection = .reader
                store.requestedOpenBookReader = false
            }
        }
        .sheet(isPresented: $store.showsWelcome) { WelcomeView().environmentObject(store) }
        .sheet(isPresented: $store.showsWrapUp) { EndOfDayWrapUpView().environmentObject(store) }
        .overlay(alignment: .bottom) {
            if let feedback = store.feedback {
                HStack {
                    Text(feedback).font(.callout)
                    Button { store.feedback = nil } label: { Image(systemName: "xmark") }.buttonStyle(.plain).accessibilityLabel("关闭提示")
                }
                .padding(14).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding(.bottom, 18)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "heart.text.square.fill").font(.system(size: 27)).foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 1) { Text("Workmate").font(.system(size: 16, weight: .bold)); Text("全能办公伴侣 · V6").font(.caption).foregroundStyle(.secondary) }
            }.padding(.horizontal, 18).padding(.top, 26).padding(.bottom, 28)
            ForEach(AppPage.allCases) { page in
                Button { selection = page } label: {
                    HStack(spacing: 12) { Image(systemName: page.icon).frame(width: 18); Text(page.rawValue); Spacer() }
                        .font(.system(size: 13, weight: selection == page ? .semibold : .regular))
                        .foregroundStyle(selection == page ? Color.teal : Color.primary.opacity(0.72))
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(selection == page ? Color.teal.opacity(0.11) : .clear, in: RoundedRectangle(cornerRadius: 8))
                }.buttonStyle(.plain).padding(.horizontal, 10)
            }
            Spacer()
            HStack(spacing: 8) { Circle().fill(store.isPaused || store.skippedToday || store.remindersHeld ? .orange : .green).frame(width: 7, height: 7); Text(store.reminderStatus).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                .padding(.horizontal, 18).padding(.bottom, 20)
        }
        .frame(width: 210).background(Color(nsColor: .controlBackgroundColor))
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text(store.now.formatted(.dateTime.weekday(.wide).month(.wide).day())).font(.caption).foregroundStyle(.secondary)
                Text(selection.rawValue).font(.system(size: 28, weight: .bold, design: .rounded))
            }
            Spacer()
            Button { store.toggleCommandPalette() } label: {
                Label(store.shortcutPreset == .disabled ? "极速指令" : store.shortcutPreset.title, systemImage: "bolt.fill")
                    .font(.system(size: 12, weight: .medium)).padding(.horizontal, 12).padding(.vertical, 9)
            }.buttonStyle(.bordered).tint(.teal).help("打开极速命令面板")
            Button { store.setPaused(!store.isPaused) } label: {
                Label(store.isPaused ? "继续提醒" : "暂停提醒", systemImage: store.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 12, weight: .medium)).padding(.horizontal, 14).padding(.vertical, 9)
            }.buttonStyle(.bordered).tint(store.isPaused ? .teal : .secondary)
        }
    }
}

struct TodayDashboard: View {
    @EnvironmentObject private var store: WorkmateStore
    let onOpenWorldClock: () -> Void
    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if store.remindersHeld {
                HStack(spacing: 12) {
                    Image(systemName: "moon.zzz").foregroundStyle(.teal)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.reminderStatus).font(.headline)
                        Text("健康提醒暂缓，结束后按正常间隔继续，不补发堆积提醒。").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if store.quietSession.active(at: store.now) { Button("结束免打扰") { store.endQuiet() }.buttonStyle(.bordered) }
                }.padding(16).background(Color.teal.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }
            if let active = store.banner {
                HStack(spacing: 12) {
                    Image(systemName: active.symbol).foregroundStyle(active.tint)
                    Text("现在适合：\(active.shortLabel)").font(.system(size: 13, weight: .medium))
                    Spacer()
                    Button("完成") { store.complete(active) }.buttonStyle(.borderedProminent).tint(.teal)
                    Button("稍后") { store.snooze(active) }.buttonStyle(.bordered)
                }.padding(14).background(active.tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 11))
            }
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(greeting).font(.system(size: 25, weight: .semibold, design: .rounded))
                    Text(store.isPaused ? "休息一下也很好，准备好时再继续。" : "别忘了照顾自己，小小休息也很重要。").font(.system(size: 14)).foregroundStyle(.secondary)
                    if let next = store.nextReminder {
                        Label("下一次：\(next.kind.title)，\(next.date.formatted(date: .omitted, time: .shortened))", systemImage: next.kind.symbol)
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(Color.teal).padding(.top, 4)
                    }
                }
                Spacer()
                ZStack { Circle().fill(Color.teal.opacity(0.1)).frame(width: 88, height: 88); Image(systemName: "leaf.fill").font(.system(size: 37)).foregroundStyle(.teal) }
            }.padding(24).background(LinearGradient(colors: [Color.teal.opacity(0.12), Color.cyan.opacity(0.07)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 16))

            TodayMilestoneStrip(onOpenWorldClock: onOpenWorldClock)
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(ReminderKind.allCases) { kind in StatCard(kind: kind, count: store.schedule.completedToday[kind] ?? 0, goal: kind == .water ? store.settings.dailyWaterGoal : nil) }
            }
            DailyPrioritiesCard(compact: true)
            DeskUtilitiesStrip()
            TodayCalendarCard()
            CompactFocusCard()
            QuietControlsView()

            HStack { Text("今日的照顾").font(.system(size: 17, weight: .semibold)); Spacer(); Text("轻松一点，循序渐进").font(.caption).foregroundStyle(.secondary) }
            VStack(spacing: 0) {
                ForEach(ReminderKind.allCases) { kind in
                    HStack(spacing: 14) {
                        ZStack { RoundedRectangle(cornerRadius: 10).fill(kind.tint.opacity(0.12)).frame(width: 42, height: 42); Image(systemName: kind.symbol).foregroundStyle(kind.tint) }
                        VStack(alignment: .leading, spacing: 3) { Text(kind.title).font(.system(size: 14, weight: .semibold)); Text(kind.detail).font(.caption).foregroundStyle(.secondary) }
                        Spacer()
                        Button { store.complete(kind) } label: { Label("完成", systemImage: "checkmark").font(.caption.weight(.medium)) }.buttonStyle(.bordered).tint(.teal)
                        Button { store.snooze(kind) } label: { Image(systemName: "clock.arrow.circlepath") }.help("稍后 10 分钟").buttonStyle(.borderless)
                    }.padding(.vertical, 13)
                    if kind != ReminderKind.allCases.last { Divider() }
                }
            }.padding(.horizontal, 16).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))

            HStack {
                Label("今日活动完成 \(store.todayTotal) 次 · 连续办公 \(store.continuousActiveMinutes) 分钟", systemImage: "sparkles").font(.caption).foregroundStyle(.secondary)
                if store.canUndoActivity {
                    Button("撤销最近一次") { store.undoLastActivity() }.buttonStyle(.link).font(.caption)
                }
                Spacer()
                Button("今日收尾") { store.showsWrapUp = true }.buttonStyle(.link).font(.caption)
                if store.skippedToday {
                    Button("恢复今天的提醒") { store.resumeToday() }.buttonStyle(.link).font(.caption)
                } else {
                    Button("跳过今天") { store.skipToday() }.buttonStyle(.link).font(.caption)
                }
            }
        }
    }
    private var greeting: String { let hour = Calendar.current.component(.hour, from: store.now); return hour < 11 ? "早上好，先喝一杯水吧" : (hour < 14 ? "上午辛苦了，记得活动一下" : (hour < 18 ? "下午好，给眼睛一点休息" : "今天辛苦了，照顾好自己")) }
}

struct StatCard: View {
    let kind: ReminderKind; let count: Int; let goal: Int?
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack { Image(systemName: kind.symbol).foregroundStyle(kind.tint); Spacer(); Text(kind == .water ? "今日" : "完成").font(.caption2).foregroundStyle(.tertiary) }
            HStack(alignment: .firstTextBaseline, spacing: 4) { Text("\(count)").font(.system(size: 26, weight: .bold, design: .rounded)); Text(kind == .water ? "/ \(goal ?? 8) 杯" : "次").font(.caption).foregroundStyle(.secondary) }
            Text(kind.shortLabel).font(.caption).foregroundStyle(.secondary)
            if let goal { ProgressView(value: min(Double(count) / Double(max(goal, 1)), 1)).tint(kind.tint).scaleEffect(x: 1, y: 0.8, anchor: .center) }
        }.padding(15).frame(maxWidth: .infinity, alignment: .leading).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct ReminderPlanView: View {
    @EnvironmentObject private var store: WorkmateStore
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("按你的节奏提醒，不打断专注。").font(.subheadline).foregroundStyle(.secondary)
            ReminderPresetView()
            ForEach(ReminderKind.allCases) { kind in
                VStack(alignment: .leading, spacing: 12) {
                    HStack { Label(kind.title, systemImage: kind.symbol).font(.headline); Spacer(); Toggle("启用\(kind.title)提醒", isOn: enabledBinding(kind)).labelsHidden().toggleStyle(.switch) }
                    Text(kind.detail).font(.caption).foregroundStyle(.secondary)
                    HStack { Text("提醒间隔"); Spacer(); Picker("\(kind.title)提醒间隔", selection: intervalBinding(kind)) { ForEach([1, 20, 30, 45, 60, 90, 120, 180], id: \.self) { value in Text(value == 1 ? "1 分钟（快速体验）" : "\(value) 分钟").tag(value) } }.labelsHidden().frame(width: 175).disabled(!store.settings.isEnabled(kind)) }
                }.padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            }
            HStack { Text("每日喝水目标"); Spacer(); Stepper("\(store.settings.dailyWaterGoal) 杯", value: waterGoalBinding, in: 3...16).frame(width: 160) }.padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        }
    }
    private func enabledBinding(_ kind: ReminderKind) -> Binding<Bool> { Binding(get: { store.settings.enabled[kind] ?? true }, set: { value in store.updateSettings { $0.enabled[kind] = value } }) }
    private func intervalBinding(_ kind: ReminderKind) -> Binding<Int> { Binding(get: { store.settings.intervalMinutes[kind] ?? 60 }, set: { value in store.updateSettings { $0.intervalMinutes[kind] = value } }) }
    private var waterGoalBinding: Binding<Int> { Binding(get: { store.settings.dailyWaterGoal }, set: { value in store.updateSettings { $0.dailyWaterGoal = value } }) }
}

struct SettingsView: View {
    @EnvironmentObject private var store: WorkmateStore
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 14) {
                Text("外观与提醒方式").font(.headline)
                HStack {
                    Text("外观主题")
                    Spacer()
                    Picker("外观主题", selection: $store.appearance) {
                        ForEach(AppAppearance.allCases) { appearance in Text(appearance.title).tag(appearance) }
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 270)
                }
                Divider()
                Toggle("桌面悬浮提醒", isOn: $store.desktopRemindersEnabled)
                Text("在屏幕角落温柔提醒，不抢走键盘焦点。关闭主窗口后仍然有效。")
                    .font(.caption).foregroundStyle(.secondary)
                Toggle("提醒声音", isOn: $store.soundEnabled)
                HStack {
                    Button("体验桌面提醒") { store.testReminder() }.buttonStyle(.bordered)
                    Text("预览不会计入今日统计").font(.caption).foregroundStyle(.secondary)
                }
            }.padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            V5SettingsCard()
            V4SettingsCard()
            SmartPresenceSettingsCard()
            VStack(alignment: .leading, spacing: 12) {
                Toggle("仅工作日提醒", isOn: Binding(get: { store.settings.weekdaysOnly }, set: { v in store.updateSettings { $0.weekdaysOnly = v } }))
                Divider()
                Toggle("启用安静时段", isOn: Binding(get: { store.settings.quietHoursEnabled }, set: { v in store.updateSettings { $0.quietHoursEnabled = v } }))
                HStack { Text("安静时段"); Spacer(); DatePicker("开始", selection: minuteBinding(\.quietStartMinute), displayedComponents: .hourAndMinute).labelsHidden(); Text("至").foregroundStyle(.secondary); DatePicker("结束", selection: minuteBinding(\.quietEndMinute), displayedComponents: .hourAndMinute).labelsHidden() }.disabled(!store.settings.quietHoursEnabled)
            }.padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 10) {
                Label("系统通知", systemImage: "bell").font(.headline)
                HStack { Text("通知权限"); Spacer(); Text(store.notificationStatus).foregroundStyle(.secondary); Button("打开系统设置") { store.openSystemNotificationSettings() } }
                Text(store.notificationDetail).font(.caption).foregroundStyle(.secondary)
                if let error = store.notificationError {
                    Label(error, systemImage: "exclamationmark.circle").font(.caption).foregroundStyle(.orange).textSelection(.enabled)
                }
            }.padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 12) {
                Toggle("登录时启动 Workmate", isOn: Binding(get: { store.launchAtLogin }, set: { store.setLaunchAtLogin($0) }))
                Text(store.launchAtLoginDetail).font(.caption).foregroundStyle(.secondary)
                Divider()
                HStack {
                    Text("Workmate \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2") · 本地办公陪伴").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("重新查看使用引导") { store.showsWelcome = true }
                }
            }.padding(18).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            Label("设置与最近一年的习惯记录仅存储在这台 Mac，无需账号。", systemImage: "lock.shield")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    private func minuteBinding(_ keyPath: WritableKeyPath<ReminderSettings, Int>) -> Binding<Date> {
        Binding(get: { Calendar.current.startOfDay(for: store.now).addingTimeInterval(TimeInterval(store.settings[keyPath: keyPath] * 60)) }, set: { value in let parts = Calendar.current.dateComponents([.hour, .minute], from: value); store.updateSettings { $0[keyPath: keyPath] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0) } })
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var store: WorkmateStore
    @Environment(\.openWindow) private var openWindow
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack { Image(systemName: "heart.text.square.fill").foregroundStyle(.teal); Text("Workmate").font(.headline); Spacer(); Button { store.setPaused(!store.isPaused) } label: { Image(systemName: store.isPaused ? "play.fill" : "pause.fill") }.buttonStyle(.borderless).help(store.isPaused ? "继续提醒" : "暂停提醒") }
            Text(store.isPaused || store.skippedToday ? store.reminderStatus : "今日照顾自己 \(store.todayTotal) 次").font(.caption).foregroundStyle(.secondary)
            if store.focusSession.phase == .focusing || store.focusSession.phase == .paused {
                HStack {
                    Label(store.focusCountdown, systemImage: "timer").monospacedDigit()
                    Spacer()
                    Button(store.focusSession.phase == .focusing ? "暂停计时" : "继续计时") {
                        if store.focusSession.phase == .focusing { store.pauseFocus() } else { store.resumeFocus() }
                    }
                }
            } else {
                Button("开始 25 分钟专注") { store.startFocus(minutes: 25) }.buttonStyle(.bordered)
            }
            if store.quietSession.active(at: store.now) {
                HStack { Text(store.reminderStatus).font(.caption); Spacer(); Button("结束免打扰") { store.endQuiet() } }
            } else {
                Menu("开启会议免打扰") {
                    Button("30 分钟") { store.startQuiet(minutes: 30) }
                    Button("60 分钟") { store.startQuiet(minutes: 60) }
                    Button("90 分钟") { store.startQuiet(minutes: 90) }
                }
            }
            Divider()
            HStack {
                Button {
                    store.toggleAmbientPlayback()
                } label: {
                    Label(store.ambientPlaying ? "关白噪" : "白噪音", systemImage: store.ambientPlaying ? "speaker.wave.2.fill" : "speaker.slash")
                }.buttonStyle(.bordered).controlSize(.small)
                Button {
                    if store.keepAwake.manuallyActive { store.stopKeepAwake() } else { store.startKeepAwake(minutes: 60) }
                } label: {
                    Label(store.keepAwake.manuallyActive ? "关亮屏" : "防休眠", systemImage: "cup.and.saucer.fill")
                }.buttonStyle(.bordered).tint(store.keepAwake.manuallyActive ? .orange : .secondary).controlSize(.small)
                Button("暖光") { store.cycleWarmFilterPreset() }.buttonStyle(.bordered).tint(store.warmFilter.preset == .off ? .secondary : .orange).controlSize(.small)
                Button("贴图") { store.pinClipboardScreenshot() }.buttonStyle(.bordered).controlSize(.small).help("将剪贴板截图置顶钉在桌面")
                Button("指令") { store.toggleCommandPalette() }.buttonStyle(.bordered).controlSize(.small)
            }
            if let sample = store.pulseHistory.latest {
                HStack(spacing: 10) {
                    Label("CPU \(Int(sample.cpuPercent.rounded()))%", systemImage: "cpu").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    Label("内存 \(Int(sample.memoryPercent.rounded()))%", systemImage: "memorychip").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                    Spacer()
                    Text(String(format: "剩余 %.0fG", sample.diskFreeGB)).font(.caption2.monospacedDigit()).foregroundStyle(.tertiary)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("随手便签", systemImage: "note.text").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if !store.workspaceData.scratchpadDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button("存为便签") { store.saveDraftNote() }.buttonStyle(.link).font(.caption)
                    }
                }
                TextField("记一条电话、灵感或待办，回车存下…", text: Binding(
                    get: { store.workspaceData.scratchpadDraft },
                    set: { store.updateScratchpadDraft($0) }
                ))
                .textFieldStyle(.roundedBorder)
                .font(.caption)
                .onSubmit { store.saveDraftNote() }
            }
            Divider()
            ForEach(ReminderKind.allCases) { kind in
                HStack { Image(systemName: kind.symbol).foregroundStyle(kind.tint).frame(width: 20); Text(kind.shortLabel); Spacer(); Text("\(store.schedule.completedToday[kind] ?? 0) 次").foregroundStyle(.secondary); Button { store.complete(kind) } label: { Image(systemName: "plus.circle") }.buttonStyle(.borderless).help("记一次") }
            }
            Divider()
            HStack { Button("打开 Workmate") {
                openWindow(id: "main")
                NSApp.windows.first { $0.title == "Workmate" && !($0 is NSPanel) }?.deminiaturize(nil)
                NSApp.activate(ignoringOtherApps: true)
            }; Spacer(); Button("退出") { NSApplication.shared.terminate(nil) }.buttonStyle(.link) }
        }.padding(16)
    }
}

extension ReminderKind {
    var tint: Color { switch self { case .water: .blue; case .movement: .orange; case .eyes: .purple } }
    var shortLabel: String { switch self { case .water: "喝水"; case .movement: "走动与伸展"; case .eyes: "眼睛休息" } }
    var detail: String { switch self { case .water: "补充水分，保持清醒和舒适"; case .movement: "站起来走两步，舒展肩颈和身体"; case .eyes: "看看远处，让眼睛短暂放松" } }
    var notificationTitle: String { switch self { case .water: "喝口水吧"; case .movement: "起来活动一下"; case .eyes: "让眼睛休息片刻" } }
    var notificationBody: String { switch self { case .water: "给自己倒一杯水，慢慢补充能量。"; case .movement: "站起来走几步，顺便舒展肩颈。"; case .eyes: "看看窗外或远处，让眼睛放松一下。" } }
}

private extension ReminderSettings {
    static var workmateDefaults: ReminderSettings {
        ReminderSettings(
            enabled: [.water: true, .movement: true, .eyes: true],
            intervalMinutes: [.water: 60, .movement: 90, .eyes: 30],
            dailyWaterGoal: 8, weekdaysOnly: false, quietHoursEnabled: true, quietStartMinute: 21 * 60, quietEndMinute: 8 * 60
        )
    }
}
