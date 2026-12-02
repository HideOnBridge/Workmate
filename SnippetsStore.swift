import Foundation

public enum SnippetCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case work
    case email
    case dev
    case personal

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .work: "汇报与办公"
        case .email: "沟通与邮件"
        case .dev: "开发与指令"
        case .personal: "常用信息"
        }
    }
    public var symbol: String {
        switch self {
        case .work: "doc.text"
        case .email: "envelope"
        case .dev: "terminal"
        case .personal: "person.text.rectangle"
        }
    }
}

public struct TextSnippet: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var shortcut: String
    public var body: String
    public var category: SnippetCategory
    public var pinned: Bool
    public var usageCount: Int
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        shortcut: String,
        body: String,
        category: SnippetCategory = .work,
        pinned: Bool = false,
        usageCount: Int = 0,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.shortcut = shortcut
        self.body = body
        self.category = category
        self.pinned = pinned
        self.usageCount = usageCount
        self.updatedAt = updatedAt
    }
}

/// Renders dynamic template variables such as {{date}}, {{time}}, {{weekday}}, {{datetime}}, {{year}}, and {{clipboard}}.
public enum SnippetRenderer {
    private static let chineseWeekdays = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]

    public static func render(
        _ template: String,
        now: Date = Date(),
        calendar: Calendar = .current,
        clipboard: String? = nil
    ) -> String {
        let comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: now)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        let hour = comps.hour ?? 0
        let minute = comps.minute ?? 0
        let wdIndex = max(0, min(6, (comps.weekday ?? 1) - 1))

        let dateStr = String(format: "%04d-%02d-%02d", year, month, day)
        let timeStr = String(format: "%02d:%02d", hour, minute)
        let dateTimeStr = "\(dateStr) \(timeStr)"
        let weekdayStr = chineseWeekdays[wdIndex]
        let clipStr = clipboard ?? ""

        return template
            .replacingOccurrences(of: "{{datetime}}", with: dateTimeStr)
            .replacingOccurrences(of: "{{date}}", with: dateStr)
            .replacingOccurrences(of: "{{time}}", with: timeStr)
            .replacingOccurrences(of: "{{weekday}}", with: weekdayStr)
            .replacingOccurrences(of: "{{year}}", with: String(year))
            .replacingOccurrences(of: "{{clipboard}}", with: clipStr)
    }

    public static func normalizeShortcut(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let collapsed = trimmed.replacingOccurrences(of: " ", with: "")
        return collapsed.hasPrefix("/") ? String(collapsed.prefix(20)) : "/" + String(collapsed.prefix(19))
    }
}

public struct SnippetsStoreData: Codable, Equatable, Sendable {
    public var snippets: [TextSnippet]
    public static let maxSnippets = 150

    public init(snippets: [TextSnippet] = SnippetsStoreData.defaultSnippets) {
        self.snippets = snippets
    }

    public static var defaultSnippets: [TextSnippet] {
        let now = Date(timeIntervalSince1970: 1_760_000_000)
        return [
            TextSnippet(
                title: "每日工作日报",
                shortcut: "/rb",
                body: "【工作日报 · {{date}} {{weekday}}】\n1. 今日完成：\n- \n2. 推进中：\n- \n3. 明日计划：\n- \n4. 需协调事项：无",
                category: .work,
                pinned: true,
                updatedAt: now
            ),
            TextSnippet(
                title: "会议纪要框架",
                shortcut: "/hy",
                body: "【会议纪要】{{datetime}}\n参会人：\n核心结论：\n1. \n待办 Action Items：\n- [ ] 负责人 / 截止时间",
                category: .work,
                pinned: false,
                updatedAt: now
            ),
            TextSnippet(
                title: "礼貌确认邮件回复",
                shortcut: "/yj",
                body: "您好，\n\n邮件已收到，感谢同步！这边会按约定推进，如有进展第一时间反馈给您。\n\n祝工作顺利！",
                category: .email,
                pinned: false,
                updatedAt: now
            ),
            TextSnippet(
                title: "Git 状态与分支速查",
                shortcut: "/git",
                body: "git status -sb && git log --oneline -n 8",
                category: .dev,
                pinned: false,
                updatedAt: now
            ),
            TextSnippet(
                title: "带剪贴板引用回复",
                shortcut: "/ref",
                body: "关于「{{clipboard}}」（{{date}} {{time}}），我这边确认如下：\n",
                category: .personal,
                pinned: false,
                updatedAt: now
            )
        ]
    }

    @discardableResult
    public mutating func add(
        title: String,
        shortcut: String,
        body: String,
        category: SnippetCategory,
        now: Date = Date()
    ) -> TextSnippet? {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, !cleanBody.isEmpty else { return nil }
        let normShortcut = SnippetRenderer.normalizeShortcut(shortcut)
        let item = TextSnippet(
            title: String(cleanTitle.prefix(60)),
            shortcut: normShortcut,
            body: String(cleanBody.prefix(4000)),
            category: category,
            pinned: false,
            usageCount: 0,
            updatedAt: now
        )
        snippets.insert(item, at: 0)
        if snippets.count > Self.maxSnippets {
            snippets = Array(snippets.prefix(Self.maxSnippets))
        }
        return item
    }

    public mutating func update(_ snippet: TextSnippet, now: Date = Date()) {
        guard let idx = snippets.firstIndex(where: { $0.id == snippet.id }) else { return }
        var updated = snippet
        updated.title = String(snippet.title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        updated.shortcut = SnippetRenderer.normalizeShortcut(snippet.shortcut)
        updated.body = String(snippet.body.prefix(4000))
        updated.updatedAt = now
        snippets[idx] = updated
    }

    public mutating func delete(_ id: UUID) {
        snippets.removeAll { $0.id == id }
    }

    public mutating func togglePin(_ id: UUID) {
        guard let idx = snippets.firstIndex(where: { $0.id == id }) else { return }
        snippets[idx].pinned.toggle()
    }

    public mutating func markUsed(_ id: UUID, now: Date = Date()) {
        guard let idx = snippets.firstIndex(where: { $0.id == id }) else { return }
        snippets[idx].usageCount += 1
        snippets[idx].updatedAt = now
    }

    public func filtered(query: String, category: SnippetCategory? = nil) -> [TextSnippet] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return snippets
            .filter { item in
                if let category, item.category != category { return false }
                guard !q.isEmpty else { return true }
                return item.title.localizedCaseInsensitiveContains(q)
                    || item.shortcut.localizedCaseInsensitiveContains(q)
                    || item.body.localizedCaseInsensitiveContains(q)
            }
            .sorted { lhs, rhs in
                if lhs.pinned != rhs.pinned { return lhs.pinned }
                if lhs.usageCount != rhs.usageCount { return lhs.usageCount > rhs.usageCount }
                return lhs.updatedAt > rhs.updatedAt
            }
    }
}
