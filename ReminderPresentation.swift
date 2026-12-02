import AppKit
import SwiftUI
import UserNotifications

enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self { case .system: "跟随系统"; case .light: "浅色"; case .dark: "深色" }
    }
    var colorScheme: ColorScheme? {
        switch self { case .system: nil; case .light: .light; case .dark: .dark }
    }
    var nativeAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

/// A single worker owns notification-center writes. Edits received during an await are
/// reconciled on its next pass, so an older request cannot overwrite the latest plan.
@MainActor
final class SystemNotificationScheduler {
    private struct Item {
        let kind: ReminderKind
        let date: Date
        var identifier: String { "workmate-\(kind.rawValue)-\(Int(date.timeIntervalSince1970 * 1000))" }
    }
    private let center: UNUserNotificationCenter
    private let onError: (String?) -> Void
    private var desired: [Item] = []
    private var retainedOccurrences: [ReminderKind: Date] = [:]
    private var sound = true
    private var persona: ReminderPersona = .gentle
    private var revision = 0
    private var worker: Task<Void, Never>?

    init(center: UNUserNotificationCenter, onError: @escaping (String?) -> Void) {
        self.center = center
        self.onError = onError
    }

    func replace(_ reminders: [(kind: ReminderKind, date: Date)], sound: Bool, persona: ReminderPersona = .gentle, retaining occurrences: [ReminderKind: Date] = [:]) {
        desired = reminders.map { Item(kind: $0.kind, date: $0.date) }
        retainedOccurrences = occurrences
        self.sound = sound
        self.persona = persona
        revision += 1
        guard worker == nil else { return }
        worker = Task { await reconcile() }
    }

    private func reconcile() async {
        while true {
            let version = revision
            let items = desired
            let soundEnabled = sound
            let currentPersona = persona
            let retained = retainedOccurrences
            let pending = await center.pendingNotificationRequests()
            guard version == revision else { continue }
            let wanted = Set(items.map(\.identifier))
            let obsolete = pending.filter { request in
                guard request.identifier.hasPrefix("workmate-"), !wanted.contains(request.identifier) else { return false }
                // Let notificationd finish presenting the occurrence the local timer just
                // consumed. Complete, snooze, pause and skip remove this retention token.
                if let raw = request.content.userInfo["kind"] as? String,
                   let kind = ReminderKind(rawValue: raw),
                   let fireDate = request.content.userInfo["fireDate"] as? NSNumber,
                   let occurrence = retained[kind],
                   abs(occurrence.timeIntervalSince1970 - fireDate.doubleValue) < 1,
                   occurrence.timeIntervalSinceNow > -30 { return false }
                return true
            }
            center.removePendingNotificationRequests(withIdentifiers: obsolete.map(\.identifier))
            var errorMessage: String?
            for item in items {
                guard version == revision else { break }
                if pending.contains(where: {
                    $0.identifier == item.identifier && ($0.content.sound != nil) == soundEnabled
                }) { continue }
                // The desktop timer handles an already-due occurrence. Do not enqueue
                // another immediate notification when the app catches up after sleep.
                let interval = item.date.timeIntervalSinceNow
                guard interval > 0 else { continue }
                let content = UNMutableNotificationContent()
                content.title = currentPersona.notificationTitle(for: item.kind)
                content.body = currentPersona.notificationBody(for: item.kind)
                content.sound = soundEnabled ? .default : nil
                content.categoryIdentifier = NotificationBridge.category
                content.userInfo = ["kind": item.kind.rawValue, "fireDate": item.date.timeIntervalSince1970]
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false)
                do {
                    try await center.add(UNNotificationRequest(identifier: item.identifier, content: content, trigger: trigger))
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
            guard version == revision else { continue }
            onError(errorMessage)
            worker = nil
            return
        }
    }
}

private final class ReminderPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// A nonactivating panel stays visible over other apps without taking keyboard focus.
@MainActor
final class ReminderPanelController {
    private var panel: ReminderPanel?

    func show(store: WorkmateStore) {
        let panel: ReminderPanel
        if let existing = self.panel {
            panel = existing
        } else {
            panel = ReminderPanel(
                contentRect: .zero,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.title = "Workmate 桌面提醒"
            panel.isReleasedWhenClosed = false
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.hidesOnDeactivate = false
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.isMovableByWindowBackground = true
            panel.animationBehavior = .utilityWindow
            self.panel = panel
        }
        let content = NSHostingView(rootView: DesktopReminderView(store: store))
        let height = content.fittingSize.height
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        panel.contentView = content
        panel.setFrame(NSRect(x: visible.maxX - 380, y: visible.maxY - height - 20, width: 360, height: height), display: true)
        panel.orderFrontRegardless()
    }

    func dismiss() { panel?.orderOut(nil) }
}

private struct DesktopReminderView: View {
    @ObservedObject var store: WorkmateStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Workmate", systemImage: "leaf.fill").font(.system(size: 13, weight: .semibold)).foregroundStyle(.teal)
                Spacer()
                Button { store.dismissDesktopReminders() } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).frame(width: 22, height: 22)
                }.buttonStyle(.plain).foregroundStyle(.secondary).help("关闭本次提醒")
                    .accessibilityLabel("关闭本次提醒")
            }
            if store.focusSession.phase == .finished {
                VStack(alignment: .leading, spacing: 8) {
                    Text("这段专注完成了").font(.system(size: 20, weight: .semibold))
                    Text("完成 \(store.focusSession.plannedSeconds / 60) 分钟专注。看看远处，或站起来舒展一下。")
                        .font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    Button("我知道了") { store.finishFocusRest() }
                        .buttonStyle(.borderedProminent).tint(.teal)
                    Button("休息 10 分钟后再提醒") { store.snoozeFocusRest() }
                        .buttonStyle(.bordered)
                }.controlSize(.large)
            } else if store.isTestingReminder {
                VStack(alignment: .leading, spacing: 8) {
                    Text("该照顾一下自己了").font(.system(size: 20, weight: .semibold))
                    Text("这是测试提醒。正式提醒也会出现在这里，工作时不用打开主窗口。")
                        .font(.system(size: 13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Button("我看到了") { store.dismissDesktopReminders() }
                    .buttonStyle(.borderedProminent).tint(.teal).controlSize(.large)
            } else {
                ForEach(store.activeReminders) { kind in
                    VStack(alignment: .leading, spacing: 10) {
                        Label(store.persona.notificationTitle(for: kind), systemImage: kind.symbol)
                            .font(.system(size: 19, weight: .semibold)).foregroundStyle(kind.tint)
                        Text(store.persona.notificationBody(for: kind)).font(.system(size: 13)).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 10) {
                            Button("完成") { store.complete(kind) }.buttonStyle(.borderedProminent).tint(.teal)
                            Button("稍后 10 分钟") { store.snooze(kind) }.buttonStyle(.bordered)
                        }.controlSize(.large)
                    }
                    if kind != store.activeReminders.last { Divider() }
                }
            }
        }
        .padding(20)
        .frame(width: 360, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.primary.opacity(0.1)))
        .preferredColorScheme(store.appearance.colorScheme)
    }
}
