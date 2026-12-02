import Combine
import SwiftUI
import UniformTypeIdentifiers

enum BookReaderMode: String, CaseIterable, Identifiable {
    case micro = "微阅读 & 语音听书"
    case online = "免费图书馆 / 在线书城"
    case shelf = "书架与打卡笔记"

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .micro: "headphones"
        case .online: "building.columns"
        case .shelf: "books.vertical"
        }
    }
}

/// V6.0 Online & Micro-Reading Workspace tailored for finishing books in effortless office fragments.
struct BookReaderWorkspaceView: View {
    @EnvironmentObject private var store: WorkmateStore
    let onBossEscape: () -> Void

    @State private var mode: BookReaderMode = .micro
    @State private var urlDraft: String = ""
    @State private var zoomScale: Double = 1.0
    @State private var reloadToken = 0
    @State private var backToken = 0
    @State private var forwardToken = 0
    @State private var isReadingTimerActive = true
    @State private var minuteTicker = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    // Local micro-reader state
    @State private var activeLocalBookID: UUID?
    @State private var loadedChunks: [BookTextParser.MicroChunk] = []

    // Sheets & forms
    @State private var showingAddBook = false
    @State private var showingPasteText = false
    @State private var pasteTitle = ""
    @State private var pasteBody = ""
    @State private var newBookTitle = ""
    @State private var newBookAuthor = ""
    @State private var newBookPages = 350
    @State private var newBookURL = ""
    @State private var noteDraft = ""

    private var todayMinutes: Int {
        store.bookReaderData.readingMinutes(on: store.now, calendar: store.schedule.calendar)
    }

    private var streakDays: Int {
        store.bookReaderData.readingStreak(asOf: store.now, calendar: store.schedule.calendar)
    }

    private var activeLocalBook: BookShelfItem? {
        if let id = activeLocalBookID,
           let found = store.bookReaderData.books.first(where: { $0.id == id && $0.hasMicroReaderContent }) {
            return found
        }
        return store.bookReaderData.books.first(where: { $0.hasMicroReaderContent })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            topHeaderBar

            switch mode {
            case .online: onlineReaderSection
            case .micro: microReaderSection
            case .shelf: shelfAndNotesSection
            }
        }
        .onAppear {
            if urlDraft.isEmpty { urlDraft = store.bookReaderData.activeOnlineURL }
            loadActiveLocalBookIfNeeded()
        }
        .onReceive(minuteTicker) { _ in
            if isReadingTimerActive && NSApp.isActive {
                store.recordBookReadingMinutes(1)
            }
        }
        .sheet(isPresented: $showingAddBook) { addBookSheet }
        .sheet(isPresented: $showingPasteText) { pasteTextSheet }
    }

    // MARK: - Top Header Bar

    private var topHeaderBar: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                ForEach(BookReaderMode.allCases) { tab in
                    let active = mode == tab
                    Button { mode = tab } label: {
                        Label(tab.rawValue, systemImage: tab.symbol)
                            .font(.system(size: 13, weight: active ? .semibold : .regular))
                            .padding(.horizontal, 13).padding(.vertical, 8)
                            .background(active ? Color.teal : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(active ? .white : .primary)
                    }.buttonStyle(.plain)
                }

                Spacer()

                Button {
                    store.stopBookSpeech()
                    store.dismissFloatingReaderBar()
                    onBossEscape()
                } label: {
                    Label("老板键", systemImage: "shield.lefthalf.filled")
                }
                .buttonStyle(.bordered)
                .tint(.orange)
                .keyboardShortcut("b", modifiers: [.command])
                .help("立刻暂停听书、隐藏悬浮阅读条并切回「今日」工作页（⌘B）")
            }

            // Daily micro-reading habit progress strip
            HStack(spacing: 14) {
                Image(systemName: "flame.fill").foregroundStyle(todayMinutes >= store.bookReaderData.dailyGoalMinutes ? .orange : .teal)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("今日微阅读 \(todayMinutes) / \(store.bookReaderData.dailyGoalMinutes) 分钟")
                            .font(.caption.weight(.semibold)).monospacedDigit()
                        if streakDays > 0 {
                            Text("连续 \(streakDays) 天").font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6).padding(.vertical, 2)
                                .background(Color.orange.opacity(0.14), in: Capsule())
                                .foregroundStyle(.orange)
                        }
                    }
                    ProgressView(value: min(Double(todayMinutes) / Double(max(store.bookReaderData.dailyGoalMinutes, 1)), 1))
                        .tint(.teal)
                        .frame(maxWidth: 260)
                }
                Spacer()
                Button("+5 分钟打卡") {
                    store.recordBookReadingMinutes(5)
                    store.feedback = "太棒了！今日阅读已累计 \(store.bookReaderData.readingMinutes(on: store.now, calendar: store.schedule.calendar)) 分钟"
                }.buttonStyle(.bordered).controlSize(.small)
                Menu("每日目标") {
                    ForEach([5, 10, 15, 20, 30, 45], id: \.self) { m in
                        Button("\(m) 分钟 / 天") { store.setBookDailyGoal(m) }
                    }
                }.controlSize(.small)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: - 1. Embedded Online Book Reader (WeRead / Douban / Dedao / Custom HTTPS)

    private var onlineReaderSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Quick platform pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.bookReaderData.allSites) { site in
                        let selected = store.bookReaderData.activeOnlineURL == site.urlString
                        Button {
                            urlDraft = site.urlString
                            store.setActiveOnlineBookURL(site.urlString)
                        } label: {
                            Label(site.title, systemImage: site.symbol)
                                .font(.caption.weight(selected ? .semibold : .regular))
                                .padding(.horizontal, 11).padding(.vertical, 6)
                                .background(selected ? Color.teal.opacity(0.16) : Color(nsColor: .controlBackgroundColor), in: Capsule())
                                .foregroundStyle(selected ? .teal : .primary)
                        }.buttonStyle(.plain)
                    }
                }
            }

            // Browser control bar
            HStack(spacing: 8) {
                Button { backToken += 1 } label: { Image(systemName: "chevron.left") }.buttonStyle(.bordered).controlSize(.small).help("后退")
                Button { forwardToken += 1 } label: { Image(systemName: "chevron.right") }.buttonStyle(.bordered).controlSize(.small).help("前进")
                Button { reloadToken += 1 } label: { Image(systemName: "arrow.clockwise") }.buttonStyle(.bordered).controlSize(.small).help("刷新")

                TextField("输入正版在线阅读 HTTPS 网址并回车…", text: $urlDraft)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12.5))
                    .onSubmit { navigateToDraft() }

                Button("前往") { navigateToDraft() }.buttonStyle(.borderedProminent).tint(.teal).controlSize(.small)

                Button {
                    store.bookmarkCurrentOnlineSite(title: "", urlString: urlDraft)
                } label: {
                    Image(systemName: "bookmark.fill")
                }.buttonStyle(.bordered).controlSize(.small).help("收藏当前网址到快捷栏")

                Button { zoomScale = max(0.7, zoomScale - 0.1) } label: { Image(systemName: "textformat.size.smaller") }.buttonStyle(.bordered).controlSize(.small).help("缩小字号")
                Button { zoomScale = min(1.6, zoomScale + 0.1) } label: { Image(systemName: "textformat.size.larger") }.buttonStyle(.bordered).controlSize(.small).help("放大字号")

                Button {
                    if let url = OnlineBookCatalog.validatedHTTPSURL(store.bookReaderData.activeOnlineURL) {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Image(systemName: "safari")
                }.buttonStyle(.bordered).controlSize(.small).help("在系统浏览器中打开")
            }

            OnlineBookWebView(
                urlString: store.bookReaderData.activeOnlineURL,
                zoomScale: zoomScale,
                reloadToken: reloadToken,
                backToken: backToken,
                forwardToken: forwardToken,
                onURLChanged: { newURL in
                    urlDraft = newURL
                    store.setActiveOnlineBookURL(newURL)
                }
            )
            .frame(minHeight: 540, maxHeight: 620)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.1)))

            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill").foregroundStyle(.teal)
                Text("免费借阅提示：国家数字图书馆与 Libby（绑定当地免费公共图书馆卡）可免费借阅正版电子书/有声书；如果你已有 PDF / EPUB / TXT，直接切到左侧「微阅读 & 语音听书」免费导入。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.teal.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: - 2. Local Micro-Reader + Offline Audiobook TTS + Stealth Ticker Bar

    private var microReaderSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Button { importLocalEbook() } label: {
                    Label("导入 PDF / EPUB / TXT", systemImage: "doc.badge.plus")
                }.buttonStyle(.borderedProminent).tint(.teal)

                Button { showingPasteText = true } label: {
                    Label("粘贴文章转听书", systemImage: "doc.on.clipboard")
                }.buttonStyle(.bordered)

                if let book = activeLocalBook, !loadedChunks.isEmpty {
                    let chunkIndex = min(book.currentChunkIndex, loadedChunks.count - 1)

                    Button {
                        if store.isBookSpeaking {
                            store.stopBookSpeech()
                        } else {
                            store.speakBookChunk(bookID: book.id, chunks: loadedChunks, startIndex: chunkIndex)
                        }
                    } label: {
                        Label(store.isBookSpeaking ? "暂停听书" : "语音听书", systemImage: store.isBookSpeaking ? "pause.circle.fill" : "headphones")
                    }.buttonStyle(.borderedProminent).tint(store.isBookSpeaking ? .orange : .indigo)

                    Button {
                        store.toggleFloatingReaderBar(book: book, chunks: loadedChunks)
                    } label: {
                        Label(store.isFloatingReaderBarVisible ? "收起隐形条" : "桌面隐形条", systemImage: "rectangle.bottomthird.inset.filled")
                    }.buttonStyle(.bordered).tint(.teal)

                    Spacer()

                    Picker("底色", selection: Binding(
                        get: { store.bookReaderData.theme },
                        set: { store.setBookTheme($0) }
                    )) {
                        ForEach(ReaderTheme.allCases) { t in Text(t.title).tag(t) }
                    }.labelsHidden().pickerStyle(.segmented).frame(width: 195)

                    Menu("字号 \(Int(store.bookReaderData.fontSize))") {
                        ForEach([14, 16, 18, 20, 22, 24], id: \.self) { size in
                            Button("\(size) pt") { store.setBookFontSize(Double(size)) }
                        }
                    }

                    Menu("语速") {
                        Button("慢速 (0.8×)") { store.setBookSpeechRate(0.42) }
                        Button("标准 (1.0×)") { store.setBookSpeechRate(0.50) }
                        Button("轻快 (1.2×)") { store.setBookSpeechRate(0.57) }
                        Button("倍速 (1.4×)") { store.setBookSpeechRate(0.64) }
                    }
                } else {
                    Spacer()
                }
            }

            if let book = activeLocalBook, !loadedChunks.isEmpty {
                let idx = min(book.currentChunkIndex, loadedChunks.count - 1)
                let chunk = loadedChunks[idx]
                let localBooks = store.bookReaderData.books.filter { $0.hasMicroReaderContent }

                if localBooks.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(localBooks) { b in
                                let sel = b.id == book.id
                                Button {
                                    activeLocalBookID = b.id
                                    loadChunks(for: b)
                                } label: {
                                    Text("\(b.title) (\(b.progressPercent)%)")
                                        .font(.caption.weight(sel ? .semibold : .regular))
                                        .padding(.horizontal, 10).padding(.vertical, 5)
                                        .background(sel ? Color.teal : Color(nsColor: .controlBackgroundColor), in: Capsule())
                                        .foregroundStyle(sel ? .white : .primary)
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Bite-sized Micro-Reading Card
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(book.title).font(.headline).foregroundStyle(store.bookReaderData.theme.foregroundColor)
                            Text(chunk.chapterTitle).font(.caption).foregroundStyle(store.bookReaderData.theme.foregroundColor.opacity(0.65))
                        }
                        Spacer()
                        Text("第 \(idx + 1) / \(loadedChunks.count) 段 · \(book.progressPercent)%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(store.bookReaderData.theme.foregroundColor.opacity(0.7))
                    }

                    Divider().overlay(store.bookReaderData.theme.foregroundColor.opacity(0.15))

                    ScrollView {
                        Text(chunk.body)
                            .font(.system(size: store.bookReaderData.fontSize))
                            .lineSpacing(8)
                            .foregroundStyle(store.bookReaderData.theme.foregroundColor)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: 280, maxHeight: 360)

                    HStack(spacing: 12) {
                        Button {
                            stepLocalChunk(book: book, delta: -1)
                        } label: {
                            Label("上一段", systemImage: "chevron.left")
                        }.buttonStyle(.bordered).disabled(idx <= 0)

                        Slider(
                            value: Binding(
                                get: { Double(idx) },
                                set: { newVal in
                                    let target = Int(newVal.rounded())
                                    store.updateBookProgress(book.id, currentChunk: target, totalChunks: loadedChunks.count)
                                    if store.isFloatingReaderBarVisible {
                                        store.refreshFloatingReaderBar(bookID: book.id, chunks: loadedChunks)
                                    }
                                }
                            ),
                            in: 0...Double(max(loadedChunks.count - 1, 1))
                        ).tint(.teal)

                        Button {
                            stepLocalChunk(book: book, delta: 1)
                        } label: {
                            Label("下一段", systemImage: "chevron.right")
                        }.buttonStyle(.borderedProminent).tint(.teal).disabled(idx >= loadedChunks.count - 1)
                    }
                }
                .padding(24)
                .background(store.bookReaderData.theme.backgroundColor, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.primary.opacity(0.1)))
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "headphones.circle.fill").font(.system(size: 46)).foregroundStyle(.teal)
                    Text("不爱看大段密密麻麻的字？试试「碎片微阅读 + 语音听书」").font(.system(size: 17, weight: .semibold))
                    Text("导入你本机的 .txt / .epub / .md 电子书后，Workmate 会自动拆成 260 字轻松小卡片，支持 macOS 离线中文朗读听书，还能弹出单行「桌面隐形微阅读条」边歇边看。")
                        .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 500)
                    HStack(spacing: 12) {
                        Button { importLocalEbook() } label: {
                            Label("导入本地电子书", systemImage: "folder.badge.plus")
                        }.buttonStyle(.borderedProminent).tint(.teal).controlSize(.large)
                        Button { mode = .online } label: {
                            Label("先用微信读书在线看", systemImage: "globe")
                        }.buttonStyle(.bordered).controlSize(.large)
                    }
                }
                .padding(36)
                .frame(maxWidth: .infinity, minHeight: 330)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    // MARK: - 3. Bookshelf Progress & Reading Notes

    private var shelfAndNotesSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Label("我的在读书架", systemImage: "books.vertical.fill").font(.headline)
                Spacer()
                Button { showingAddBook = true } label: {
                    Label("添加一本书", systemImage: "plus")
                }.buttonStyle(.borderedProminent).tint(.teal)
            }

            VStack(spacing: 12) {
                ForEach(store.bookReaderData.books) { book in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 8) {
                                    Text("《\(book.title)》").font(.system(size: 16, weight: .bold))
                                    if !book.author.isEmpty {
                                        Text(book.author).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Text(book.totalChunks > 0
                                     ? "本地微阅读进度：第 \(book.currentChunkIndex + 1) / \(book.totalChunks) 段（\(book.progressPercent)%）"
                                     : "纸质/在线进度：第 \(book.currentPage) / \(book.totalPages) 页（\(book.progressPercent)%）")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let url = book.onlineURL {
                                Button {
                                    urlDraft = url
                                    store.setActiveOnlineBookURL(url)
                                    mode = .online
                                } label: {
                                    Label("在线续读", systemImage: "globe")
                                }.buttonStyle(.borderedProminent).tint(.teal).controlSize(.small)
                            }
                            if book.hasMicroReaderContent {
                                Button {
                                    activeLocalBookID = book.id
                                    loadChunks(for: book)
                                    mode = .micro
                                } label: {
                                    Label("微阅读 / 听书", systemImage: "headphones")
                                }.buttonStyle(.bordered).controlSize(.small)
                            }
                            Button { store.deleteBook(book.id) } label: {
                                Image(systemName: "trash").foregroundStyle(.secondary)
                            }.buttonStyle(.borderless)
                        }

                        ProgressView(value: book.progressRatio).tint(.teal)

                        if book.totalChunks == 0 {
                            HStack(spacing: 10) {
                                Text("更新已读页码：").font(.caption).foregroundStyle(.secondary)
                                Stepper("第 \(book.currentPage) 页", value: Binding(
                                    get: { book.currentPage },
                                    set: { store.updateBookProgress(book.id, currentPage: $0) }
                                ), in: 0...book.totalPages, step: 5).font(.caption)
                                Spacer()
                                Button("+10 页") {
                                    store.updateBookProgress(book.id, currentPage: book.currentPage + 10)
                                }.buttonStyle(.bordered).controlSize(.mini)
                            }
                        }
                    }
                    .padding(16)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                }
            }

            // Reading Notes & Quotes
            VStack(alignment: .leading, spacing: 12) {
                Label("读书摘录与随手感悟", systemImage: "quote.bubble.fill").font(.headline)
                HStack(spacing: 8) {
                    TextField("记一句触动你的金句或想法（回车保存）…", text: $noteDraft)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { saveNote() }
                    Button("记录摘录") { saveNote() }
                        .buttonStyle(.borderedProminent).tint(.teal)
                        .disabled(noteDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if store.bookReaderData.notes.isEmpty {
                    Text("每读完一小节顺手记一句话，能让你对《我看见的世界》这类传记更有代入感。").font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(store.bookReaderData.notes) { note in
                        HStack(alignment: .top, spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(note.text).font(.system(size: 13.5)).textSelection(.enabled)
                                Text("《\(note.bookTitle)》· \(note.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("存到便签") {
                                store.addDirectQuickNote("【读书摘录 · \(note.bookTitle)】\n\(note.text)")
                            }.buttonStyle(.bordered).controlSize(.mini)
                            Button { store.deleteBookNote(note.id) } label: {
                                Image(systemName: "trash").font(.caption).foregroundStyle(.secondary)
                            }.buttonStyle(.borderless)
                        }
                        .padding(12)
                        .background(Color(nsColor: .textBackgroundColor).opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .padding(16)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    // MARK: - Helpers

    private var addBookSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("添加到我的在读书架").font(.headline)
                Spacer()
                Button { showingAddBook = false } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
            }
            TextField("书名（例如：我看见的世界）", text: $newBookTitle).textFieldStyle(.roundedBorder)
            TextField("作者（可选）", text: $newBookAuthor).textFieldStyle(.roundedBorder)
            Stepper("总页数：\(newBookPages) 页", value: $newBookPages, in: 20...3000, step: 10)
            TextField("在线阅读链接（可选 HTTPS，例如微信读书单书链接）", text: $newBookURL).textFieldStyle(.roundedBorder)
            HStack {
                Spacer()
                Button("取消") { showingAddBook = false }.buttonStyle(.bordered)
                Button("加入书架") {
                    store.addBookToShelf(title: newBookTitle, author: newBookAuthor, totalPages: newBookPages, onlineURL: newBookURL.isEmpty ? nil : newBookURL, localFilePath: nil)
                    newBookTitle = ""
                    newBookAuthor = ""
                    newBookURL = ""
                    showingAddBook = false
                }.buttonStyle(.borderedProminent).tint(.teal)
                    .disabled(newBookTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 440)
        .preferredColorScheme(store.appearance.colorScheme)
    }

    private var pasteTextSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("粘贴文章或文本，一键拆成微阅读卡片 + 语音听书", systemImage: "doc.on.clipboard").font(.headline)
                Spacer()
                Button { showingPasteText = false } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
            }
            TextField("标题（例如：第 4 章长文笔记 / 深度书评）", text: $pasteTitle).textFieldStyle(.roundedBorder)
            TextEditor(text: $pasteBody)
                .font(.system(size: 13))
                .frame(height: 190)
                .padding(6)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12)))
            HStack {
                Button("直接粘贴剪贴板") {
                    if let str = NSPasteboard.general.string(forType: .string) { pasteBody = str }
                }.buttonStyle(.bordered)
                Spacer()
                Button("取消") { showingPasteText = false }.buttonStyle(.bordered)
                Button("开始微阅读 / 听书") {
                    let chunks = BookTextParser.splitIntoMicroChunks(pasteBody)
                    guard !chunks.isEmpty else {
                        store.feedback = "请先粘贴正文内容"
                        return
                    }
                    let resolvedTitle = pasteTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "随手微阅读文章" : pasteTitle
                    if let book = store.addBookToShelf(title: resolvedTitle, author: "粘贴长文", totalPages: chunks.count, onlineURL: nil, localFilePath: nil, inlineText: pasteBody, totalChunks: chunks.count) {
                        activeLocalBookID = book.id
                        loadedChunks = chunks
                        mode = .micro
                        pasteTitle = ""
                        pasteBody = ""
                        showingPasteText = false
                        store.feedback = "已拆分为 \(chunks.count) 张微卡片，可直接阅读或听书"
                    }
                }.buttonStyle(.borderedProminent).tint(.teal)
                    .disabled(pasteBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 520)
        .preferredColorScheme(store.appearance.colorScheme)
    }

    private func navigateToDraft() {
        if let valid = OnlineBookCatalog.validatedHTTPSURL(urlDraft) {
            urlDraft = valid.absoluteString
            store.setActiveOnlineBookURL(valid.absoluteString)
        } else {
            store.feedback = "请输入有效的 https:// 在线阅读网址"
        }
    }

    private func saveNote() {
        let bookTitle = store.bookReaderData.books.first?.title ?? "我看见的世界"
        store.addBookNote(bookTitle: bookTitle, text: noteDraft)
        noteDraft = ""
    }

    private func importLocalEbook() {
        let panel = NSOpenPanel()
        panel.title = "选择本地电子书（支持 PDF / EPUB / TXT / Markdown）"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.pdf, .plainText, UTType(filenameExtension: "epub") ?? .data, UTType(filenameExtension: "md") ?? .plainText]
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task { @MainActor in
                guard let text = BookTextParser.loadLocalBookText(path: url.path) else {
                    store.feedback = "无法提取该文件文字（若为扫描图片型 PDF 需先 OCR）"
                    return
                }
                let chunks = BookTextParser.splitIntoMicroChunks(text)
                guard !chunks.isEmpty else {
                    store.feedback = "该文件中未提取到正文内容"
                    return
                }
                let title = url.deletingPathExtension().lastPathComponent
                if let book = store.addBookToShelf(title: title, author: "本地电子书", totalPages: max(1, chunks.count), onlineURL: nil, localFilePath: url.path, inlineText: nil, totalChunks: chunks.count) {
                    activeLocalBookID = book.id
                    loadedChunks = chunks
                    mode = .micro
                    store.feedback = "已导入《\(title)》，共拆分为 \(chunks.count) 张微阅读卡片"
                }
            }
        }
    }

    private func loadActiveLocalBookIfNeeded() {
        guard loadedChunks.isEmpty, let book = activeLocalBook else { return }
        activeLocalBookID = book.id
        loadChunks(for: book)
    }

    private func loadChunks(for book: BookShelfItem) {
        let text: String?
        if let inline = book.inlineText, !inline.isEmpty {
            text = inline
        } else if let path = book.localFilePath {
            text = BookTextParser.loadLocalBookText(path: path)
        } else {
            text = nil
        }
        guard let text else {
            loadedChunks = []
            return
        }
        loadedChunks = BookTextParser.splitIntoMicroChunks(text)
        if !loadedChunks.isEmpty && book.totalChunks != loadedChunks.count {
            store.updateBookProgress(book.id, totalChunks: loadedChunks.count)
        }
    }

    private func stepLocalChunk(book: BookShelfItem, delta: Int) {
        guard !loadedChunks.isEmpty else { return }
        let next = min(max(0, book.currentChunkIndex + delta), loadedChunks.count - 1)
        store.updateBookProgress(book.id, currentChunk: next, totalChunks: loadedChunks.count)
        if store.isFloatingReaderBarVisible {
            store.refreshFloatingReaderBar(bookID: book.id, chunks: loadedChunks)
        }
        if store.isBookSpeaking {
            store.speakBookChunk(bookID: book.id, chunks: loadedChunks, startIndex: next)
        }
    }
}
