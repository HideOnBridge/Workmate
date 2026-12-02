import AppKit
import CoreAudio
import CoreGraphics
import Foundation

public struct SmartPresenceSettings: Codable, Equatable, Sendable {
    public var idleResetEnabled: Bool = true
    public var idleResetMinutes: Int = 5
    public var autoQuietFullscreen: Bool = true
    public var autoQuietMicrophone: Bool = true
    public var eyeBreakOverlayEnabled: Bool = true
    public var endOfDayEnabled: Bool = true
    public var endOfDayMinute: Int = 18 * 60 + 30

    public init() {}
}

public enum AutoQuietReason: String, Equatable, Sendable {
    case fullscreen = "检测到全屏演示或视频，已自动静默"
    case microphone = "检测到麦克风正在使用（可能正在开会），已自动静默"
}

public struct SmartPresenceOutcome: Equatable, Sendable {
    public var isIdleAway: Bool = false
    public var returnedFromBreak: Bool = false
    public var continuousActiveSeconds: TimeInterval = 0
    public var autoQuietReason: AutoQuietReason?
    public var triggerEndOfDay: Bool = false
}

/// Pure, deterministic state machine for idle-reset, meeting/fullscreen auto-quiet,
/// and end-of-day wrap-up detection.
public struct SmartPresenceTracker: Sendable {
    public private(set) var isCurrentlyAway = false
    public private(set) var continuousActiveSeconds: TimeInterval = 0
    public private(set) var lastEvaluation: Date?
    public private(set) var lastWrapUpDay: String?

    public init(lastWrapUpDay: String? = nil) {
        self.lastWrapUpDay = lastWrapUpDay
    }

    public mutating func markWrapUpShown(on date: Date, calendar: Calendar = .current) {
        lastWrapUpDay = Self.dayKey(for: date, calendar: calendar)
    }

    public mutating func resetActiveStretch() {
        continuousActiveSeconds = 0
    }

    public mutating func evaluate(
        settings: SmartPresenceSettings,
        idleSeconds: TimeInterval,
        isFullscreenApp: Bool,
        isMicrophoneInUse: Bool,
        now: Date,
        calendar: Calendar = .current
    ) -> SmartPresenceOutcome {
        let delta: TimeInterval
        if let last = lastEvaluation {
            let raw = now.timeIntervalSince(last)
            delta = (raw > 0 && raw < 300) ? raw : 0
        } else {
            delta = 0
        }
        lastEvaluation = now

        let threshold = TimeInterval(max(1, settings.idleResetMinutes) * 60)
        var outcome = SmartPresenceOutcome()

        if settings.idleResetEnabled && idleSeconds >= threshold {
            isCurrentlyAway = true
            continuousActiveSeconds = 0
            outcome.isIdleAway = true
        } else {
            if isCurrentlyAway {
                isCurrentlyAway = false
                continuousActiveSeconds = 0
                outcome.returnedFromBreak = true
            } else if idleSeconds < 45 {
                continuousActiveSeconds += delta
            }
        }
        outcome.continuousActiveSeconds = continuousActiveSeconds

        if settings.autoQuietMicrophone && isMicrophoneInUse {
            outcome.autoQuietReason = .microphone
        } else if settings.autoQuietFullscreen && isFullscreenApp {
            outcome.autoQuietReason = .fullscreen
        }

        if settings.endOfDayEnabled && !outcome.isIdleAway && outcome.autoQuietReason == nil {
            let todayKey = Self.dayKey(for: now, calendar: calendar)
            let parts = calendar.dateComponents([.hour, .minute], from: now)
            let currentMinute = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            if lastWrapUpDay != todayKey && currentMinute >= settings.endOfDayMinute && currentMinute <= settings.endOfDayMinute + 120 {
                lastWrapUpDay = todayKey
                outcome.triggerEndOfDay = true
            }
        }

        return outcome
    }

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// Hardware/OS read-only sensors requiring zero microphone or screen-recording permissions.
@MainActor
enum SystemPresenceProbe {
    static func idleSeconds() -> TimeInterval {
        let raw = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .null)
        return raw.isFinite && raw >= 0 ? raw : 0
    }

    static func isAnotherAppFullscreen() -> Bool {
        guard let front = NSWorkspace.shared.frontmostApplication else { return false }
        let ownPID = ProcessInfo.processInfo.processIdentifier
        guard front.processIdentifier != ownPID else { return false }
        if front.bundleIdentifier == "com.apple.finder" { return false }
        guard let infoList = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        let screens = NSScreen.screens.map(\.frame)
        guard !screens.isEmpty else { return false }
        for window in infoList {
            guard let pid = window[kCGWindowOwnerPID as String] as? pid_t, pid == front.processIdentifier,
                  let layer = window[kCGWindowLayer as String] as? Int, layer == 0,
                  let boundsDict = window[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            for screen in screens {
                if bounds.width >= screen.width - 2 && bounds.height >= screen.height - 2 {
                    return true
                }
            }
        }
        return false
    }

    static func isAnyMicrophoneActive() -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize) == noErr,
              dataSize > 0 else { return false }
        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var devices = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &dataSize, &devices) == noErr else {
            return false
        }
        for device in devices {
            // Check if device has any input streams
            var streamAddress = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyStreams,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: kAudioObjectPropertyElementMain
            )
            var streamSize: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(device, &streamAddress, 0, nil, &streamSize) == noErr,
                  streamSize > 0 else { continue }
            var runningAddress = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            var isRunning: UInt32 = 0
            var runningSize = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(device, &runningAddress, 0, nil, &runningSize, &isRunning) == noErr,
               isRunning != 0 {
                return true
            }
        }
        return false
    }
}
