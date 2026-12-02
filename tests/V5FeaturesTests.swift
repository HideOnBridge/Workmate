import AppKit
import Foundation

@main struct V5FeaturesTests {
    @MainActor static func main() {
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

        // 1. KeepAwakeState: timed expiry, indefinite mode, autoWithFocus
        var awake = KeepAwakeState()
        let t0 = date(2026, 11, 23, 14, 0)
        check(!awake.isActive(at: t0, focusActive: false), "initially inactive")

        awake.autoWithFocus = true
        check(awake.isActive(at: t0, focusActive: true), "active during focus when autoWithFocus enabled")
        check(!awake.isActive(at: t0, focusActive: false), "inactive outside focus")

        awake.start(minutes: 60, now: t0)
        check(awake.isActive(at: date(2026, 11, 23, 14, 59), focusActive: false), "active before deadline")
        check(!awake.pruneIfExpired(at: date(2026, 11, 23, 14, 59)), "not expired yet")
        check(awake.pruneIfExpired(at: date(2026, 11, 23, 15, 0)), "prunes cleanly at deadline")
        check(!awake.manuallyActive, "manual flag cleared after expiry")

        awake.start(minutes: nil, now: t0)
        check(awake.isActive(at: date(2026, 11, 24, 10, 0), focusActive: false), "indefinite mode stays active")
        awake.stop()
        check(!awake.manuallyActive, "stop clears indefinite mode")

        // 2. WarmFilterSettings: presets, clamping, overnight auto-night window
        var warm = WarmFilterSettings()
        let dayNoon = date(2026, 11, 23, 12, 0)
        let lateNight = date(2026, 11, 23, 21, 30)
        let earlyMorning = date(2026, 11, 24, 6, 15)
        check(warm.effectiveIntensity(at: dayNoon, calendar: cal) == (0, 0), "off by default")

        warm.autoNightEnabled = true
        check(warm.effectiveIntensity(at: dayNoon, calendar: cal) == (0, 0), "auto-night off at noon")
        check(warm.effectiveIntensity(at: lateNight, calendar: cal).warmth > 0.1, "auto-night activates after 20:00")
        check(warm.effectiveIntensity(at: earlyMorning, calendar: cal).warmth > 0.1, "auto-night stays active before 07:00")

        warm.preset = .deep
        check(warm.effectiveIntensity(at: dayNoon, calendar: cal).warmth > 0.3, "manual deep overrides daytime")

        warm.preset = .custom
        warm.customWarmth = 9.0
        warm.customDim = -1.0
        let clamped = warm.effectiveIntensity(at: dayNoon, calendar: cal)
        check(clamped.warmth <= 0.55 && clamped.dim == 0, "custom sliders clamped safely")

        // 3. AppUsageData: tracking, categorization, sorting, 14-day pruning
        var usage = AppUsageData()
        usage.record(bundleID: "com.apple.dt.Xcode", appName: "Xcode", seconds: 900, on: t0, calendar: cal)
        usage.record(bundleID: "com.tencent.xinWeChat", appName: "微信", seconds: 300, on: t0, calendar: cal)
        usage.record(bundleID: "com.apple.Safari", appName: "Safari", seconds: 180, on: t0, calendar: cal)
        let top = usage.topApps(on: t0, calendar: cal)
        check(top.count == 3 && top[0].appName == "Xcode" && top[0].category == .creation, "top app & coding category")
        check(top[1].category == .communication && top[2].category == .browsing, "comm & browser categories")
        check(usage.totalMinutes(on: t0, calendar: cal) == 23, "total tracked minutes accurate")
        check(usage.categoryMinutes(on: t0, calendar: cal).first?.category == .creation, "category breakdown sorted")

        // 4. WorkmateBackupCodec: full snapshot encode/decode & corrupt/future version rejection
        let snap = WorkmateBackupSnapshot(
            exportedAt: t0,
            appVersion: "5.0.0",
            schedule: ReminderSchedule(now: t0, calendar: cal),
            history: ActivityHistory(),
            presenceSettings: SmartPresenceSettings(),
            workspaceData: WorkspaceToolsData(),
            ambientState: AmbientMixerState(),
            persona: .tough,
            clipboardData: ClipboardStoreData(),
            shortcutPreset: .cmdShiftK,
            warmFilter: warm,
            keepAwakeAutoWithFocus: true,
            focusPillEnabled: true,
            appUsage: usage,
            gameBestScores: ["workmate.arcade.contra.best": 2450],
            storySaves: ["nightarchive": Data("{\"v\":1}".utf8)]
        )
        let encoded = try! WorkmateBackupCodec.encode(snap)
        let decoded = try! WorkmateBackupCodec.decode(encoded)
        check(decoded.persona == .tough && decoded.shortcutPreset == .cmdShiftK, "backup preserves v4 settings")
        check(decoded.gameBestScores["workmate.arcade.contra.best"] == 2450, "backup preserves game scores")
        check(decoded.storySaves["nightarchive"] != nil && decoded.appUsage.totalMinutes(on: t0, calendar: cal) == 23, "backup preserves story saves & app usage")

        var futureSnap = snap
        futureSnap.schemaVersion = 99
        let futureData = try! WorkmateBackupCodec.encode(futureSnap)
        var caughtFuture = false
        do { _ = try WorkmateBackupCodec.decode(futureData) } catch BackupError.unsupportedVersion(99) { caughtFuture = true } catch {}
        check(caughtFuture, "rejects unsupported future schema version")

        var caughtCorrupt = false
        do { _ = try WorkmateBackupCodec.decode(Data("not-json".utf8)) } catch BackupError.invalidData { caughtCorrupt = true } catch {}
        check(caughtCorrupt, "rejects corrupt backup safely")

        // 5. CommandPaletteEngine includes V5 commands
        let awakeCmds = CommandPaletteEngine.items(query: "防休眠", isAmbientPlaying: false, isQuietActive: false, isKeepAwakeActive: false, warmFilterTitle: "关闭", recentClipboard: [], games: [])
        check(awakeCmds.first?.action == .toggleKeepAwake, "palette finds keep-awake command")
        let warmCmds = CommandPaletteEngine.items(query: "暖光", isAmbientPlaying: false, isQuietActive: false, isKeepAwakeActive: false, warmFilterTitle: "微暖护眼", recentClipboard: [], games: [])
        check(warmCmds.first?.action == .cycleWarmFilter, "palette finds warm filter command")
        let backupCmds = CommandPaletteEngine.items(query: "备份", isAmbientPlaying: false, isQuietActive: false, isKeepAwakeActive: false, warmFilterTitle: "关闭", recentClipboard: [], games: [])
        check(backupCmds.first?.action == .exportBackup, "palette finds backup export command")

        // 6. V5.1 RestGallery: HTTPS-only URL parser, JSON extractor, and GalleryStoreData
        check(GalleryURLParser.validatedHTTPSURL("https://example.com/pic.jpg") != nil, "accepts valid https image url")
        check(GalleryURLParser.validatedHTTPSURL("  https://cdn.example.org/api/random?tag=art  ") != nil, "trims whitespace on https url")
        check(GalleryURLParser.validatedHTTPSURL("http://example.com/pic.jpg") == nil, "rejects insecure http url")
        check(GalleryURLParser.validatedHTTPSURL("file:///etc/passwd") == nil, "rejects file scheme")
        check(GalleryURLParser.validatedHTTPSURL("javascript:alert(1)") == nil, "rejects javascript scheme")
        check(GalleryURLParser.validatedHTTPSURL("not a url") == nil, "rejects malformed url")

        let jsonObj = Data(#"{"imgurl":"https://img.example.com/a.webp","bad":"http://img.example.com/b.jpg","data":[{"url":"https://img.example.com/c.png"}]}"#.utf8)
        let extractedObj = GalleryURLParser.extractImageURLs(fromJSON: jsonObj)
        check(extractedObj.count == 2, "extracts only https image urls from nested json object")
        check(extractedObj.contains(where: { $0.absoluteString == "https://img.example.com/a.webp" }), "finds imgurl field")
        check(extractedObj.contains(where: { $0.absoluteString == "https://img.example.com/c.png" }), "finds nested data.url field")

        let jsonArr = Data(#"["https://cdn.example.com/1","http://insecure.example.com/2","https://cdn.example.com/1"]"#.utf8)
        let extractedArr = GalleryURLParser.extractImageURLs(fromJSON: jsonArr)
        check(extractedArr.count == 1 && extractedArr[0].absoluteString == "https://cdn.example.com/1", "deduplicates and filters top-level string arrays")

        var gallery = GalleryStoreData()
        check(gallery.items.isEmpty && gallery.privacyBlurEnabled, "gallery starts empty with privacy blur enabled")
        check(gallery.addRemoteURL("http://insecure.example.com/a.jpg", kind: .imageURL) == nil, "store rejects non-https url")
        let g1 = gallery.addRemoteURL("https://example.com/feed", title: "自定义随机图", kind: .randomFeedURL, now: t0)
        check(g1 != nil && g1?.title == "自定义随机图", "adds custom random feed")
        let g1Dup = gallery.addRemoteURL("https://example.com/feed", title: "重复", kind: .randomFeedURL, now: t0)
        check(g1Dup?.id == g1?.id && gallery.items.count == 1, "deduplicates identical remote url")
        let g2 = gallery.addLocalFile(path: "/Users/demo/Pictures/sunset.png", now: t0)
        check(g2 != nil && g2?.title == "sunset" && gallery.items.count == 2, "adds local photo item")
        gallery.toggleFavorite(g1!.id)
        check(gallery.filtered(onlyFavorites: true).count == 1 && gallery.filtered(onlyFavorites: true)[0].id == g1!.id, "filters favorites")
        gallery.slideshowSeconds = 15
        let gEncoded = try! JSONEncoder().encode(gallery)
        let gDecoded = try! JSONDecoder().decode(GalleryStoreData.self, from: gEncoded)
        check(gDecoded == gallery, "gallery store data codable roundtrip")
        gallery.delete(g1!.id)
        check(gallery.items.count == 1 && gallery.filtered(onlyFavorites: true).isEmpty, "deletes gallery item cleanly")

        // Built-in gallery packs and upgrade migration
        let photoPresets = GalleryBuiltInCatalog.presets.filter { $0.style == .photography }
        let chineseFashionPhotos = GalleryBuiltInCatalog.presets.filter { GalleryBuiltInCatalog.isChineseFashion($0.filename) }
        let seededCount = gallery.seedBuiltInsIfNeeded(now: t0)
        check(seededCount == GalleryBuiltInCatalog.presets.count, "seeds all bundled images")
        check(gallery.seedBuiltInsIfNeeded(now: t0) == 0, "seedBuiltInsIfNeeded is idempotent")
        check(gallery.filtered(mode: .photography).map(\.location) == photoPresets.map(\.filename), "filters all real photos")
        check(chineseFashionPhotos.count == 3 && gallery.filtered(mode: .chineseFashion).map(\.location) == chineseFashionPhotos.map(\.filename),
              "filters only the three curated Chinese fashion photos")
        check(photoPresets.allSatisfy { preset in
            guard let credit = preset.credit else { return false }
            return !credit.author.isEmpty && !credit.license.isEmpty && credit.sourceURL.scheme == "https"
        }, "every photo has an attribution and source link")
        check(gallery.filtered(mode: .realistic).count == 3, "filters 3 AI portraits")
        check(gallery.filtered(mode: .anime).count == 3, "filters 3 anime illustrations")
        check(gallery.filtered(mode: .custom).count == 1, "filters custom local/remote items separately")
        if let firstBuiltIn = gallery.items.first(where: { $0.kind == .bundledAsset }) {
            gallery.delete(firstBuiltIn.id)
        }
        check(gallery.restoreBuiltIns(now: t0) == 1, "restoreBuiltIns restores deleted built-in artwork without duplicating others")

        let legacyV510JSON = Data(#"{"items":[],"privacyBlurEnabled":true,"slideshowSeconds":20}"#.utf8)
        let decodedLegacy510 = try! JSONDecoder().decode(GalleryStoreData.self, from: legacyV510JSON)
        check(!decodedLegacy510.seededBuiltIns && decodedLegacy510.seededPackVersion == 0, "legacy V5.1.0 gallery JSON decodes with pack version 0")

        // Simulate V5.1.1 user who already had the 3 anime items and seededBuiltIns = true
        let legacyV511JSON = Data(#"{"items":[{"id":"11111111-1111-1111-1111-111111111111","title":"日落咖啡厅 · 通勤风","location":"sunset-cafe.jpg","kind":"bundledAsset","addedAt":0,"favorite":false},{"id":"22222222-2222-2222-2222-222222222222","title":"雨夜霓虹 · 新宿街头","location":"rainy-neon.jpg","kind":"bundledAsset","addedAt":0,"favorite":false},{"id":"33333333-3333-3333-3333-333333333333","title":"金秋银杏 · 风衣漫步","location":"autumn-boulevard.jpg","kind":"bundledAsset","addedAt":0,"favorite":false}],"privacyBlurEnabled":true,"slideshowSeconds":0,"seededBuiltIns":true}"#.utf8)
        var upgraded = try! JSONDecoder().decode(GalleryStoreData.self, from: legacyV511JSON)
        check(upgraded.seededPackVersion == 1, "V5.1.1 JSON migrates as pack version 1")
        let addedOnUpgrade = upgraded.seedBuiltInsIfNeeded(now: t0)
        check(addedOnUpgrade == GalleryBuiltInCatalog.presets.count - 3 && upgraded.items.count == GalleryBuiltInCatalog.presets.count,
              "upgrade adds newer packs without duplicating anime items")
        check(GalleryBuiltInCatalog.isChineseFashion(upgraded.items[0].location), "new photography appears first after upgrade")

        var fullGallery = GalleryStoreData()
        fullGallery.seededBuiltIns = true
        fullGallery.seededPackVersion = 3
        fullGallery.items = [GalleryItem(title: "原有收藏", location: "photo-street-lace.jpg", kind: .bundledAsset, addedAt: t0, favorite: true)]
        for index in 1...GalleryStoreData.maxItems {
            fullGallery.addLocalFile(path: "/Users/demo/Pictures/photo-\(index).jpg", now: t0)
        }
        let existingItems = fullGallery.items
        check(fullGallery.seedBuiltInsIfNeeded(now: t0) == chineseFashionPhotos.count, "pack 3 upgrades by adding only Chinese fashion photos")
        check(Array(fullGallery.items.dropFirst(chineseFashionPhotos.count)) == existingItems,
              "upgrade preserves user imports, favorites and previous deletions at capacity")

        var largeAlbum = GalleryStoreData()
        for index in 1...800 {
            largeAlbum.addLocalFile(path: "/Users/demo/Pictures/album-\(index).jpg", now: t0)
        }
        check(largeAlbum.items.count == 800, "800-photo album retains every imported image")
        let favoriteID = largeAlbum.items.last!.id
        largeAlbum.toggleFavorite(favoriteID)
        largeAlbum.slideshowSeconds = 10
        let albumBeforeRestart = largeAlbum
        largeAlbum = try! JSONDecoder().decode(GalleryStoreData.self, from: JSONEncoder().encode(largeAlbum))
        check(largeAlbum == albumBeforeRestart, "large album survives restart with all IDs, favorites and slideshow settings")
        let preservedAlbum = largeAlbum.items
        largeAlbum.addLocalFile(path: "/Users/demo/Pictures/album-801.jpg", now: t0)
        check(Array(largeAlbum.items.dropFirst()) == preservedAlbum && largeAlbum.filtered(mode: .favorites).first?.id == favoriteID,
              "adding another image preserves the full 800-photo album and its favorites")
        fullGallery.addRemoteURL("https://example.com/new-photo.jpg", kind: .imageURL, now: t0)
        check(fullGallery.filtered(mode: .custom).count == GalleryStoreData.maxItems &&
              fullGallery.items.contains(where: { $0.kind == .bundledAsset && $0.favorite }),
              "capacity enforcement keeps built-in favorites and caps only imported items")

        let thumbnailFolder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: thumbnailFolder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: thumbnailFolder) }
        let thumbnailURL = thumbnailFolder.appendingPathComponent("large-photo.png")
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 2400, pixelsHigh: 1200,
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        try! bitmap.representation(using: .png, properties: [:])!.write(to: thumbnailURL)
        let loader = GalleryImageLoader()
        let thumbnailItem = GalleryItem(title: "large photo", location: thumbnailURL.path, kind: .localFile)
        let thumbnail = loader.thumbnail(for: thumbnailItem)
        check(thumbnail?.size == NSSize(width: 160, height: 80), "large photo thumbnail decodes to bounded pixels with its aspect ratio")
        check(loader.thumbnail(for: thumbnailItem) === thumbnail, "repeated thumbnail access reuses the cached decoded image")
        let invalidURL = thumbnailFolder.appendingPathComponent("invalid.jpg")
        try! Data("not an image".utf8).write(to: invalidURL)
        check(loader.thumbnail(for: GalleryItem(title: "invalid", location: invalidURL.path, kind: .localFile)) == nil,
              "invalid local image safely falls back to the placeholder")

        print("V5FeaturesTests: \(passed) passed")
    }
}
