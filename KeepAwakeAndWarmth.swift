import AppKit
import Foundation
import IOKit.pwr_mgt
import SwiftUI

public struct KeepAwakeState: Codable, Equatable, Sendable {
    public var manuallyActive: Bool = false
    public var until: Date?
    public var autoWithFocus: Bool = false

    public init(manuallyActive: Bool = false, until: Date? = nil, autoWithFocus: Bool = false) {
        self.manuallyActive = manuallyActive
        self.until = until
        self.autoWithFocus = autoWithFocus
    }

    public mutating func start(minutes: Int?, now: Date = Date()) {
        manuallyActive = true
        if let minutes {
            let clamped = min(max(minutes, 5), 12 * 60)
            until = now.addingTimeInterval(TimeInterval(clamped * 60))
        } else {
            until = nil
        }
    }

    public mutating func stop() {
        manuallyActive = false
        until = nil
    }

    @discardableResult
    public mutating func pruneIfExpired(at now: Date = Date()) -> Bool {
        guard manuallyActive, let until, now >= until else { return false }
        manuallyActive = false
        self.until = nil
        return true
    }

    public func isActive(at now: Date = Date(), focusActive: Bool = false) -> Bool {
        if autoWithFocus && focusActive { return true }
        guard manuallyActive else { return false }
        if let until { return now < until }
        return true
    }

    public func statusText(at now: Date = Date(), focusActive: Bool = false) -> String {
        if manuallyActive {
            if let until {
                let mins = max(1, Int(ceil(until.timeIntervalSince(now) / 60)))
                return "防休眠中 · 剩余 \(mins) 分钟"
            }
            return "防休眠中 · 手动保持亮屏"
        }
        if autoWithFocus && focusActive {
            return "专注期间自动保持亮屏"
        }
        return "跟随系统正常休眠"
    }
}

public enum WarmFilterPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case off, mild, deep, custom
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .off: "关闭"
        case .mild: "微暖护眼"
        case .deep: "深夜暖光"
        case .custom: "自定义"
        }
    }
}

public struct WarmFilterSettings: Codable, Equatable, Sendable {
    public var preset: WarmFilterPreset = .off
    public var customWarmth: Double = 0.28
    public var customDim: Double = 0.12
    public var autoNightEnabled: Bool = false
    public var nightStartMinute: Int = 20 * 60
    public var nightEndMinute: Int = 7 * 60

    public init() {}

    public func isInAutoNightWindow(at now: Date, calendar: Calendar = .current) -> Bool {
        guard autoNightEnabled else { return false }
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        let current = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        if nightStartMinute == nightEndMinute { return false }
        if nightStartMinute < nightEndMinute {
            return current >= nightStartMinute && current < nightEndMinute
        }
        return current >= nightStartMinute || current < nightEndMinute
    }

    public func effectiveIntensity(at now: Date = Date(), calendar: Calendar = .current) -> (warmth: Double, dim: Double) {
        let activePreset: WarmFilterPreset
        if preset != .off {
            activePreset = preset
        } else if isInAutoNightWindow(at: now, calendar: calendar) {
            activePreset = .mild
        } else {
            return (0, 0)
        }
        switch activePreset {
        case .off: return (0, 0)
        case .mild: return (0.18, 0.06)
        case .deep: return (0.36, 0.18)
        case .custom:
            let w = customWarmth.isFinite ? min(max(customWarmth, 0), 0.55) : 0.25
            let d = customDim.isFinite ? min(max(customDim, 0), 0.42) : 0.10
            return (w, d)
        }
    }
}

/// Native macOS IOKit power assertion manager (zero permissions required).
@MainActor
final class KeepAwakeController {
    private var assertionID: IOPMAssertionID = 0
    private var isHolding = false

    func sync(active: Bool) {
        if active && !isHolding {
            var id: IOPMAssertionID = 0
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Workmate 防休眠保持亮屏" as CFString,
                &id
            )
            if result == kIOReturnSuccess {
                assertionID = id
                isHolding = true
            }
        } else if !active && isHolding {
            release()
        }
    }

    func release() {
        guard isHolding else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        isHolding = false
    }
}

/// Click-through multi-display warm tint & gentle dimming overlay.
@MainActor
final class WarmFilterOverlayController {
    private var panels: [NSPanel] = []
    private var lastWarmth: Double = -1
    private var lastDim: Double = -1

    func sync(warmth: Double, dim: Double) {
        let active = warmth > 0.005 || dim > 0.005
        guard active else {
            dismiss()
            return
        }
        if abs(warmth - lastWarmth) < 0.005 && abs(dim - lastDim) < 0.005 && panels.count == NSScreen.screens.count {
            return
        }
        lastWarmth = warmth
        lastDim = dim

        let screens = NSScreen.screens
        if panels.count != screens.count {
            dismiss(resetCache: false)
            for screen in screens {
                let panel = NSPanel(
                    contentRect: screen.frame,
                    styleMask: [.borderless, .nonactivatingPanel],
                    backing: .buffered,
                    defer: false
                )
                panel.level = .statusBar
                panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
                panel.isOpaque = false
                panel.hasShadow = false
                panel.ignoresMouseEvents = true
                panel.hidesOnDeactivate = false
                panel.isReleasedWhenClosed = false
                panels.append(panel)
            }
        }

        // Warm amber blend + gentle dim overlay (never blocks clicks)
        let amberWeight = min(max(warmth, 0), 0.55)
        let dimWeight = min(max(dim, 0), 0.42)
        let totalAlpha = min(0.62, amberWeight * 0.52 + dimWeight * 0.65)
        let r = CGFloat(amberWeight > 0.01 ? 1.0 : 0.0)
        let g = CGFloat(amberWeight > 0.01 ? 0.58 * (1 - dimWeight * 0.4) : 0.0)
        let b = CGFloat(amberWeight > 0.01 ? 0.14 * (1 - dimWeight * 0.5) : 0.0)
        let tint = NSColor(calibratedRed: r, green: g, blue: b, alpha: CGFloat(totalAlpha))

        for (index, screen) in screens.enumerated() where index < panels.count {
            let panel = panels[index]
            panel.backgroundColor = tint
            panel.setFrame(screen.frame, display: true)
            panel.orderFrontRegardless()
        }
    }

    func dismiss(resetCache: Bool = true) {
        if resetCache {
            lastWarmth = -1
            lastDim = -1
        }
        for panel in panels { panel.orderOut(nil) }
        panels.removeAll()
    }
}
