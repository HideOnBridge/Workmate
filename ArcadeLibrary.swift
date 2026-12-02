import AppKit
import SwiftUI

struct ArcadeGame: Codable, Identifiable {
    let id: String
    let title: String
    let category: String
    let summary: String
    let instructions: String
    let icon: String
    let duration: String?
    let difficulty: String?
    let contentNote: String?
    init(id: String, title: String, category: String, summary: String, instructions: String, icon: String,
         duration: String? = nil, difficulty: String? = nil, contentNote: String? = nil) {
        self.id = id; self.title = title; self.category = category; self.summary = summary
        self.instructions = instructions; self.icon = icon
        self.duration = duration; self.difficulty = difficulty; self.contentNote = contentNote
    }
    var supportsSave: Bool { ArcadeSaveStore.gameIDs.contains(id) }
    var native: MiniGame? { MiniGame(rawValue: id) }
    var bestKey: String {
        if id == "blocks" { return "workmate.games.blocks.best" }
        if id == "adventure" { return "workmate.games.adventure.bestLeaves" }
        return "workmate.arcade.\(id).best"
    }
}

enum ArcadeCatalog {
    static let nativeGames = [
        ArcadeGame(id: "blocks", title: "方块消除", category: "街机动作", summary: "旋转、堆叠，填满一行轻松消除。", instructions: "方向键移动旋转，空格直接落下。", icon: "🧩"),
        ArcadeGame(id: "adventure", title: "林间小冒险", category: "街机动作", summary: "跳过溪流，收集叶子，到达森林终点。", instructions: "方向键行走，空格跳跃。", icon: "🌿")
    ]
    static func load(bundle: Bundle = .main) throws -> [ArcadeGame] {
        var games = nativeGames
        for family in ["retro", "mystery", "survival", "stealth", "puzzle", "arcade", "brain"] {
            guard let url = bundle.url(forResource: "\(family)-catalog", withExtension: "json", subdirectory: "Arcade") else {
                throw CocoaError(.fileNoSuchFile)
            }
            games += try JSONDecoder().decode([ArcadeGame].self, from: Data(contentsOf: url))
        }
        guard Set(games.map(\.id)).count == games.count else { throw CocoaError(.fileReadCorruptFile) }
        return games
    }
}

struct MiniGamesView: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var games: [ArcadeGame] = []
    @State private var loadError = false
    @State private var query = ""
    @State private var category = "童年回忆"
    @State private var onlyFavorites = false
    @State private var selected: ArcadeGame?
    @State private var scores: [String: Int] = [:]
    @State private var savedIDs: Set<String> = []
    @AppStorage("workmate.arcade.favorites") private var favoriteIDs = ""
    @AppStorage("workmate.arcade.recent") private var recentIDs = ""
    private let categories = ["童年回忆", "悬疑与生存", "全部", "益智棋盘", "街机动作", "脑力与纸牌"]
    private var favorites: Set<String> { Set(favoriteIDs.split(separator: ",").map(String.init)) }
    private var filtered: [ArcadeGame] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return games.filter { game in
            (category == "全部" || game.category == category) && (!onlyFavorites || favorites.contains(game.id)) &&
            (search.isEmpty || "\(game.title) \(game.id) \(game.summary)".localizedCaseInsensitiveContains(search))
        }
    }
    private var recent: [ArcadeGame] {
        recentIDs.split(separator: ",").prefix(4).compactMap { id in games.first { $0.id == id } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("给大脑换个频道").font(.system(size: 23, weight: .semibold, design: .rounded))
                    Text("重温红白机与街机厅的童年经典，或进入悬疑生存与轻松益智。随时暂停，休息后再继续。")
                        .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 16)
                Text("\(games.count) 款").font(.title3.weight(.semibold)).monospacedDigit()
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityIdentifier("arcade.count")
            }
            HStack(spacing: 16) {
                Label("离线畅玩", systemImage: "wifi.slash")
                Label("切换应用自动暂停", systemImage: "pause.circle")
                Label("故事进度保存在本机", systemImage: "internaldrive")
            }.font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("搜索游戏或玩法", text: $query).textFieldStyle(.plain).accessibilityIdentifier("arcade.search")
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                            .buttonStyle(.plain).accessibilityLabel("清除搜索")
                    }
                }.padding(11).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                Toggle(isOn: $onlyFavorites) { Label("收藏", systemImage: onlyFavorites ? "star.fill" : "star") }
                    .toggleStyle(.button).help("只看已收藏的游戏").accessibilityIdentifier("arcade.favorites")
            }
            Picker("游戏分类", selection: $category) {
                ForEach(categories, id: \.self) { name in
                    Text("\(name) \(name == "全部" ? games.count : games.filter { $0.category == name }.count)").tag(name)
                }
            }.pickerStyle(.segmented).accessibilityIdentifier("arcade.category")
            if loadError {
                Label("部分游戏资源未能读取，请重新打开应用或重新安装。", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
            }
            if category == "童年回忆" && query.isEmpty && !onlyFavorites {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "gamecontroller.fill").font(.system(size: 27)).foregroundStyle(Color(red: 0.82, green: 0.25, blue: 0.22))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("童年回忆 · 红白机与街机厅精选").font(.headline)
                        Text("魂斗罗八向散弹、冒险岛吃水果抢滑板、热血格斗三连招、坦克大战守老家与蘑菇王国闯关。")
                            .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        Text("支持键盘畅玩与 8-bit 合成音效 · 本地记录最高分 · 每 3 分钟提醒休息。")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(red: 0.82, green: 0.25, blue: 0.22).opacity(0.09), in: RoundedRectangle(cornerRadius: 15))
            }
            if category == "悬疑与生存" && query.isEmpty && !onlyFavorites {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "moon.stars.fill").font(.system(size: 27)).foregroundStyle(.indigo)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("新作 · 长夜中的选择").font(.headline)
                        Text("调查线索、规划物资、避开巡逻。三部原创作品，每次行动都会留下后果。")
                            .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                        Text("自动存档 · 多种结局 · 无需一口气玩完；3 分钟后仍会提醒休息。")
                            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }.padding(18).frame(maxWidth: .infinity, alignment: .leading)
                    .background(.indigo.opacity(0.08), in: RoundedRectangle(cornerRadius: 15))
            }
            if !recent.isEmpty && query.isEmpty && category == "全部" && !onlyFavorites {
                HStack(spacing: 8) {
                    Text("最近玩过").font(.caption).foregroundStyle(.secondary)
                    ForEach(recent) { game in
                        Button("\(game.icon) \(game.title)") { open(game) }.buttonStyle(.bordered).controlSize(.small)
                    }
                }
            }
            HStack {
                Text(onlyFavorites ? "我的收藏" : category == "全部" ? "全部游戏" : category).font(.headline)
                Spacer()
                Text("\(filtered.count) 款可玩").font(.caption).foregroundStyle(.secondary)
            }
            if filtered.isEmpty {
                ContentUnavailableView(onlyFavorites ? "还没有收藏的游戏" : "没有找到游戏", systemImage: onlyFavorites ? "star" : "magnifyingglass", description: Text(onlyFavorites ? "点击游戏卡片上的星星，收进你的休息清单。" : "试试其他关键词，或切换游戏分类。"))
                    .frame(minHeight: 180)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: (category == "悬疑与生存" || category == "童年回忆") ? 270 : 200), spacing: 14)], spacing: 14) {
                    ForEach(filtered) { game in card(game) }
                }
            }
            Text("小游戏与健康记录分开保存。游玩不会增加喝水、活动或护眼记录。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onAppear {
            do { games = try ArcadeCatalog.load(); loadError = false }
            catch { games = ArcadeCatalog.nativeGames; loadError = true }
            refreshScores()
            consumeRequestedGame()
        }
        .onChange(of: store.requestedGameID) { _, _ in consumeRequestedGame() }
        .sheet(item: $selected, onDismiss: refreshScores) { game in
            if let native = game.native { MiniGameRoom(game: native) }
            else { ArcadeGameRoom(game: game) }
        }
    }

    private func card(_ game: ArcadeGame) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(game.icon).font(.system(size: 32)).frame(width: 54, height: 54)
                    .background(tint(game).opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                Spacer()
                Button {
                    var ids = favorites
                    if ids.contains(game.id) { ids.remove(game.id) } else { ids.insert(game.id) }
                    favoriteIDs = ids.sorted().joined(separator: ",")
                } label: {
                    Image(systemName: favorites.contains(game.id) ? "star.fill" : "star")
                        .foregroundStyle(favorites.contains(game.id) ? Color.orange : Color.secondary).padding(7)
                }.buttonStyle(.plain).accessibilityLabel("\(favorites.contains(game.id) ? "取消收藏" : "收藏")\(game.title)")
            }
            Text(game.title).font(.system(size: 17, weight: .semibold, design: .rounded)).lineLimit(1)
            Text(game.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2).frame(height: 32, alignment: .topLeading)
            if game.supportsSave || game.category == "童年回忆" {
                HStack(spacing: 8) {
                    if let duration = game.duration { Label(duration, systemImage: game.supportsSave ? "clock" : "flag.checkered") }
                    if let difficulty = game.difficulty { Text(difficulty) }
                }.font(.caption2).foregroundStyle(.secondary)
                if let note = game.contentNote {
                    Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(2).frame(minHeight: 28, alignment: .topLeading)
                }
            }
            HStack {
                Text(game.supportsSave ? (savedIDs.contains(game.id) ? "已有本机存档" : "开启新的故事") : "最佳 \(scores[game.id, default: 0])")
                    .font(.caption).foregroundStyle(.secondary).monospacedDigit()
                Spacer()
                Button { open(game) } label: { Label(savedIDs.contains(game.id) ? "继续" : "开始", systemImage: "play.fill") }
                    .buttonStyle(.bordered).tint(tint(game)).accessibilityLabel("打开\(game.title)")
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(tint(game).opacity(0.15)))
    }
    private func tint(_ game: ArcadeGame) -> Color {
        if game.category == "童年回忆" { return Color(red: 0.82, green: 0.25, blue: 0.22) }
        return game.supportsSave ? .purple : game.category == "益智棋盘" ? .indigo : game.category == "街机动作" ? .teal : .orange
    }
    private func refreshScores() {
        scores = Dictionary(uniqueKeysWithValues: games.map { ($0.id, UserDefaults.standard.integer(forKey: $0.bestKey)) })
        savedIDs = Set(games.filter { $0.supportsSave && ArcadeSaveStore.load($0.id) != nil }.map(\.id))
    }
    private func open(_ game: ArcadeGame) {
        let previous = recentIDs.split(separator: ",").map(String.init).filter { $0 != game.id }
        recentIDs = ([game.id] + previous).prefix(4).joined(separator: ","); selected = game
    }
    private func consumeRequestedGame() {
        guard let target = store.requestedGameID, let found = games.first(where: { $0.id == target }) else { return }
        store.requestedGameID = nil
        open(found)
    }
}
