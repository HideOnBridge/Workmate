import AppKit
import AVFoundation
import Combine
import Foundation
import PDFKit
import SwiftUI
import WebKit

public enum ReaderTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case paper
    case warm
    case night

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .paper: "柔白"
        case .warm: "护眼羊皮纸"
        case .night: "深夜暗色"
        }
    }

    var backgroundColor: Color {
        switch self {
        case .paper: Color(red: 0.98, green: 0.98, blue: 0.97)
        case .warm: Color(red: 0.96, green: 0.93, blue: 0.85)
        case .night: Color(red: 0.13, green: 0.14, blue: 0.16)
        }
    }

    var foregroundColor: Color {
        switch self {
        case .paper: Color(red: 0.15, green: 0.16, blue: 0.18)
        case .warm: Color(red: 0.24, green: 0.19, blue: 0.13)
        case .night: Color(red: 0.84, green: 0.86, blue: 0.89)
        }
    }
}

public struct OnlineBookSite: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public var title: String
    public var urlString: String
    public var subtitle: String
    public var symbol: String

    public init(id: String? = nil, title: String, urlString: String, subtitle: String = "", symbol: String = "globe") {
        self.id = id ?? urlString
        self.title = title
        self.urlString = urlString
        self.subtitle = subtitle
        self.symbol = symbol
    }
}

public enum OnlineBookCatalog {
    public static let defaultSites: [OnlineBookSite] = [
        OnlineBookSite(
            id: "nlc-free",
            title: "国家数字图书馆（免费）",
            urlString: "https://read.nlc.cn/",
            subtitle: "国家图书馆公益免费数字资源与电子书",
            symbol: "building.columns.fill"
        ),
        OnlineBookSite(
            id: "libby-free",
            title: "Libby 图书馆借阅（免费）",
            urlString: "https://libbyapp.com/",
            subtitle: "绑定公共图书馆卡免费借阅正版电子书与有声书",
            symbol: "books.vertical.fill"
        ),
        OnlineBookSite(
            id: "standard-ebooks",
            title: "Standard Ebooks（免费精排）",
            urlString: "https://standardebooks.org/ebooks",
            subtitle: "开源公益高质量精排免费公版书（支持直接下载 EPUB）",
            symbol: "sparkles.rectangle.stack.fill"
        ),
        OnlineBookSite(
            id: "gutenberg",
            title: "古登堡公版书库（免费）",
            urlString: "https://www.gutenberg.org/",
            subtitle: "全球 7 万+ 免费公版名著，支持直接下载 TXT / EPUB",
            symbol: "book.closed.fill"
        ),
        OnlineBookSite(
            id: "weread",
            title: "微信读书（部分免费/会员）",
            urlString: "https://weread.qq.com/",
            subtitle: "扫码登录后可看免费书库或已购/会员书籍",
            symbol: "book.pages.fill"
        ),
        OnlineBookSite(
            id: "douban-read",
            title: "豆瓣阅读",
            urlString: "https://read.douban.com/",
            subtitle: "正版电子书、专栏与免费试读",
            symbol: "text.book.closed.fill"
        ),
    ]

    /// Original, copyright-safe thematic study guide summarizing publicly known milestones of Fei-Fei Li's career
    /// (zero verbatim excerpts from the book) so readers can grasp the arc from Chapter 4 onward via micro-cards or TTS.
    public static let builtInStudyGuideID = "guide-feifei-worlds"
    public static let builtInStudyGuideTitle = "《我看见的世界》原创脉络导览（免费可听）"
    public static let builtInStudyGuideText: String = """
    导览说明
    本导览为 100% 原创知识脉络梳理（基于公开学术与传记资料整理，不含原书版权正文），适合已经读到前几章、想用碎片时间快速串联全书核心思想的你。你可以直接点击上方「语音听书」戴耳机听完，或打开「桌面隐形微阅读条」逐段浏览。

    第一阶段 · 跨越太平洋与干洗店的少年时代（对应前几章回顾）
    李飞飞少年时期随父母从成都移民美国新泽西。面对语言障碍、经济拮据与家庭经营干洗店的繁重劳动，她在高中遇到亦师亦友的数学老师鲍勃，靠奖学金进入普林斯顿大学攻读物理。这一阶段奠定了她「在现实重压下依然守住科学好奇心」的人生底色。

    第二阶段 · 从物理转向视觉：为什么机器看不懂世界？（第 4–6 章核心主题）
    在普林斯顿接触物理学后，她逐渐意识到自己最着迷的问题不是宇宙宏大定律，而是「人类心智与视觉智能如何运作」。进入加州理工学院攻读博士期间，她跟随神经科学家与计算机视觉先驱，思考一个朴素却震撼的问题：三岁孩童瞥一眼就能认出猫、桌子与情绪，为什么当时最强的计算机却连一张日常照片都理解不了？

    第三阶段 · 豪赌「大数据」：ImageNet 的诞生（第 7–9 章核心主题）
    当时计算机视觉学界普遍迷信更复杂的手工算法模型，而李飞飞团队敏锐察觉到真正的瓶颈在于「视觉经验的匮乏」——就像人类孩子看过数以百万计的真实画面，算法却只在几百张玩具数据集上训练。她与团队决定构建覆盖数万类别、上千万张标注图像的 ImageNet，在资金匮乏、同行质疑的压力下，借力全球众包平台硬生生啃下了这座数据基石。

    第四阶段 · 2012 年的寒武纪大爆发：当 ImageNet 遇上深度学习（第 10–11 章核心主题）
    为了推动学界突破，团队发起了年度 ImageNet 大规模视觉识别挑战赛。2012 年，多伦多大学团队带着深度卷积神经网络 AlexNet 与 GPU 算力参赛，把错误率一举压低逾十个百分点。那一刻，「大规模标注数据 + 深度神经网络 + GPU 算力」三股力量合流，正式引爆了席卷全球的现代人工智能浪潮。

    第五阶段 · 走进产业与反思：以人为本的 AI（第 12 章至尾声核心主题）
    此后她短暂出任 Google Cloud 人工智能首席科学家，近距离看到技术落地医疗、制造等行业的巨大潜力，也直面算法偏见、隐私与就业冲击等伦理拷问。回到斯坦福后，她联合创立以人为本人工智能研究院（HAI），提出核心倡议：AI 不应只是追求指标极致的冰冷工具，而必须把人类的尊严、安全与福祉放在设计起点——这正是「我看见的世界」最终想传递的温度。

    延伸思考 · 给办公间隙的你
    读完这条脉络，不妨顺手记一条读书感悟：1）在你的工作领域里，有没有像当年的 ImageNet 一样「大家都忽略的基础设施难题」？2）当 AI 工具越来越普及，你最希望它替你分担什么、又最希望自己保留什么？如果想读完整中文或英文原版，可免费绑定当地公共图书馆卡到 Libby 或国家数字图书馆检索借阅。
    """

    public static func validatedHTTPSURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let comps = URLComponents(string: candidate),
              comps.scheme?.lowercased() == "https",
              let host = comps.host, !host.isEmpty,
              let url = comps.url else { return nil }
        return url
    }
}

public struct ReadingNote: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var bookTitle: String
    public var text: String
    public var createdAt: Date

    public init(id: UUID = UUID(), bookTitle: String, text: String, createdAt: Date = Date()) {
        self.id = id
        self.bookTitle = bookTitle
        self.text = text
        self.createdAt = createdAt
    }
}

public struct BookShelfItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var author: String
    public var totalPages: Int
    public var currentPage: Int
    public var onlineURL: String?
    public var localFilePath: String?
    public var inlineText: String?
    public var currentChunkIndex: Int
    public var totalChunks: Int
    public var lastReadAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        author: String = "",
        totalPages: Int = 360,
        currentPage: Int = 0,
        onlineURL: String? = nil,
        localFilePath: String? = nil,
        inlineText: String? = nil,
        currentChunkIndex: Int = 0,
        totalChunks: Int = 0,
        lastReadAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.totalPages = max(1, totalPages)
        self.currentPage = min(max(0, currentPage), max(1, totalPages))
        self.onlineURL = onlineURL
        self.localFilePath = localFilePath
        self.inlineText = inlineText
        self.currentChunkIndex = max(0, currentChunkIndex)
        self.totalChunks = max(0, totalChunks)
        self.lastReadAt = lastReadAt
    }

    public var hasMicroReaderContent: Bool {
        localFilePath != nil || (inlineText != nil && !inlineText!.isEmpty)
    }

    public var progressRatio: Double {
        if totalChunks > 0 {
            return min(max(Double(currentChunkIndex + 1) / Double(totalChunks), 0), 1)
        }
        return min(max(Double(currentPage) / Double(max(totalPages, 1)), 0), 1)
    }

    public var progressPercent: Int {
        Int((progressRatio * 100).rounded())
    }
}

public struct BookReaderStoreData: Codable, Equatable, Sendable {
    public var books: [BookShelfItem]
    public var customSites: [OnlineBookSite]
    public var notes: [ReadingNote]
    public var dailyGoalMinutes: Int
    public var todayMinutesByDay: [String: Int]
    public var theme: ReaderTheme
    public var fontSize: Double
    public var speechRate: Double
    public var activeOnlineURL: String

    public static let maxBooks = 50
    public static let maxNotes = 120

    public init(
        books: [BookShelfItem] = BookReaderStoreData.defaultBooks,
        customSites: [OnlineBookSite] = [],
        notes: [ReadingNote] = [],
        dailyGoalMinutes: Int = 15,
        todayMinutesByDay: [String: Int] = [:],
        theme: ReaderTheme = .warm,
        fontSize: Double = 16,
        speechRate: Double = 0.50,
        activeOnlineURL: String = OnlineBookCatalog.defaultSites[0].urlString
    ) {
        self.books = books
        self.customSites = customSites
        self.notes = notes
        self.dailyGoalMinutes = min(max(dailyGoalMinutes, 5), 180)
        self.todayMinutesByDay = todayMinutesByDay
        self.theme = theme
        self.fontSize = min(max(fontSize, 13), 26)
        self.speechRate = min(max(speechRate, 0.35), 0.70)
        self.activeOnlineURL = activeOnlineURL
    }

    public static var defaultBooks: [BookShelfItem] {
        let guideChunks = BookTextParser.splitIntoMicroChunks(OnlineBookCatalog.builtInStudyGuideText)
        return [
            BookShelfItem(
                title: OnlineBookCatalog.builtInStudyGuideTitle,
                author: "原创知识整理 · 零付费离线听书",
                totalPages: max(1, guideChunks.count),
                currentPage: 0,
                onlineURL: nil,
                localFilePath: nil,
                inlineText: OnlineBookCatalog.builtInStudyGuideText,
                currentChunkIndex: min(2, max(0, guideChunks.count - 1)),
                totalChunks: guideChunks.count,
                lastReadAt: Date(timeIntervalSince1970: 1_760_000_000)
            ),
            BookShelfItem(
                title: "我看见的世界",
                author: "李飞飞（Fei-Fei Li）",
                totalPages: 384,
                currentPage: 96,
                onlineURL: OnlineBookCatalog.defaultSites[1].urlString,
                localFilePath: nil,
                inlineText: nil,
                currentChunkIndex: 0,
                totalChunks: 0,
                lastReadAt: Date(timeIntervalSince1970: 1_760_000_000)
            )
        ]
    }

    /// Ensures existing users upgrading from Build 16 also receive the free built-in study guide automatically.
    @discardableResult
    public mutating func ensureBuiltInStudyGuide(now: Date = Date()) -> Bool {
        if books.contains(where: { $0.title == OnlineBookCatalog.builtInStudyGuideTitle }) {
            return false
        }
        let guideChunks = BookTextParser.splitIntoMicroChunks(OnlineBookCatalog.builtInStudyGuideText)
        let guide = BookShelfItem(
            title: OnlineBookCatalog.builtInStudyGuideTitle,
            author: "原创知识整理 · 零付费离线听书",
            totalPages: max(1, guideChunks.count),
            currentPage: 0,
            onlineURL: nil,
            localFilePath: nil,
            inlineText: OnlineBookCatalog.builtInStudyGuideText,
            currentChunkIndex: min(2, max(0, guideChunks.count - 1)),
            totalChunks: guideChunks.count,
            lastReadAt: now
        )
        books.insert(guide, at: 0)
        if activeOnlineURL.contains("weread.qq.com") {
            activeOnlineURL = OnlineBookCatalog.defaultSites[0].urlString
        }
        return true
    }

    public var allSites: [OnlineBookSite] {
        OnlineBookCatalog.defaultSites + customSites
    }

    public func readingMinutes(on date: Date, calendar: Calendar = .current) -> Int {
        todayMinutesByDay[Self.dayKey(for: date, calendar: calendar)] ?? 0
    }

    public func readingStreak(asOf date: Date, calendar: Calendar = .current) -> Int {
        var streak = 0
        var cursor = calendar.startOfDay(for: date)
        if readingMinutes(on: cursor, calendar: calendar) == 0 {
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = prev
        }
        while readingMinutes(on: cursor, calendar: calendar) > 0 {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    public mutating func recordReadingMinutes(_ minutes: Int, on date: Date = Date(), calendar: Calendar = .current) {
        guard minutes > 0 else { return }
        let key = Self.dayKey(for: date, calendar: calendar)
        todayMinutesByDay[key, default: 0] += minutes
        if todayMinutesByDay.count > 90 {
            let sortedKeys = todayMinutesByDay.keys.sorted()
            for old in sortedKeys.prefix(todayMinutesByDay.count - 90) {
                todayMinutesByDay.removeValue(forKey: old)
            }
        }
    }

    @discardableResult
    public mutating func addBook(title: String, author: String, totalPages: Int, onlineURL: String?, localFilePath: String?, inlineText: String? = nil, totalChunks: Int = 0, now: Date = Date()) -> BookShelfItem? {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return nil }
        if let path = localFilePath, let existingIdx = books.firstIndex(where: { $0.localFilePath == path }) {
            books[existingIdx].lastReadAt = now
            return books[existingIdx]
        }
        let validURL = onlineURL.flatMap { OnlineBookCatalog.validatedHTTPSURL($0)?.absoluteString }
        let cappedInline = inlineText.map { String($0.prefix(120_000)) }
        let item = BookShelfItem(
            title: String(cleanTitle.prefix(80)),
            author: String(author.trimmingCharacters(in: .whitespacesAndNewlines).prefix(50)),
            totalPages: totalPages,
            currentPage: 0,
            onlineURL: validURL,
            localFilePath: localFilePath,
            inlineText: cappedInline,
            currentChunkIndex: 0,
            totalChunks: totalChunks,
            lastReadAt: now
        )
        books.insert(item, at: 0)
        if books.count > Self.maxBooks { books = Array(books.prefix(Self.maxBooks)) }
        return item
    }

    public mutating func updateBookProgress(_ id: UUID, currentPage: Int? = nil, currentChunk: Int? = nil, totalChunks: Int? = nil, now: Date = Date()) {
        guard let idx = books.firstIndex(where: { $0.id == id }) else { return }
        if let p = currentPage {
            books[idx].currentPage = min(max(0, p), books[idx].totalPages)
        }
        if let tc = totalChunks {
            books[idx].totalChunks = max(0, tc)
        }
        if let c = currentChunk {
            let maxIdx = max(0, books[idx].totalChunks - 1)
            books[idx].currentChunkIndex = min(max(0, c), maxIdx)
        }
        books[idx].lastReadAt = now
    }

    public mutating func deleteBook(_ id: UUID) {
        books.removeAll { $0.id == id }
    }

    @discardableResult
    public mutating func addCustomSite(title: String, rawURL: String) -> OnlineBookSite? {
        guard let url = OnlineBookCatalog.validatedHTTPSURL(rawURL) else { return nil }
        let normalized = url.absoluteString
        if let existing = allSites.first(where: { $0.urlString == normalized }) { return existing }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let site = OnlineBookSite(
            title: cleanTitle.isEmpty ? (url.host ?? "自定义书站") : String(cleanTitle.prefix(40)),
            urlString: normalized,
            subtitle: url.host ?? "",
            symbol: "bookmark.fill"
        )
        customSites.insert(site, at: 0)
        if customSites.count > 20 { customSites = Array(customSites.prefix(20)) }
        return site
    }

    public mutating func deleteCustomSite(_ id: String) {
        customSites.removeAll { $0.id == id }
    }

    @discardableResult
    public mutating func addNote(bookTitle: String, text: String, now: Date = Date()) -> ReadingNote? {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let note = ReadingNote(bookTitle: bookTitle.isEmpty ? "读书笔记" : bookTitle, text: String(clean.prefix(1000)), createdAt: now)
        notes.insert(note, at: 0)
        if notes.count > Self.maxNotes { notes = Array(notes.prefix(Self.maxNotes)) }
        return note
    }

    public mutating func deleteNote(_ id: UUID) {
        notes.removeAll { $0.id == id }
    }

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 2026, c.month ?? 1, c.day ?? 1)
    }
}

/// Splits long book text into bite-sized micro-reading cards (180–340 chars) for effortless office reading.
public enum BookTextParser {
    public struct MicroChunk: Equatable, Sendable {
        public let index: Int
        public let chapterTitle: String
        public let body: String
    }

    public static func splitIntoMicroChunks(_ rawText: String, targetLength: Int = 260) -> [MicroChunk] {
        let normalized = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let paragraphs = normalized
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !paragraphs.isEmpty else { return [] }

        var chunks: [MicroChunk] = []
        var currentChapter = "正文"
        var buffer: [String] = []
        var bufferLen = 0
        let limit = max(120, targetLength)

        func flush() {
            guard !buffer.isEmpty else { return }
            chunks.append(MicroChunk(index: chunks.count, chapterTitle: currentChapter, body: buffer.joined(separator: "\n\n")))
            buffer.removeAll()
            bufferLen = 0
        }

        for para in paragraphs {
            if isChapterHeading(para) {
                flush()
                currentChapter = String(para.prefix(40))
                continue
            }
            if bufferLen > 0 && bufferLen + para.count > limit {
                flush()
            }
            if para.count > limit + 120 {
                // Split ultra-long paragraph on Chinese/English sentence punctuation
                for piece in splitLongParagraph(para, maxLen: limit) {
                    if bufferLen > 0 && bufferLen + piece.count > limit { flush() }
                    buffer.append(piece)
                    bufferLen += piece.count
                }
            } else {
                buffer.append(para)
                bufferLen += para.count
            }
        }
        flush()
        return chunks
    }

    public static func isChapterHeading(_ line: String) -> Bool {
        guard line.count <= 42 else { return false }
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("#") { return true }
        let prefixes = ["第", "Chapter ", "CHAPTER ", "序言", "前言", "引言", "楔子", "后记", "尾声", "番外"]
        if prefixes.contains(where: { trimmed.hasPrefix($0) }) {
            if trimmed.hasPrefix("第") {
                return trimmed.contains("章") || trimmed.contains("节") || trimmed.contains("回") || trimmed.contains("部")
            }
            return true
        }
        return false
    }

    public static func stripHTML(_ html: String) -> String {
        var text = html
        // Remove <script> and <style> blocks
        text = text.replacingOccurrences(of: "(?is)<(script|style)[^>]*>.*?</(script|style)>", with: "", options: .regularExpression)
        // Turn block tags into newlines
        text = text.replacingOccurrences(of: "(?i)</?(p|div|br|h[1-6]|li|section|article)[^>]*>", with: "\n", options: .regularExpression)
        // Strip remaining tags
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        // Decode common HTML entities
        let entities: [(String, String)] = [
            ("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
            ("&quot;", "\""), ("&#39;", "'"), ("&ldquo;", "“"), ("&rdquo;", "”"),
            ("&mdash;", "——"), ("&hellip;", "……")
        ]
        for (entity, replacement) in entities {
            text = text.replacingOccurrences(of: entity, with: replacement)
        }
        return text
    }

    public static func loadLocalBookText(path: String) -> String? {
        let url = URL(fileURLWithPath: path)
        let ext = url.pathExtension.lowercased()
        if ext == "epub" {
            return extractEPUBText(path: path)
        }
        if ext == "pdf" {
            guard let doc = PDFDocument(url: url), let raw = doc.string, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return raw
        }
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        if let utf8 = String(data: data, encoding: .utf8) { return utf8 }
        // Fallback to GB18030 for legacy Chinese TXT ebooks
        let gbEncoding = CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))
        if let gb = String(data: data, encoding: String.Encoding(rawValue: gbEncoding)) { return gb }
        return String(data: data, encoding: .utf16)
    }

    private static func extractEPUBText(path: String) -> String? {
        let listProc = Process()
        listProc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        listProc.arguments = ["-Z1", path]
        let listPipe = Pipe()
        listProc.standardOutput = listPipe
        listProc.standardError = Pipe()
        guard (try? listProc.run()) != nil else { return nil }
        listProc.waitUntilExit()
        guard listProc.terminationStatus == 0 else { return nil }
        let listOut = String(data: listPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let entries = listOut
            .components(separatedBy: .newlines)
            .filter {
                let lower = $0.lowercased()
                return (lower.hasSuffix(".xhtml") || lower.hasSuffix(".html") || lower.hasSuffix(".htm"))
                    && !lower.contains("nav.") && !lower.contains("toc.")
            }
            .sorted()
        guard !entries.isEmpty else { return nil }

        var combined: [String] = []
        for entry in entries.prefix(120) {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
            p.arguments = ["-p", path, entry]
            let out = Pipe()
            p.standardOutput = out
            p.standardError = Pipe()
            guard (try? p.run()) != nil else { continue }
            p.waitUntilExit()
            if p.terminationStatus == 0,
               let html = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) {
                let clean = stripHTML(html).trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty { combined.append(clean) }
            }
        }
        return combined.isEmpty ? nil : combined.joined(separator: "\n\n")
    }

    private static func splitLongParagraph(_ para: String, maxLen: Int) -> [String] {
        var result: [String] = []
        var current = ""
        for ch in para {
            current.append(ch)
            if current.count >= maxLen && ("。！？.!?；;".contains(ch) || current.count >= maxLen + 80) {
                result.append(current.trimmingCharacters(in: .whitespacesAndNewlines))
                current = ""
            }
        }
        if !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            result.append(current.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return result
    }
}

/// Offline macOS Chinese voice audiobook player for effortless "listen while working".
@MainActor
final class BookTTSController: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var isSpeaking = false
    private let synthesizer = AVSpeechSynthesizer()
    var onFinishedChunk: (() -> Void)?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, rate: Double) {
        stop()
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let utterance = AVSpeechUtterance(string: clean)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN") ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = Float(min(max(rate, 0.35), 0.70))
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stop() {
        if synthesizer.isSpeaking || synthesizer.isPaused {
            synthesizer.stopSpeaking(at: .immediate)
        }
        isSpeaking = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self, self.isSpeaking else { return }
            self.isSpeaking = false
            self.onFinishedChunk?()
        }
    }
}

/// Stealth single-line floating micro-reader ticker bar for reading 1-2 sentences at a time at the desk.
@MainActor
final class FloatingReaderBarController {
    private var panel: NSPanel?

    var isVisible: Bool { panel?.isVisible == true }

    func show(
        title: String,
        text: String,
        progressLabel: String,
        appearance: NSAppearance?,
        onPrev: @escaping () -> Void,
        onNext: @escaping () -> Void,
        onToggleSpeak: @escaping () -> Void,
        isSpeaking: Bool,
        onClose: @escaping () -> Void
    ) {
        let p: NSPanel
        if let existing = panel {
            p = existing
        } else {
            let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let width: CGFloat = min(760, screen.width - 80)
            let rect = NSRect(x: screen.midX - width / 2, y: screen.minY + 34, width: width, height: 54)
            let created = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel, .resizable], backing: .buffered, defer: false)
            created.level = .floating
            created.isOpaque = false
            created.backgroundColor = .clear
            created.hasShadow = true
            created.isMovableByWindowBackground = true
            created.hidesOnDeactivate = false
            created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            created.minSize = NSSize(width: 420, height: 48)
            panel = created
            p = created
        }
        p.appearance = appearance
        p.contentView = NSHostingView(rootView: FloatingReaderBarView(
            title: title,
            text: text,
            progressLabel: progressLabel,
            isSpeaking: isSpeaking,
            onPrev: onPrev,
            onNext: onNext,
            onToggleSpeak: onToggleSpeak,
            onClose: onClose
        ))
        p.orderFrontRegardless()
    }

    func dismiss() {
        panel?.orderOut(nil)
    }
}

private struct FloatingReaderBarView: View {
    let title: String
    let text: String
    let progressLabel: String
    let isSpeaking: Bool
    let onPrev: () -> Void
    let onNext: () -> Void
    let onToggleSpeak: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.teal)
                .lineLimit(1)
                .frame(maxWidth: 110, alignment: .leading)

            Text(text.replacingOccurrences(of: "\n", with: " "))
                .font(.system(size: 13))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(progressLabel)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)

            Button(action: onPrev) { Image(systemName: "chevron.left").font(.caption) }.buttonStyle(.bordered).controlSize(.mini)
            Button(action: onNext) { Image(systemName: "chevron.right").font(.caption) }.buttonStyle(.bordered).controlSize(.mini)
            Button(action: onToggleSpeak) {
                Image(systemName: isSpeaking ? "speaker.wave.2.fill" : "headphones").font(.caption)
            }.buttonStyle(.bordered).tint(isSpeaking ? .teal : .secondary).controlSize(.mini).help("语音听书")
            Button(action: onClose) { Image(systemName: "xmark").font(.caption2) }.buttonStyle(.plain).help("收起隐形阅读条")
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.primary.opacity(0.12), lineWidth: 1))
    }
}

/// Embedded persistent-session HTTPS web reader for official platforms (WeRead, Douban Read, Dedao, etc.).
struct OnlineBookWebView: NSViewRepresentable {
    let urlString: String
    let zoomScale: Double
    let reloadToken: Int
    let backToken: Int
    let forwardToken: Int
    let onURLChanged: (String) -> Void

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var lastLoadedURL: String = ""
        var lastReloadToken: Int = 0
        var lastBackToken: Int = 0
        var lastForwardToken: Int = 0
        let onURLChanged: (String) -> Void

        init(onURLChanged: @escaping (String) -> Void) {
            self.onURLChanged = onURLChanged
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if let current = webView.url?.absoluteString {
                lastLoadedURL = current
                onURLChanged(current)
            }
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if navigationAction.targetFrame == nil,
               let url = navigationAction.request.url,
               url.scheme?.lowercased() == "https" {
                webView.load(navigationAction.request)
            }
            return nil
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
            if let scheme = navigationAction.request.url?.scheme?.lowercased(),
               scheme == "https" || scheme == "about" {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onURLChanged: onURLChanged) }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"
        webView.allowsBackForwardNavigationGestures = true
        if let url = OnlineBookCatalog.validatedHTTPSURL(urlString) {
            context.coordinator.lastLoadedURL = url.absoluteString
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        webView.pageZoom = zoomScale
        if reloadToken != context.coordinator.lastReloadToken {
            context.coordinator.lastReloadToken = reloadToken
            webView.reload()
            return
        }
        if backToken != context.coordinator.lastBackToken {
            context.coordinator.lastBackToken = backToken
            if webView.canGoBack { webView.goBack() }
            return
        }
        if forwardToken != context.coordinator.lastForwardToken {
            context.coordinator.lastForwardToken = forwardToken
            if webView.canGoForward { webView.goForward() }
            return
        }
        if let url = OnlineBookCatalog.validatedHTTPSURL(urlString),
           url.absoluteString != context.coordinator.lastLoadedURL {
            context.coordinator.lastLoadedURL = url.absoluteString
            webView.load(URLRequest(url: url))
        }
    }
}
