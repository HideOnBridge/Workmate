import Foundation

@main struct V3FeaturesTests {
    static func main() {
        var passed = 0
        func check(_ condition: Bool, _ message: String) {
            guard condition else { fatalError("FAIL: \(message)") }
            passed += 1
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, _ s: Int = 0) -> Date {
            cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s))!
        }

        // 1. SmartPresenceTracker: active accumulation, away detection, return-from-break reset
        var settings = SmartPresenceSettings()
        settings.idleResetMinutes = 5
        settings.endOfDayMinute = 18 * 60 + 30
        var tracker = SmartPresenceTracker()

        let t0 = date(2026, 11, 23, 10, 0, 0)
        let o0 = tracker.evaluate(settings: settings, idleSeconds: 0, isFullscreenApp: false, isMicrophoneInUse: false, now: t0, calendar: cal)
        check(!o0.isIdleAway && !o0.returnedFromBreak && o0.autoQuietReason == nil, "initial active")

        let t1 = date(2026, 11, 23, 10, 2, 0)
        let o1 = tracker.evaluate(settings: settings, idleSeconds: 5, isFullscreenApp: false, isMicrophoneInUse: false, now: t1, calendar: cal)
        check(abs(o1.continuousActiveSeconds - 120) < 0.01, "tracks continuous active seconds")

        // Idle >= 5 min marks away and zeroes continuous stretch
        let t2 = date(2026, 11, 23, 10, 8, 0)
        let o2 = tracker.evaluate(settings: settings, idleSeconds: 305, isFullscreenApp: false, isMicrophoneInUse: false, now: t2, calendar: cal)
        check(o2.isIdleAway && o2.continuousActiveSeconds == 0, "idle away detected")

        // User returns -> single returnedFromBreak pulse
        let t3 = date(2026, 11, 23, 10, 8, 5)
        let o3 = tracker.evaluate(settings: settings, idleSeconds: 1, isFullscreenApp: false, isMicrophoneInUse: false, now: t3, calendar: cal)
        check(!o3.isIdleAway && o3.returnedFromBreak, "return from break fires once")

        let t4 = date(2026, 11, 23, 10, 8, 10)
        let o4 = tracker.evaluate(settings: settings, idleSeconds: 1, isFullscreenApp: false, isMicrophoneInUse: false, now: t4, calendar: cal)
        check(!o4.returnedFromBreak, "return from break does not repeat")

        // 2. Auto-quiet priority: microphone beats fullscreen, respects toggles
        let oMic = tracker.evaluate(settings: settings, idleSeconds: 0, isFullscreenApp: true, isMicrophoneInUse: true, now: date(2026, 11, 23, 11, 0), calendar: cal)
        check(oMic.autoQuietReason == .microphone, "microphone auto-quiet takes priority")

        let oFull = tracker.evaluate(settings: settings, idleSeconds: 0, isFullscreenApp: true, isMicrophoneInUse: false, now: date(2026, 11, 23, 11, 1), calendar: cal)
        check(oFull.autoQuietReason == .fullscreen, "fullscreen auto-quiet detected")

        var disabledQuiet = settings
        disabledQuiet.autoQuietFullscreen = false
        disabledQuiet.autoQuietMicrophone = false
        let oNone = tracker.evaluate(settings: disabledQuiet, idleSeconds: 0, isFullscreenApp: true, isMicrophoneInUse: true, now: date(2026, 11, 23, 11, 2), calendar: cal)
        check(oNone.autoQuietReason == nil, "auto-quiet toggles respected")

        // 3. End-of-day wrap-up triggers once per day and suppresses during meeting
        let oMeetingEod = tracker.evaluate(settings: settings, idleSeconds: 0, isFullscreenApp: false, isMicrophoneInUse: true, now: date(2026, 11, 23, 18, 35), calendar: cal)
        check(!oMeetingEod.triggerEndOfDay, "end-of-day suppressed during meeting")

        let oEod1 = tracker.evaluate(settings: settings, idleSeconds: 0, isFullscreenApp: false, isMicrophoneInUse: false, now: date(2026, 11, 23, 18, 36), calendar: cal)
        check(oEod1.triggerEndOfDay, "end-of-day triggers after meeting")

        let oEod2 = tracker.evaluate(settings: settings, idleSeconds: 0, isFullscreenApp: false, isMicrophoneInUse: false, now: date(2026, 11, 23, 18, 40), calendar: cal)
        check(!oEod2.triggerEndOfDay, "end-of-day only triggers once per day")

        let oNextDay = tracker.evaluate(settings: settings, idleSeconds: 0, isFullscreenApp: false, isMicrophoneInUse: false, now: date(2026, 11, 24, 18, 31), calendar: cal)
        check(oNextDay.triggerEndOfDay, "end-of-day triggers again next day")

        // 4. ReminderSchedule.resetDeadline does not fabricate completions
        var sched = ReminderSchedule(settings: ReminderSettings(intervalMinutes: [.water: 60, .movement: 60, .eyes: 30]), now: t0, calendar: cal)
        let moveBefore = sched.deadlines[.movement]!
        sched.resetDeadline(for: .movement, now: date(2026, 11, 23, 10, 45))
        check(sched.deadlines[.movement]! > moveBefore, "resetDeadline pushes deadline forward")
        check(sched.completedToday[.movement] == 0, "resetDeadline does not fake completion")

        // 5. AmbientMixerState validation & presets
        var mixer = AmbientMixerState(levels: [:], masterVolume: 1.5, autoPlayWithFocus: true)
        check(mixer.masterVolume == 1.0 && !mixer.hasActiveChannel, "clamps master volume and empty channels")
        mixer.setLevel(Double.nan, for: .rain)
        check(mixer.level(for: .rain) == 0, "NaN sanitized to 0")
        mixer.apply(preset: AmbientPreset.all[0])
        check(mixer.hasActiveChannel && mixer.level(for: .rain) > 0.5, "preset activates channels")
        if let encoded = try? JSONEncoder().encode(mixer),
           let decoded = try? JSONDecoder().decode(AmbientMixerState.self, from: encoded) {
            check(decoded == mixer, "AmbientMixerState Codable roundtrip")
        } else {
            fatalError("FAIL: AmbientMixerState Codable failed")
        }

        // 6. WorkspaceToolsData: daily priorities, focus attribution, carry-over, quick notes
        var ws = WorkspaceToolsData()
        let day1 = date(2026, 11, 22, 10, 0)
        let day2 = date(2026, 11, 23, 10, 0)
        let taskA = ws.addTask("完成 V3 设计", on: day1, calendar: cal)!
        let taskB = ws.addTask("整理周报", on: day1, calendar: cal)!
        check(ws.activeTask(on: day1, calendar: cal)?.id == taskA.id, "first task auto-selected")
        let focusedTitle = ws.recordFocusOnActiveTask(minutes: 25, on: day1, calendar: cal)
        check(focusedTitle == "完成 V3 设计", "focus recorded on active task")
        check(ws.todayTasks(on: day1, calendar: cal).first(where: { $0.id == taskA.id })?.focusMinutes == 25, "task focus minutes accumulated")
        ws.toggleTask(taskA.id, on: day1, calendar: cal)
        check(ws.activeTask(on: day1, calendar: cal)?.id == taskB.id, "completing active task advances to next unfinished")

        check(ws.unfinishedPreviousTasks(before: day2, calendar: cal).count == 1, "detects yesterday unfinished")
        let moved = ws.carryOverUnfinished(to: day2, calendar: cal)
        check(moved == 1 && ws.todayTasks(on: day2, calendar: cal).count == 1, "carries over unfinished task to today")

        ws.scratchpadDraft = "  客户电话 400-800-1234  "
        let n1 = ws.saveDraftAsNote(at: day2)!
        check(ws.scratchpadDraft.isEmpty && n1.text == "客户电话 400-800-1234", "saves trimmed draft and clears")
        ws.scratchpadDraft = "第二条便签"
        let n2 = ws.saveDraftAsNote(at: day2.addingTimeInterval(60))!
        check(ws.notes.first?.id == n2.id, "newest note first")
        ws.togglePin(n1.id)
        check(ws.notes.first?.id == n1.id, "pinned note moves to top")

        if let encoded = try? JSONEncoder().encode(ws),
           let decoded = try? JSONDecoder().decode(WorkspaceToolsData.self, from: encoded) {
            check(decoded == ws, "WorkspaceToolsData Codable roundtrip")
        } else {
            fatalError("FAIL: WorkspaceToolsData Codable failed")
        }

        print("V3FeaturesTests: \(passed) passed")
    }
}
