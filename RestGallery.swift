import AppKit
import Combine
import Foundation
import ImageIO

public enum GallerySourceKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case bundledAsset
    case localFile
    case imageURL
    case randomFeedURL

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .bundledAsset: "内置精选"
        case .localFile: "本地图片"
        case .imageURL: "HTTPS 图片直链"
        case .randomFeedURL: "HTTPS 随机图 / JSON 链接"
        }
    }
}

public enum GalleryBuiltInStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case photography
    case realistic
    case anime

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .photography: "真人摄影"
        case .realistic: "AI 写实"
        case .anime: "二次元插画"
        }
    }
}

public enum GalleryFilterMode: String, CaseIterable, Identifiable, Sendable {
    case all
    case chineseFashion
    case photography
    case realistic
    case anime
    case custom
    case favorites

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .all: "全部"
        case .chineseFashion: "中国穿搭"
        case .photography: GalleryBuiltInStyle.photography.title
        case .realistic: GalleryBuiltInStyle.realistic.title
        case .anime: "二次元"
        case .custom: "自定义"
        case .favorites: "收藏"
        }
    }
}

public struct GalleryPhotoCredit: Equatable, Sendable {
    public let author: String
    public let license: String
    public let sourceURL: URL
}

public struct GalleryBuiltInPreset: Equatable, Sendable {
    public let filename: String
    public let title: String
    public let style: GalleryBuiltInStyle
    let introducedInPack: Int
    public let credit: GalleryPhotoCredit?

    init(filename: String, title: String, style: GalleryBuiltInStyle, introducedInPack: Int, credit: GalleryPhotoCredit? = nil) {
        self.filename = filename
        self.title = title
        self.style = style
        self.introducedInPack = introducedInPack
        self.credit = credit
    }
}

public enum GalleryBuiltInCatalog {
    private struct StarterPhoto: Decodable {
        let filename: String
        let title: String
        let author: String
        let license: String
        let source: URL
        let chineseFashion: Bool
    }

    private static let starterPhotos: [StarterPhoto] = {
        guard let url = Bundle.main.url(forResource: "StarterGallery", withExtension: "json", subdirectory: "Gallery"),
              let data = try? Data(contentsOf: url),
              let photos = try? JSONDecoder().decode([StarterPhoto].self, from: data),
              photos.count == 600,
              Set(photos.map(\.filename)).count == photos.count,
              photos.allSatisfy({ $0.filename.hasPrefix("starter-") && !$0.filename.contains("/") && $0.source.scheme == "https" }) else { return [] }
        return photos
    }()

    public static var currentPackVersion: Int { starterPhotos.isEmpty ? 4 : 5 }

    private static let chineseFashion: [GalleryBuiltInPreset] = [
        commonsPhoto("photo-cn-zhu-dan-mama.jpg", title: "朱丹 · 2009 MAMA 红毯", author: "KIYOUNG KIM（裁切：Sangjinhwa）", pageID: 145757728, license: "CC BY 2.0", introducedInPack: 4),
        commonsPhoto("photo-cn-victoria-jeju.jpg", title: "宋茜 · 2015 济州音乐节", author: "PTTf(x) - All for f(x) 에프엑스", pageID: 51285552, license: "CC BY 4.0", introducedInPack: 4),
        commonsPhoto("photo-cn-gem-wuhan.jpg", title: "邓紫棋 · 2017 武汉演唱会", author: "GEM_Ady (GEM_brilliant)", pageID: 66609492, license: "CC BY 2.5", introducedInPack: 4),
    ]

    private static let legacyPresets: [GalleryBuiltInPreset] = chineseFashion + [
        commonsPhoto("photo-woodland-blazer.jpg", title: "木屋窗边 · 西装与黑丝", author: "Tobias \"ToMar\" Maier", pageID: 94813853, license: "CC BY-SA 3.0"),
        commonsPhoto("photo-street-lace.jpg", title: "林荫街角 · 系带黑丝", author: "Maegan Tintari", pageID: 48020526, license: "CC BY 2.0"),
        commonsPhoto("photo-red-heels.jpg", title: "红色高跟 · 黑裙与黑丝", author: "StephanieMe", pageID: 147652316, license: "CC0 1.0"),
        commonsPhoto("photo-coffee-lounge.jpg", title: "午后咖啡 · 印花裙与黑丝", author: "StephanieMe", pageID: 146271536, license: "CC BY-SA 4.0"),
        commonsPhoto("photo-beret.jpg", title: "街头贝雷帽 · 千鸟格与黑丝", author: "Jamie", pageID: 57818048, license: "CC BY-SA 2.0"),
        commonsPhoto("photo-checkered-skirt.jpg", title: "窗边光影 · 格纹裙与黑丝", author: "Tights4men", pageID: 112413307, license: "CC BY-SA 4.0"),
        commonsPhoto("photo-denim.jpg", title: "周末出行 · 牛仔裙与黑丝", author: "ChestnutHorse100", pageID: 136826655, license: "CC BY-SA 4.0"),
        commonsPhoto("photo-striped-dress.jpg", title: "镜前穿搭 · 条纹裙与黑丝", author: "KerryIvanovic", pageID: 203184998, license: "CC0 1.0"),
        GalleryBuiltInPreset(filename: "real-ginza-coffee.jpg", title: "街角咖啡 · 风衣高跟黑丝", style: .realistic, introducedInPack: 2),
        GalleryBuiltInPreset(filename: "real-night-promenade.jpg", title: "暮色河畔 · 黑色西装裙黑丝", style: .realistic, introducedInPack: 2),
        GalleryBuiltInPreset(filename: "real-sunlit-loft.jpg", title: "阳光画室 · 真丝衬衫黑丝", style: .realistic, introducedInPack: 2),
        GalleryBuiltInPreset(filename: "sunset-cafe.jpg", title: "日落咖啡厅 · 通勤风", style: .anime, introducedInPack: 1),
        GalleryBuiltInPreset(filename: "rainy-neon.jpg", title: "雨夜霓虹 · 新宿街头", style: .anime, introducedInPack: 1),
        GalleryBuiltInPreset(filename: "autumn-boulevard.jpg", title: "金秋银杏 · 风衣漫步", style: .anime, introducedInPack: 1),
    ]

    private static let starterPresets: [GalleryBuiltInPreset] = starterPhotos.map { photo in
        GalleryBuiltInPreset(
            filename: photo.filename, title: photo.title, style: .photography, introducedInPack: 5,
            credit: GalleryPhotoCredit(author: photo.author, license: photo.license, sourceURL: photo.source)
        )
    }

    public static let presets = starterPresets.isEmpty ? legacyPresets : starterPresets
    private static let byFilename = Dictionary(uniqueKeysWithValues: (legacyPresets + starterPresets).map { ($0.filename, $0) })
    private static let chineseFilenames = Set(chineseFashion.map(\.filename) + starterPhotos.filter(\.chineseFashion).map(\.filename))

    static func newPresets(after previousVersion: Int, freshInstall: Bool) -> [GalleryBuiltInPreset] {
        if freshInstall { return presets }
        return legacyPresets.filter { $0.introducedInPack > previousVersion }
    }

    public static func style(forFilename filename: String) -> GalleryBuiltInStyle? {
        preset(forFilename: filename)?.style
    }

    static func preset(forFilename filename: String) -> GalleryBuiltInPreset? {
        byFilename[filename]
    }

    static func isChineseFashion(_ filename: String) -> Bool {
        chineseFilenames.contains(filename)
    }

    private static func commonsPhoto(_ filename: String, title: String, author: String, pageID: Int, license: String, introducedInPack: Int = 3) -> GalleryBuiltInPreset {
        GalleryBuiltInPreset(
            filename: filename, title: title, style: .photography, introducedInPack: introducedInPack,
            credit: GalleryPhotoCredit(author: author, license: license,
                                       sourceURL: URL(string: "https://commons.wikimedia.org/wiki/Special:Redirect/page/\(pageID)")!)
        )
    }
}

public struct GalleryItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var location: String
    public var kind: GallerySourceKind
    public var addedAt: Date
    public var favorite: Bool

    public init(
        id: UUID = UUID(),
        title: String,
        location: String,
        kind: GallerySourceKind,
        addedAt: Date = Date(),
        favorite: Bool = false
    ) {
        self.id = id
        self.title = title
        self.location = location
        self.kind = kind
        self.addedAt = addedAt
        self.favorite = favorite
    }
}

/// Safe URL validator and JSON image-URL extractor for user-supplied HTTPS links.
public enum GalleryURLParser {
    public static let supportedExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "heic", "gif"]

    public static func validatedHTTPSURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              let url = components.url else { return nil }
        return url
    }

    /// Recursively extracts unique HTTPS URLs from common JSON image-feed payloads
    /// (e.g. {"url":...}, {"imgurl":...}, {"data":[{"url":...}]}, ["https://..."]).
    public static func extractImageURLs(fromJSON data: Data, limit: Int = 30) -> [URL] {
        guard let object = try? JSONSerialization.jsonObject(with: data) else { return [] }
        var seen = Set<String>()
        var results: [URL] = []

        if let topStrings = object as? [String] {
            for s in topStrings where results.count < limit {
                if let url = validatedHTTPSURL(s), seen.insert(url.absoluteString).inserted {
                    results.append(url)
                }
            }
            return results
        }

        func walk(_ node: Any, preferredKey: Bool) {
            guard results.count < limit else { return }
            if let str = node as? String {
                if let url = validatedHTTPSURL(str), seen.insert(url.absoluteString).inserted {
                    let ext = url.pathExtension.lowercased()
                    if preferredKey || supportedExtensions.contains(ext) || str.contains("img") || str.contains("pic") || str.contains("image") {
                        results.append(url)
                    }
                }
            } else if let array = node as? [Any] {
                for item in array { walk(item, preferredKey: preferredKey) }
            } else if let dict = node as? [String: Any] {
                let priorityKeys = ["imgurl", "image", "image_url", "imageUrl", "pic", "pic_url", "url", "src", "data", "list", "items", "images"]
                for key in priorityKeys {
                    if let val = dict[key] { walk(val, preferredKey: true) }
                }
                for (key, val) in dict where !priorityKeys.contains(key) {
                    walk(val, preferredKey: false)
                }
            }
        }

        walk(object, preferredKey: false)
        return results
    }
}

public struct GalleryStoreData: Codable, Equatable, Sendable {
    public var items: [GalleryItem] = []
    public var privacyBlurEnabled: Bool = true
    public var slideshowSeconds: Int = 0
    public var seededBuiltIns: Bool = false
    public var seededPackVersion: Int = 0

    public static let maxItems = 1_000

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decodeIfPresent([GalleryItem].self, forKey: .items) ?? []
        privacyBlurEnabled = try c.decodeIfPresent(Bool.self, forKey: .privacyBlurEnabled) ?? true
        slideshowSeconds = try c.decodeIfPresent(Int.self, forKey: .slideshowSeconds) ?? 0
        seededBuiltIns = try c.decodeIfPresent(Bool.self, forKey: .seededBuiltIns) ?? false
        if let v = try c.decodeIfPresent(Int.self, forKey: .seededPackVersion) {
            seededPackVersion = v
        } else {
            seededPackVersion = seededBuiltIns ? 1 : 0
        }
    }

    @discardableResult
    public mutating func seedBuiltInsIfNeeded(now: Date = Date()) -> Int {
        guard seededPackVersion < GalleryBuiltInCatalog.currentPackVersion else { return 0 }
        let previousVersion = seededPackVersion
        seededBuiltIns = true
        seededPackVersion = GalleryBuiltInCatalog.currentPackVersion
        let newPresets = GalleryBuiltInCatalog.newPresets(after: previousVersion, freshInstall: previousVersion == 0 && items.isEmpty)
        return addBuiltIns(newPresets, now: now, insertAtFront: previousVersion > 0)
    }

    @discardableResult
    public mutating func restoreBuiltIns(now: Date = Date()) -> Int {
        addBuiltIns(GalleryBuiltInCatalog.presets, now: now, insertAtFront: false)
    }

    private mutating func addBuiltIns(_ presets: [GalleryBuiltInPreset], now: Date, insertAtFront: Bool) -> Int {
        let existing = Set(items.lazy.filter { $0.kind == .bundledAsset }.map(\.location))
        let addedItems = presets.filter { !existing.contains($0.filename) }.map { preset in
            GalleryItem(title: preset.title, location: preset.filename, kind: .bundledAsset, addedAt: now)
        }
        guard !addedItems.isEmpty else { return 0 }
        if insertAtFront {
            items.insert(contentsOf: addedItems, at: 0)
        } else {
            items.append(contentsOf: addedItems)
        }
        return addedItems.count
    }

    @discardableResult
    public mutating func addRemoteURL(_ raw: String, title: String? = nil, kind: GallerySourceKind, now: Date = Date()) -> GalleryItem? {
        guard kind == .imageURL || kind == .randomFeedURL,
              let url = GalleryURLParser.validatedHTTPSURL(raw) else { return nil }
        let normalized = url.absoluteString
        if let existing = items.first(where: { $0.location == normalized && $0.kind == kind }) {
            return existing
        }
        let cleanTitle: String
        if let t = title?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty {
            cleanTitle = String(t.prefix(60))
        } else {
            let last = url.lastPathComponent
            cleanTitle = (!last.isEmpty && last != "/") ? String(last.prefix(60)) : (url.host ?? "自定义图片链接")
        }
        let item = GalleryItem(title: cleanTitle, location: normalized, kind: kind, addedAt: now)
        items.insert(item, at: 0)
        trimImportedItems()
        return item
    }

    @discardableResult
    public mutating func addLocalFile(path: String, now: Date = Date()) -> GalleryItem? {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let existing = items.first(where: { $0.location == trimmed && $0.kind == .localFile }) {
            return existing
        }
        let name = URL(fileURLWithPath: trimmed).deletingPathExtension().lastPathComponent
        let item = GalleryItem(title: name.isEmpty ? "本地图片" : String(name.prefix(60)), location: trimmed, kind: .localFile, addedAt: now)
        items.insert(item, at: 0)
        trimImportedItems()
        return item
    }

    public mutating func toggleFavorite(_ id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].favorite.toggle()
    }

    public mutating func delete(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    public mutating func clearAll() {
        items.removeAll()
    }

    public func filtered(onlyFavorites: Bool) -> [GalleryItem] {
        onlyFavorites ? items.filter(\.favorite) : items
    }

    public func filtered(mode: GalleryFilterMode) -> [GalleryItem] {
        switch mode {
        case .all:
            items
        case .chineseFashion:
            items.filter { $0.kind == .bundledAsset && GalleryBuiltInCatalog.isChineseFashion($0.location) }
        case .photography:
            items.filter { $0.kind == .bundledAsset && GalleryBuiltInCatalog.style(forFilename: $0.location) == .photography }
        case .realistic:
            items.filter { $0.kind == .bundledAsset && GalleryBuiltInCatalog.style(forFilename: $0.location) == .realistic }
        case .anime:
            items.filter { $0.kind == .bundledAsset && GalleryBuiltInCatalog.style(forFilename: $0.location) == .anime }
        case .custom:
            items.filter { $0.kind != .bundledAsset }
        case .favorites:
            items.filter(\.favorite)
        }
    }

    private mutating func trimImportedItems() {
        var importedCount = 0
        items.removeAll { item in
            guard item.kind != .bundledAsset else { return false }
            importedCount += 1
            return importedCount > Self.maxItems
        }
    }
}

/// Safe HTTPS image loader supporting both direct image URLs and random-image / JSON endpoints.
@MainActor
final class GalleryImageLoader: ObservableObject {
    @Published var currentImage: NSImage?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var resolvedCaption: String?

    private var cache: [String: NSImage] = [:]
    private let thumbCache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 128
        cache.totalCostLimit = 8 * 1024 * 1024
        return cache
    }()
    private var loadTask: Task<Void, Never>?
    private static let maxImageBytes = 15 * 1024 * 1024

    static func bundledImageURL(for filename: String) -> URL? {
        let ns = filename as NSString
        let name = ns.deletingPathExtension
        let ext = ns.pathExtension
        if let url = Bundle.main.url(forResource: name, withExtension: ext.isEmpty ? nil : ext, subdirectory: "Gallery") {
            return url
        }
        if let fallback = Bundle.main.resourceURL?.appendingPathComponent("Gallery", isDirectory: true).appendingPathComponent(filename),
           FileManager.default.fileExists(atPath: fallback.path) {
            return fallback
        }
        return nil
    }

    func thumbnail(for item: GalleryItem) -> NSImage? {
        guard item.kind == .bundledAsset || item.kind == .localFile else { return nil }
        let key = "\(item.kind.rawValue):\(item.location)" as NSString
        if let cached = thumbCache.object(forKey: key) { return cached }
        let url: URL?
        if item.kind == .bundledAsset {
            url = Self.bundledImageURL(for: item.location)
        } else if item.kind == .localFile {
            url = URL(fileURLWithPath: item.location)
        } else {
            url = nil
        }
        guard let url,
              let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 160,
                kCGImageSourceShouldCacheImmediately: true,
              ] as CFDictionary) else { return nil }
        let thumbnail = NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
        thumbCache.setObject(thumbnail, forKey: key, cost: image.bytesPerRow * image.height)
        return thumbnail
    }

    func load(item: GalleryItem, forceRefresh: Bool = false) {
        loadTask?.cancel()
        errorMessage = nil
        resolvedCaption = nil

        if item.kind == .bundledAsset {
            isLoading = false
            if let url = Self.bundledImageURL(for: item.location), let img = NSImage(contentsOf: url) {
                currentImage = img
                switch GalleryBuiltInCatalog.style(forFilename: item.location) {
                case .photography: resolvedCaption = "真人穿搭摄影 · 离线可用"
                case .realistic: resolvedCaption = "AI 生成 · 离线可用"
                case .anime: resolvedCaption = "二次元插画 · 离线可用"
                case nil: resolvedCaption = "内置图片 · 离线可用"
                }
            } else {
                currentImage = nil
                errorMessage = "内置画廊资源缺失，请重新安装 Workmate。"
            }
            return
        }

        if item.kind == .localFile {
            isLoading = false
            if let img = NSImage(contentsOfFile: item.location) {
                currentImage = img
            } else {
                currentImage = nil
                errorMessage = "找不到本地图片，可能已被移动或删除。"
            }
            return
        }

        guard let baseURL = GalleryURLParser.validatedHTTPSURL(item.location) else {
            currentImage = nil
            errorMessage = "仅支持有效的 HTTPS 链接。"
            return
        }

        if !forceRefresh && item.kind == .imageURL, let cached = cache[baseURL.absoluteString] {
            currentImage = cached
            isLoading = false
            return
        }

        isLoading = true
        let requestURL: URL
        if item.kind == .randomFeedURL || forceRefresh {
            var comps = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
            var query = comps?.queryItems ?? []
            query.removeAll { $0.name == "_wm_r" }
            query.append(URLQueryItem(name: "_wm_r", value: String(Int.random(in: 100_000...999_999))))
            comps?.queryItems = query
            requestURL = comps?.url ?? baseURL
        } else {
            requestURL = baseURL
        }

        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                var req = URLRequest(url: requestURL, cachePolicy: forceRefresh ? .reloadIgnoringLocalCacheData : .returnCacheDataElseLoad, timeoutInterval: 15)
                req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
                let (data, response) = try await URLSession.shared.data(for: req)
                try Task.checkCancellation()

                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    self.finishError("链接返回状态码 HTTP \(http.statusCode)")
                    return
                }
                guard data.count <= Self.maxImageBytes else {
                    self.finishError("图片体积超过 15 MB 上限")
                    return
                }

                // Direct image response (JPG/PNG/WebP/GIF)
                if let image = NSImage(data: data), image.size.width > 0 {
                    if item.kind == .imageURL { self.remember(image, key: baseURL.absoluteString) }
                    self.currentImage = image
                    self.isLoading = false
                    return
                }

                // JSON feed response containing one or more HTTPS image URLs
                let extracted = GalleryURLParser.extractImageURLs(fromJSON: data)
                if let picked = extracted.randomElement() {
                    var imgReq = URLRequest(url: picked, timeoutInterval: 15)
                    imgReq.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
                    let (imgData, _) = try await URLSession.shared.data(for: imgReq)
                    try Task.checkCancellation()
                    if imgData.count <= Self.maxImageBytes, let img = NSImage(data: imgData), img.size.width > 0 {
                        self.currentImage = img
                        self.resolvedCaption = "来自源列表（共解析 \(extracted.count) 张）"
                        self.isLoading = false
                        return
                    }
                }

                self.finishError("该链接返回的不是图片或可识别的图片 JSON 列表。")
            } catch is CancellationError {
                return
            } catch {
                self.finishError("加载失败：\(error.localizedDescription)")
            }
        }
    }

    private func remember(_ image: NSImage, key: String) {
        if cache.count >= 24 { cache.removeAll() }
        cache[key] = image
    }

    private func finishError(_ message: String) {
        isLoading = false
        currentImage = nil
        errorMessage = message
    }
}
