import Foundation

@main struct V6FeaturesTests {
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

        // 1. SnippetRenderer: dynamic variable expansion & shortcut normalization
        let t0 = date(2026, 11, 25, 15, 45) // Wednesday (星期三)
        let rendered = SnippetRenderer.render(
            "日报 {{date}} {{time}} {{weekday}} ({{year}}) -> {{clipboard}} [{{datetime}}]",
            now: t0,
            calendar: cal,
            clipboard: "PR #42"
        )
        check(rendered == "日报 2026-11-25 15:45 星期三 (2026) -> PR #42 [2026-11-25 15:45]", "renders all template variables accurately")
        check(SnippetRenderer.normalizeShortcut("rb") == "/rb", "prepends leading slash to shortcut")
        check(SnippetRenderer.normalizeShortcut(" /fp ") == "/fp", "trims existing slash shortcut")
        check(SnippetRenderer.normalizeShortcut("   ") == "", "empty shortcut stays empty")

        // 2. SnippetsStoreData: defaults, CRUD, pin sorting, usage count, category filter
        var snippets = SnippetsStoreData()
        check(snippets.snippets.count == 5, "ships with 5 starter templates")
        check(snippets.add(title: "   ", shortcut: "/x", body: "body", category: .dev) == nil, "rejects blank title")
        let added = snippets.add(title: "公司抬头", shortcut: "fp", body: "XX 科技有限公司", category: .personal, now: t0)
        check(added != nil && added?.shortcut == "/fp", "adds snippet with normalized shortcut")
        snippets.markUsed(added!.id, now: t0)
        snippets.markUsed(added!.id, now: t0)
        snippets.togglePin(added!.id)
        let personalList = snippets.filtered(query: "", category: .personal)
        check(personalList.first?.id == added!.id && personalList.first?.usageCount == 2 && personalList.first?.pinned == true, "pinned & used snippet sorts first in category")
        check(snippets.filtered(query: "/fp").first?.id == added!.id, "finds snippet by shortcut query")
        var edited = added!
        edited.body = "新抬头信息"
        snippets.update(edited, now: t0)
        check(snippets.snippets.first(where: { $0.id == added!.id })?.body == "新抬头信息", "updates snippet body")
        snippets.delete(added!.id)
        check(snippets.filtered(query: "/fp").isEmpty, "deletes snippet cleanly")

        // 3. StickyPinsStoreData: add, auto-title, opacity clamp, floating toggle, Codable
        var pins = StickyPinsStoreData()
        check(pins.add(title: "", body: "  ") == nil, "rejects completely empty sticky note")
        let p1 = pins.add(title: "", body: "核对生产发布清单\n1. 备份数据库", color: .mint, now: t0)
        check(p1 != nil && p1?.title == "核对生产发布清单" && p1?.isFloating == true, "auto-derives sticky title from first line")
        var modifiedPin = p1!
        modifiedPin.opacity = 0.1
        pins.update(modifiedPin, now: t0)
        check(pins.items[0].opacity >= 0.45, "clamps minimum sticky opacity safely")
        pins.setFloating(p1!.id, floating: false)
        check(!pins.items[0].isFloating, "toggles floating visibility")
        let encodedPins = try! JSONEncoder().encode(pins)
        let decodedPins = try! JSONDecoder().decode(StickyPinsStoreData.self, from: encodedPins)
        check(decodedPins == pins, "sticky pins Codable roundtrip")

        // 4. SystemPulseHistory: ring buffer, peakCPU, health alerts, compact menubar label
        var pulse = SystemPulseHistory()
        for i in 1...75 {
            pulse.append(SystemPulseSample(
                timestamp: t0.addingTimeInterval(Double(i)),
                cpuPercent: Double(i % 65),
                memoryUsedGB: 10.0,
                memoryTotalGB: 16.0,
                memoryPercent: 62.5,
                batteryPercent: 85,
                isCharging: true,
                diskFreeGB: 120.0,
                diskTotalGB: 500.0
            ))
        }
        check(pulse.samples.count == SystemPulseHistory.maxSamples, "caps rolling history at 60 samples")
        check(pulse.peakCPU == 64.0, "tracks peak CPU across window")
        let pulseSettings = SystemPulseSettings(showInMenuBar: true, lowDiskWarningGB: 20.0, highMemoryWarningPercent: 85.0)
        check(pulse.healthAlert(settings: pulseSettings) == nil, "no alert when disk & memory healthy")
        pulse.append(SystemPulseSample(cpuPercent: 25, memoryUsedGB: 14.5, memoryTotalGB: 16, memoryPercent: 90.6, diskFreeGB: 80, diskTotalGB: 500))
        check(pulse.healthAlert(settings: pulseSettings)?.contains("内存") == true, "warns on high memory pressure")
        pulse.append(SystemPulseSample(cpuPercent: 25, memoryUsedGB: 8, memoryTotalGB: 16, memoryPercent: 50, diskFreeGB: 9.5, diskTotalGB: 500))
        check(pulse.healthAlert(settings: pulseSettings)?.contains("磁盘") == true, "warns on low disk space")
        check(pulse.latest?.compactMenuBarLabel == "CPU 25% · MEM 50%", "formats compact menu bar pulse label")

        // 5. WorldClockEngine & MilestoneCountdown: timezone math, phases, invite text, recurring dates
        let shanghaiTZ = TimeZone(identifier: "Asia/Shanghai")!
        let snaps = WorldClockEngine.snapshots(
            cities: [
                WorldCity(name: "东京", region: "日本", timeZoneID: "Asia/Tokyo"),
                WorldCity(name: "伦敦", region: "英国", timeZoneID: "Europe/London"),
                WorldCity(name: "旧金山", region: "美西", timeZoneID: "America/Los_Angeles"),
            ],
            referenceDate: t0, // 2026-11-25 15:45 +08:00
            offsetMinutes: 0,
            localTimeZone: shanghaiTZ
        )
        check(snaps.count == 3, "computes all 3 cities")
        check(snaps[0].localTimeText == "16:45" && snaps[0].hourOffsetLabel == "+1h" && snaps[0].dayPhase == .work, "Tokyo +1h work phase")
        check(snaps[1].localTimeText == "07:45" && snaps[1].hourOffsetLabel == "-8h" && snaps[1].dayPhase == .evening, "London -8h early morning")
        check(snaps[2].localTimeText == "23:45" && snaps[2].dateOffsetLabel == "昨天" && snaps[2].dayPhase == .night, "SF previous day night phase")
        let invite = WorldClockEngine.meetingInviteText(cities: [snaps[0].city], referenceDate: t0, offsetMinutes: 60, localTimeZone: shanghaiTZ)
        check(invite.contains("16:45") && invite.contains("17:45"), "meeting invite shifts by +60 min correctly")

        let payday = MilestoneCountdown(title: "发薪日", targetDate: date(2026, 1, 10, 0, 0), repeatRule: .monthly)
        check(payday.daysRemaining(from: date(2026, 11, 25, 10, 0), calendar: cal) == 15, "monthly milestone rolls into next month (Nov 25 -> Dec 10 = 15 days)")
        let febEdge = MilestoneCountdown(title: "月底结算", targetDate: date(2026, 1, 31, 0, 0), repeatRule: .monthly)
        check(febEdge.daysRemaining(from: date(2026, 2, 20, 10, 0), calendar: cal) == 8, "monthly day 31 clamps safely to Feb 28")
        let yearly = MilestoneCountdown(title: "周年纪念", targetDate: date(2025, 11, 20, 0, 0), repeatRule: .yearly)
        check(yearly.daysRemaining(from: date(2026, 11, 25, 10, 0), calendar: cal) == 360, "past yearly milestone rolls to next year")
        var wc = WorldClockStoreData(cities: [], milestones: [yearly, payday])
        check(wc.nearestUpcomingMilestone(from: date(2026, 11, 25, 10, 0), calendar: cal)?.milestone.title == "发薪日", "picks nearest upcoming milestone")
        wc.addCity(WorldCity(name: "东京", region: "日本", timeZoneID: "Asia/Tokyo"))
        wc.addCity(WorldCity(name: "东京", region: "日本", timeZoneID: "Asia/Tokyo"))
        check(wc.cities.count == 1, "deduplicates identical world cities")

        // 6. CommandPaletteEngine V6 commands (snippets, pin image, quick sticky)
        let snipCmds = CommandPaletteEngine.items(query: "/rb", isAmbientPlaying: false, isQuietActive: false, recentClipboard: [], snippets: snippets.snippets, games: [])
        check(snipCmds.first?.action == .copySnippet(snippets.snippets[0].id), "palette finds snippet by /rb shortcut")
        let pinCmds = CommandPaletteEngine.items(query: "贴图", isAmbientPlaying: false, isQuietActive: false, recentClipboard: [], snippets: [], games: [])
        check(pinCmds.first?.action == .pinClipboardImage, "palette finds clipboard screenshot pin command")
        let stickyCmds = CommandPaletteEngine.items(query: "贴纸 下午三点评审", isAmbientPlaying: false, isQuietActive: false, recentClipboard: [], snippets: [], games: [])
        check(stickyCmds.first?.action == .createStickyNote("下午三点评审"), "palette parses quick sticky note syntax")

        // 7. WorkmateBackupCodec V6 schema v2 roundtrip & backward compatibility with V5 schema v1
        let snapV6 = WorkmateBackupSnapshot(
            exportedAt: t0,
            appVersion: "6.0.0",
            schedule: ReminderSchedule(now: t0, calendar: cal),
            history: ActivityHistory(),
            presenceSettings: SmartPresenceSettings(),
            workspaceData: WorkspaceToolsData(),
            ambientState: AmbientMixerState(),
            persona: .gentle,
            clipboardData: ClipboardStoreData(),
            shortcutPreset: .optionSpace,
            warmFilter: WarmFilterSettings(),
            keepAwakeAutoWithFocus: false,
            focusPillEnabled: true,
            appUsage: AppUsageData(),
            gameBestScores: [:],
            storySaves: [:],
            snippetsData: snippets,
            stickyPinsData: pins,
            worldClockData: wc,
            systemPulseSettings: pulseSettings
        )
        let encodedV6 = try! WorkmateBackupCodec.encode(snapV6)
        let decodedV6 = try! WorkmateBackupCodec.decode(encodedV6)
        check(decodedV6.schemaVersion == 2 && decodedV6.snippetsData == snippets && decodedV6.stickyPinsData == pins, "V6 backup preserves snippets & sticky pins")
        check(decodedV6.worldClockData == wc && decodedV6.systemPulseSettings == pulseSettings, "V6 backup preserves world clock & system pulse settings")

        // V5 schema v1 JSON (without V6 keys) still decodes seamlessly
        var snapV5 = snapV6
        snapV5.schemaVersion = 1
        snapV5.snippetsData = nil
        snapV5.stickyPinsData = nil
        snapV5.worldClockData = nil
        snapV5.systemPulseSettings = nil
        let decodedV5 = try! WorkmateBackupCodec.decode(try! WorkmateBackupCodec.encode(snapV5))
        check(decodedV5.schemaVersion == 1 && decodedV5.snippetsData == nil, "V5 schema v1 backups remain backward compatible")

        // 8. V6 Online Book Reader, Micro-Chunk Parser, HTML Stripper, Streaks & Command Palette
        check(OnlineBookCatalog.validatedHTTPSURL("weread.qq.com")?.absoluteString == "https://weread.qq.com", "auto-normalizes bare domain to https")
        check(OnlineBookCatalog.validatedHTTPSURL("http://insecure.example.com") == nil, "rejects http book URL")
        check(OnlineBookCatalog.validatedHTTPSURL("javascript:alert(1)") == nil, "rejects javascript book URL")

        let sampleBook = """
        序言
        这是一段关于好奇心与人工智能探索的开篇文字。

        第一章 跨越太平洋
        那一年她来到新的城市，一切都充满未知与挑战。每一天都在学习新的语言和新的思考方式。
        后来在实验室里，她开始追问视觉究竟是如何工作的。
        """
        let chunks = BookTextParser.splitIntoMicroChunks(sampleBook, targetLength: 140)
        check(chunks.count == 2, "splits text along chapter boundaries into 2 micro-cards")
        check(chunks[0].chapterTitle == "序言" && chunks[1].chapterTitle == "第一章 跨越太平洋", "detects Chinese chapter headings")

        let cleanedHTML = BookTextParser.stripHTML("<html><style>body{}</style><p>第一段&ldquo;你好&rdquo;</p><p>第二段&amp;世界</p></html>")
        check(cleanedHTML.contains("第一段“你好”") && cleanedHTML.contains("第二段&世界") && !cleanedHTML.contains("body{}"), "strips html/style tags and decodes entities")

        var reader = BookReaderStoreData()
        check(reader.books.contains(where: { $0.title == "我看见的世界" }), "ships with The Worlds I See progress card on shelf")
        check(reader.books.first?.hasMicroReaderContent == true && reader.books.first?.totalChunks ?? 0 >= 4, "ships with free built-in original study guide ready for micro-reading & TTS")
        check(!reader.ensureBuiltInStudyGuide(now: t0), "ensureBuiltInStudyGuide is idempotent when guide already present")
        reader.recordReadingMinutes(10, on: date(2026, 11, 24, 15, 0), calendar: cal)
        reader.recordReadingMinutes(15, on: t0, calendar: cal)
        check(reader.readingMinutes(on: t0, calendar: cal) == 15, "tracks today reading minutes")
        check(reader.readingStreak(asOf: t0, calendar: cal) == 2, "tracks consecutive reading days streak")
        let bookID = reader.books.first(where: { $0.title == "我看见的世界" })!.id
        reader.updateBookProgress(bookID, currentPage: 192, now: t0)
        check(reader.books.first(where: { $0.id == bookID })?.progressPercent == 50, "computes reading progress percentage accurately")
        let pasted = reader.addBook(title: "粘贴长文测试", author: "粘贴长文", totalPages: 2, onlineURL: nil, localFilePath: nil, inlineText: sampleBook, totalChunks: 2, now: t0)
        check(pasted != nil && pasted?.hasMicroReaderContent == true, "supports paste-to-micro-read inline articles")
        let site = reader.addCustomSite(title: "我的书单", rawURL: "https://read.douban.com/ebooks")
        check(site != nil && reader.customSites.count == 1, "bookmarks valid custom https site")
        let note = reader.addNote(bookTitle: "我看见的世界", text: "真正打动人的是长期主义与好奇心。", now: t0)
        check(note != nil && reader.notes.count == 1, "saves reading note")
        let readerEncoded = try! JSONEncoder().encode(reader)
        let readerDecoded = try! JSONDecoder().decode(BookReaderStoreData.self, from: readerEncoded)
        check(readerDecoded == reader, "BookReaderStoreData Codable roundtrip")

        let readCmds = CommandPaletteEngine.items(query: "我看见的世界", isAmbientPlaying: false, isQuietActive: false, recentClipboard: [], snippets: [], games: [])
        check(readCmds.first?.action == .openBookReader, "palette opens book reader for book query")

        print("V6FeaturesTests: \(passed) passed")
    }
}
