import Foundation

/// Full local JSON backup snapshot for lossless Mac-to-Mac transfer or restore.
public struct WorkmateBackupSnapshot: Codable, Sendable {
    public static let currentSchemaVersion = 2

    public var schemaVersion: Int
    public var exportedAt: Date
    public var appVersion: String
    public var schedule: ReminderSchedule
    public var history: ActivityHistory
    public var presenceSettings: SmartPresenceSettings
    public var workspaceData: WorkspaceToolsData
    public var ambientState: AmbientMixerState
    public var persona: ReminderPersona
    public var clipboardData: ClipboardStoreData
    public var shortcutPreset: GlobalShortcutPreset
    public var warmFilter: WarmFilterSettings
    public var keepAwakeAutoWithFocus: Bool
    public var focusPillEnabled: Bool
    public var appUsage: AppUsageData
    public var gameBestScores: [String: Int]
    public var storySaves: [String: Data]
    public var snippetsData: SnippetsStoreData?
    public var stickyPinsData: StickyPinsStoreData?
    public var worldClockData: WorldClockStoreData?
    public var systemPulseSettings: SystemPulseSettings?
    public var bookReaderData: BookReaderStoreData?

    public init(
        schemaVersion: Int = WorkmateBackupSnapshot.currentSchemaVersion,
        exportedAt: Date = Date(),
        appVersion: String = "6.0.0",
        schedule: ReminderSchedule,
        history: ActivityHistory,
        presenceSettings: SmartPresenceSettings,
        workspaceData: WorkspaceToolsData,
        ambientState: AmbientMixerState,
        persona: ReminderPersona,
        clipboardData: ClipboardStoreData,
        shortcutPreset: GlobalShortcutPreset,
        warmFilter: WarmFilterSettings,
        keepAwakeAutoWithFocus: Bool,
        focusPillEnabled: Bool,
        appUsage: AppUsageData,
        gameBestScores: [String: Int],
        storySaves: [String: Data],
        snippetsData: SnippetsStoreData? = nil,
        stickyPinsData: StickyPinsStoreData? = nil,
        worldClockData: WorldClockStoreData? = nil,
        systemPulseSettings: SystemPulseSettings? = nil,
        bookReaderData: BookReaderStoreData? = nil
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.appVersion = appVersion
        self.schedule = schedule
        self.history = history
        self.presenceSettings = presenceSettings
        self.workspaceData = workspaceData
        self.ambientState = ambientState
        self.persona = persona
        self.clipboardData = clipboardData
        self.shortcutPreset = shortcutPreset
        self.warmFilter = warmFilter
        self.keepAwakeAutoWithFocus = keepAwakeAutoWithFocus
        self.focusPillEnabled = focusPillEnabled
        self.appUsage = appUsage
        self.gameBestScores = gameBestScores
        self.storySaves = storySaves
        self.snippetsData = snippetsData
        self.stickyPinsData = stickyPinsData
        self.worldClockData = worldClockData
        self.systemPulseSettings = systemPulseSettings
        self.bookReaderData = bookReaderData
    }
}

public enum BackupError: Error, LocalizedError, Equatable {
    case unsupportedVersion(Int)
    case invalidData

    public var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let v): "备份文件版本（v\(v)）高于当前应用，无法导入。"
        case .invalidData: "备份文件格式无效或已损坏，未改动任何现有数据。"
        }
    }
}

public enum WorkmateBackupCodec {
    public static func encode(_ snapshot: WorkmateBackupSnapshot) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(snapshot)
    }

    public static func decode(_ data: Data) throws -> WorkmateBackupSnapshot {
        guard data.count <= 8 * 1024 * 1024 else { throw BackupError.invalidData }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let snapshot = try? decoder.decode(WorkmateBackupSnapshot.self, from: data) else {
            throw BackupError.invalidData
        }
        guard snapshot.schemaVersion >= 1 && snapshot.schemaVersion <= WorkmateBackupSnapshot.currentSchemaVersion else {
            throw BackupError.unsupportedVersion(snapshot.schemaVersion)
        }
        return snapshot
    }
}
