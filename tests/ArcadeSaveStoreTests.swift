import Foundation

@main struct ArcadeSaveStoreTests {
    static func main() {
        let suite = "workmate.tests.arcade.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var passed = 0
        func check(_ condition: Bool, _ message: String) {
            guard condition else { fatalError(message) }; passed += 1
        }
        check(ArcadeSaveStore.load("nightarchive", defaults: defaults) == nil, "new game")
        let health = Data("health-records".utf8)
        defaults.set(health, forKey: "workmate.wellness.v2")
        defaults.set(5577, forKey: "workmate.games.blocks.best")
        let state: [String: Any] = ["version": 1, "chapter": 2, "clues": ["钟楼", "钥匙"], "finished": false]
        check(ArcadeSaveStore.save(state, for: "nightarchive", defaults: defaults), "save")
        let restored = ArcadeSaveStore.load("nightarchive", defaults: UserDefaults(suiteName: suite)!)
        check(restored?["chapter"] as? Int == 2 && restored?["clues"] as? [String] == ["钟楼", "钥匙"], "survives store recreation")
        check(ArcadeSaveStore.load("blackout", defaults: defaults) == nil, "isolated games")
        check(!ArcadeSaveStore.save(state, for: "../wellness", defaults: defaults), "unknown id")
        check(!ArcadeSaveStore.save([1, 2], for: "nightarchive", defaults: defaults), "array rejected")
        check(!ArcadeSaveStore.save(["bad": Double.nan], for: "nightarchive", defaults: defaults), "NaN rejected")
        check(!ArcadeSaveStore.save(["text": String(repeating: "中", count: 30_000)], for: "nightarchive", defaults: defaults), "UTF8 byte limit")
        check(ArcadeSaveStore.load("nightarchive", defaults: defaults)?["chapter"] as? Int == 2, "invalid write preserves save")
        defaults.set(Data("broken".utf8), forKey: ArcadeSaveStore.key(for: "blackout"))
        check(ArcadeSaveStore.load("blackout", defaults: defaults) == nil, "corrupt save")
        defaults.set(Data(repeating: 32, count: 65_537), forKey: ArcadeSaveStore.key(for: "signalzero"))
        check(ArcadeSaveStore.load("signalzero", defaults: defaults) == nil, "oversized read")
        check(ArcadeSaveStore.save(NSNull(), for: "nightarchive", defaults: defaults), "clear")
        check(ArcadeSaveStore.load("nightarchive", defaults: defaults) == nil, "cleared")
        check(defaults.data(forKey: "workmate.wellness.v2") == health && defaults.integer(forKey: "workmate.games.blocks.best") == 5577, "health and score untouched")
        print("ArcadeSaveStoreTests: \(passed) passed")
    }
}
