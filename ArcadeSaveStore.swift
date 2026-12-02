import Foundation

/// Story progress lives separately from health history and high scores.
enum ArcadeSaveStore {
    static let gameIDs: Set<String> = ["nightarchive", "blackout", "signalzero"]
    static let maximumBytes = 65_536
    static func key(for id: String) -> String { "workmate.arcade.\(id).save" }

    static func load(_ id: String, defaults: UserDefaults = .standard) -> [String: Any]? {
        guard gameIDs.contains(id), let data = defaults.data(forKey: key(for: id)), data.count <= maximumBytes,
              let value = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return value
    }

    @discardableResult
    static func save(_ value: Any, for id: String, defaults: UserDefaults = .standard) -> Bool {
        guard gameIDs.contains(id) else { return false }
        if value is NSNull { defaults.removeObject(forKey: key(for: id)); return true }
        guard let object = value as? [String: Any], JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object), data.count <= maximumBytes else { return false }
        defaults.set(data, forKey: key(for: id))
        return true
    }
}
