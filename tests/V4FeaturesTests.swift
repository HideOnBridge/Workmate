import Foundation

@main struct V4FeaturesTests {
    static func main() {
        var passed = 0
        func check(_ condition: Bool, _ message: String) {
            guard condition else { fatalError("FAIL: \(message)") }
            passed += 1
        }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
            cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
        }

        // 1. ReminderPersona: 4 distinct voices across all kinds
        let waterTitles = Set(ReminderPersona.allCases.map { $0.notificationTitle(for: .water) })
        check(waterTitles.count == 4, "all 4 personas have distinct water titles")
        for persona in ReminderPersona.allCases {
            for kind in ReminderKind.allCases {
                check(!persona.notificationTitle(for: kind).isEmpty, "non-empty title")
                check(!persona.notificationBody(for: kind).isEmpty, "non-empty body")
            }
            check(persona.focusCompletedBody(minutes: 25, taskTitle: "写文档").contains("25"), "focus body includes minutes")
            check(!persona.eyeOverlayHeadline.isEmpty && !persona.wrapUpHeadline.isEmpty, "overlay and wrapup copy non-empty")
        }

        // 2. WeeklyReportSummary aggregation & score bounds
        var hist = ActivityHistory()
        let day1 = date(2026, 11, 22, 10, 0)
        let day2 = date(2026, 11, 23, 10, 0)
        for _ in 0..<8 { hist.record(.water, at: day1) }
        hist.record(.movement, at: day1)
        hist.recordFocus(minutes: 50, at: day1)
        hist.record(.water, at: day2)
        hist.record(.eyes, at: day2)
        hist.recordFocus(minutes: 25, at: day2)

        let report = WeeklyReportSummary.build(from: hist, dailyWaterGoal: 8, ending: day2, calendar: cal)
        check(report.totalFocusMinutes == 75 && report.totalFocusSessions == 2, "weekly focus totals")
        check(report.totalWater == 9 && report.waterGoalDays == 1, "weekly water & goal days")
        check(report.activeDays == 2 && report.bestFocusMinutes == 50, "active days & best focus day")
        check(report.rhythmScore >= 0 && report.rhythmScore <= 100 && report.rhythmScore > 0, "rhythm score valid")

        // 3. ClipboardStoreData: privacy concealed rejection, dedup, pinning, max limit
        var clip = ClipboardStoreData()
        check(!clip.ingest(text: "super-secret-password", sourceApp: "1Password", isConcealed: true, now: day2), "concealed password strictly rejected")
        check(!clip.ingest(text: "   \n  ", sourceApp: "Notes", isConcealed: false, now: day2), "whitespace rejected")
        check(clip.ingest(text: "hello@example.com", sourceApp: "Mail", isConcealed: false, now: day2), "normal text stored")
        let id1 = clip.entries[0].id
        check(clip.ingest(text: "second snippet", sourceApp: "Xcode", isConcealed: false, now: day2.addingTimeInterval(10)), "second stored")
        check(clip.ingest(text: "hello@example.com", sourceApp: "Safari", isConcealed: false, now: day2.addingTimeInterval(20)), "duplicate moves to top")
        check(clip.entries.count == 2 && clip.entries[0].id == id1, "dedup preserved id and bumped order")

        clip.togglePin(id1)
        clip.clearUnpinned()
        check(clip.entries.count == 1 && clip.entries[0].id == id1, "clearUnpinned preserves pinned snippets")
        check(clip.filtered(query: "example").count == 1 && clip.filtered(query: "missing").isEmpty, "clipboard search works")

        for i in 0..<50 {
            clip.ingest(text: "item-\(i)", sourceApp: nil, isConcealed: false, now: day2.addingTimeInterval(Double(30 + i)))
        }
        check(clip.entries.count == ClipboardStoreData.maxEntries, "caps at maxEntries")
        check(clip.entries.contains(where: { $0.id == id1 && $0.pinned }), "pinned entry survives cap eviction")

        if let encoded = try? JSONEncoder().encode(clip),
           let decoded = try? JSONDecoder().decode(ClipboardStoreData.self, from: encoded) {
            check(decoded == clip, "ClipboardStoreData Codable roundtrip")
        } else {
            fatalError("FAIL: ClipboardStoreData Codable failed")
        }

        // 4. CalendarAdvisor: active meeting, upcoming ordering, 5-min pre-meeting alert
        let meetings = [
            CalendarMeeting(id: "allday", title: "公司团建日", startDate: date(2026, 11, 23, 0, 0), endDate: date(2026, 11, 24, 0, 0), isAllDay: true),
            CalendarMeeting(id: "m1", title: "站会", startDate: date(2026, 11, 23, 10, 0), endDate: date(2026, 11, 23, 10, 30)),
            CalendarMeeting(id: "m2", title: "架构评审", startDate: date(2026, 11, 23, 14, 0), endDate: date(2026, 11, 23, 15, 0)),
            CalendarMeeting(id: "m3", title: "客户对齐", startDate: date(2026, 11, 23, 16, 0), endDate: date(2026, 11, 23, 16, 30))
        ]
        check(CalendarAdvisor.activeMeeting(in: meetings, at: date(2026, 11, 23, 10, 15))?.id == "m1", "detects active non-all-day meeting")
        check(CalendarAdvisor.activeMeeting(in: meetings, at: date(2026, 11, 23, 11, 0)) == nil, "ignores all-day event as active meeting")
        check(CalendarAdvisor.upcomingMeetings(in: meetings, at: date(2026, 11, 23, 10, 15), limit: 2).map(\.id) == ["m2", "m3"], "lists upcoming meetings in order")

        let pre = CalendarAdvisor.preMeetingAlert(in: meetings, at: date(2026, 11, 23, 13, 56), alertedIDs: [])
        check(pre?.id == "m2", "triggers 5-min pre-meeting nudge")
        check(CalendarAdvisor.preMeetingAlert(in: meetings, at: date(2026, 11, 23, 13, 56), alertedIDs: ["m2"]) == nil, "does not duplicate pre-meeting nudge")

        // 5. CommandPaletteEngine: prefixes, fuzzy matching, games & clipboard
        let noteItems = CommandPaletteEngine.items(query: "记 下午三点回电", isAmbientPlaying: false, isQuietActive: false, recentClipboard: [], games: [])
        check(noteItems.first?.action == .addQuickNote("下午三点回电"), "quick note prefix parsed")

        let taskItems = CommandPaletteEngine.items(query: "大事 完成发布", isAmbientPlaying: false, isQuietActive: false, recentClipboard: [], games: [])
        check(taskItems.first?.action == .addDailyTask("完成发布"), "quick task prefix parsed")

        let gameItems = CommandPaletteEngine.items(query: "魂斗罗", isAmbientPlaying: false, isQuietActive: false, recentClipboard: [], games: [("contra", "魂斗罗 · 铁血突击", "🔫")])
        check(gameItems.first?.action == .openGame("contra"), "fuzzy matches arcade game")

        let clipItems = CommandPaletteEngine.items(query: "example", isAmbientPlaying: false, isQuietActive: false, recentClipboard: clip.entries, games: [])
        check(clipItems.contains(where: { $0.action == .copyClipboard("hello@example.com") }), "matches recent clipboard snippet")

        print("V4FeaturesTests: \(passed) passed")
    }
}
