import AppKit
import Carbon
import Foundation
import SwiftUI

public enum GlobalShortcutPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case optionSpace, cmdShiftK, ctrlOptionSpace, disabled
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .optionSpace: "⌥ + 空格"
        case .cmdShiftK: "⌘ + ⇧ + K"
        case .ctrlOptionSpace: "⌃ + ⌥ + 空格"
        case .disabled: "关闭全局快捷键"
        }
    }

    var keyCode: UInt32 {
        switch self {
        case .optionSpace, .ctrlOptionSpace: UInt32(kVK_Space)
        case .cmdShiftK: UInt32(kVK_ANSI_K)
        case .disabled: 0
        }
    }

    var modifiers: UInt32 {
        switch self {
        case .optionSpace: UInt32(optionKey)
        case .cmdShiftK: UInt32(cmdKey | shiftKey)
        case .ctrlOptionSpace: UInt32(controlKey | optionKey)
        case .disabled: 0
        }
    }
}

public enum PaletteAction: Equatable, Sendable {
    case completeReminder(ReminderKind)
    case startFocus(Int)
    case startQuiet(Int)
    case endQuiet
    case toggleAmbient
    case applyAmbientPreset(String)
    case openEyeBreakOverlay
    case openWrapUp
    case openMainWindow
    case addQuickNote(String)
    case addDailyTask(String)
    case copyClipboard(String)
    case openGame(String)
    case toggleKeepAwake
    case cycleWarmFilter
    case exportBackup
    case copySnippet(UUID)
    case pinClipboardImage
    case createStickyNote(String)
    case openToolbox
    case openBookReader
}

public struct PaletteItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    public let symbol: String
    public let keywords: String
    public let action: PaletteAction
}

/// Pure deterministic search & quick-syntax parser for the Command Palette.
public enum CommandPaletteEngine {
    public static func items(
        query: String,
        isAmbientPlaying: Bool,
        isQuietActive: Bool,
        isKeepAwakeActive: Bool = false,
        warmFilterTitle: String = "关闭",
        recentClipboard: [ClipboardEntry],
        snippets: [TextSnippet] = [],
        games: [(id: String, title: String, icon: String)]
    ) -> [PaletteItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var results: [PaletteItem] = []

        // Instant quick-capture prefixes: "记 ..." / "note ..." / "大事 ..." / "todo ..."
        for prefix in ["记：", "记:", "记 ", "note "] {
            if trimmed.lowercased().hasPrefix(prefix) {
                let body = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !body.isEmpty {
                    results.append(PaletteItem(
                        id: "quick-note-capture",
                        title: "存为随手便签：\(body)",
                        subtitle: "回车立即保存到本机便签",
                        symbol: "note.text.badge.plus",
                        keywords: "note 便签",
                        action: .addQuickNote(body)
                    ))
                }
            }
        }
        for prefix in ["大事：", "大事:", "大事 ", "todo "] {
            if trimmed.lowercased().hasPrefix(prefix) {
                let body = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !body.isEmpty {
                    results.append(PaletteItem(
                        id: "quick-task-capture",
                        title: "加入今日大事：\(body)",
                        subtitle: "回车添加并可绑定专注计时",
                        symbol: "checklist",
                        keywords: "todo 任务 大事",
                        action: .addDailyTask(body)
                    ))
                }
            }
        }
        for prefix in ["贴纸：", "贴纸:", "贴纸 ", "sticky "] {
            if trimmed.lowercased().hasPrefix(prefix) {
                let body = String(trimmed.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !body.isEmpty {
                    results.append(PaletteItem(
                        id: "quick-sticky-capture",
                        title: "新建桌面悬浮贴纸：\(body)",
                        subtitle: "回车立刻置顶钉在桌面",
                        symbol: "note.text",
                        keywords: "sticky 贴纸 便利贴 悬浮",
                        action: .createStickyNote(body)
                    ))
                }
            }
        }

        var base: [PaletteItem] = [
            PaletteItem(id: "water", title: "记录喝水 +1", subtitle: "记一次喝水并重置喝水倒计时", symbol: "drop.fill", keywords: "water 喝水 补水 heshui", action: .completeReminder(.water)),
            PaletteItem(id: "move", title: "记录活动伸展 +1", subtitle: "记一次起身活动", symbol: "figure.walk", keywords: "move 活动 走动 伸展 huodong", action: .completeReminder(.movement)),
            PaletteItem(id: "eyes", title: "开启 20 秒护眼柔光屏", subtitle: "柔和毛玻璃远眺 20 秒，可随时 Esc 跳过", symbol: "eye.fill", keywords: "eye 护眼 柔光屏 远眺 huyan", action: .openEyeBreakOverlay),
            PaletteItem(id: "focus-25", title: "开始 25 分钟专注", subtitle: "暂缓健康提醒并自动播放白噪音", symbol: "timer", keywords: "focus 专注 番茄 25 zhuanzhu", action: .startFocus(25)),
            PaletteItem(id: "focus-45", title: "开始 45 分钟深度专注", subtitle: "长时段沉浸专注", symbol: "timer", keywords: "focus 专注 45 深度", action: .startFocus(45)),
            PaletteItem(id: "ambient-toggle", title: isAmbientPlaying ? "关闭离线白噪音" : "播放离线白噪音", subtitle: "雨声、海浪、壁炉、咖啡馆离线混音", symbol: isAmbientPlaying ? "speaker.slash" : "speaker.wave.2.fill", keywords: "noise 白噪音 雨声 咖啡馆 音乐 bgm", action: .toggleAmbient),
            PaletteItem(id: "awake-toggle", title: isKeepAwakeActive ? "关闭防休眠亮屏" : "开启 1 小时防休眠亮屏", subtitle: "跑长任务、演示或阅读时阻止屏幕休眠", symbol: "cup.and.saucer.fill", keywords: "awake caffeine 防休眠 亮屏 常亮 changliang", action: .toggleKeepAwake),
            PaletteItem(id: "warm-cycle", title: "切换护眼暖光滤镜（当前：\(warmFilterTitle)）", subtitle: "关闭 → 微暖护眼 → 深夜暖光，点击穿透不挡操作", symbol: "sun.horizon.fill", keywords: "warm flux 暖光 护眼滤镜 色温 深夜 nuanguang", action: .cycleWarmFilter),
            PaletteItem(id: "quiet-60", title: isQuietActive ? "结束会议免打扰" : "开启 60 分钟会议免打扰", subtitle: isQuietActive ? "立即恢复正常健康提醒节奏" : "开会期间暂缓所有提醒", symbol: "moon.zzz.fill", keywords: "quiet 静音 会议 免打扰 kaihui", action: isQuietActive ? .endQuiet : .startQuiet(60)),
            PaletteItem(id: "pin-image", title: "把剪贴板截图钉到桌面（贴图）", subtitle: "类似 Snipaste，将刚截的图置顶悬浮在屏幕最上层", symbol: "pin.fill", keywords: "pin 贴图 截图 悬浮 snipaste tietu", action: .pinClipboardImage),
            PaletteItem(id: "toolbox", title: "打开效率百宝箱", subtitle: "快捷短语、悬浮贴纸、性能监控与世界时钟", symbol: "briefcase.fill", keywords: "toolbox 百宝箱 短语 性能 时钟 倒数日 snippet pulse clock", action: .openToolbox),
            PaletteItem(id: "book-reader", title: "打开在线读书室（续读《我看见的世界》）", subtitle: "微信读书网页版、本地微阅读、语音听书与 ⌘B 老板键", symbol: "book.pages.fill", keywords: "book read 读书 阅读 书城 微信读书 我看见的世界 李飞飞 听书 yuedu", action: .openBookReader),
            PaletteItem(id: "wrapup", title: "打开今日收尾 / 下班仪式", subtitle: "汇总今日专注、喝水与大事进度", symbol: "sunset.fill", keywords: "wrapup 下班 收尾 收工 xiaban", action: .openWrapUp),
            PaletteItem(id: "backup-export", title: "导出全量本地数据备份 (.json)", subtitle: "打包提醒、历史、便签、剪贴板与游戏进度", symbol: "externaldrive.badge.checkmark", keywords: "backup 备份 导出 迁移 json", action: .exportBackup),
            PaletteItem(id: "open-main", title: "打开 Workmate 主窗口", subtitle: "回到今日面板、便签、剪贴板或周报", symbol: "macwindow", keywords: "open 主窗口 home workmate", action: .openMainWindow)
        ]

        // Include dynamic text snippets (searchable by title, shortcut like /rb, or body)
        for snip in snippets {
            let tag = snip.shortcut.isEmpty ? snip.category.title : "\(snip.shortcut) · \(snip.category.title)"
            base.append(PaletteItem(
                id: "snip-\(snip.id.uuidString)",
                title: "短语：\(snip.title)",
                subtitle: "\(tag) · 回车渲染变量并复制",
                symbol: "text.badge.star",
                keywords: "snippet 短语 模板 \(snip.shortcut) \(snip.title) \(snip.body)",
                action: .copySnippet(snip.id)
            ))
        }

        // Include recent clipboard entries when searching or scrolling
        for entry in recentClipboard.prefix(5) {
            base.append(PaletteItem(
                id: "clip-\(entry.id.uuidString)",
                title: "复制剪贴板：\(String(entry.previewLine.prefix(46)))",
                subtitle: entry.pinned ? "已置顶常用片段" : (entry.sourceApp.map { "来自 \($0)" } ?? "最近复制"),
                symbol: entry.pinned ? "pin.fill" : "doc.on.clipboard",
                keywords: "clip 剪贴板 复制 \(entry.text)",
                action: .copyClipboard(entry.text)
            ))
        }

        // Include retro & popular games in search
        for g in games {
            base.append(PaletteItem(
                id: "game-\(g.id)",
                title: "打开小游戏：\(g.icon) \(g.title)",
                subtitle: "进入休闲小游戏大厅并启动",
                symbol: "gamecontroller.fill",
                keywords: "game 游戏 休息 \(g.id) \(g.title)",
                action: .openGame(g.id)
            ))
        }

        if trimmed.isEmpty {
            return Array(base.prefix(9))
        }

        let matched = base.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed) ||
            $0.subtitle.localizedCaseInsensitiveContains(trimmed) ||
            $0.keywords.localizedCaseInsensitiveContains(trimmed)
        }
        results.append(contentsOf: matched.prefix(8))

        // Always offer fallback quick-note capture when typing arbitrary text
        if results.isEmpty {
            results.append(PaletteItem(
                id: "fallback-note",
                title: "存为随手便签：\(trimmed)",
                subtitle: "按回车直接保存这条灵感",
                symbol: "note.text.badge.plus",
                keywords: "",
                action: .addQuickNote(trimmed)
            ))
            results.append(PaletteItem(
                id: "fallback-task",
                title: "加入今日大事：\(trimmed)",
                subtitle: "添加到今日重点清单",
                symbol: "checklist",
                keywords: "",
                action: .addDailyTask(trimmed)
            ))
        }
        return results
    }
}

/// Zero-permission system-wide hotkey using Carbon RegisterEventHotKey.
@MainActor
final class GlobalHotKeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var onTrigger: (() -> Void)?

    func register(_ preset: GlobalShortcutPreset, onTrigger: @escaping () -> Void) {
        unregister()
        self.onTrigger = onTrigger
        guard preset != .disabled else { return }

        var eventSpec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData else { return noErr }
                let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                Task { @MainActor in manager.onTrigger?() }
                return noErr
            },
            1,
            &eventSpec,
            selfPtr,
            &handlerRef
        )
        guard status == noErr else { return }

        let hotKeyID = EventHotKeyID(signature: OSType(0x574D_4B59), id: 1) // 'WMKY'
        RegisterEventHotKey(preset.keyCode, preset.modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
        if let handlerRef {
            RemoveEventHandler(handlerRef)
            self.handlerRef = nil
        }
    }
}
