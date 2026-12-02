import Darwin
import Foundation
import IOKit.ps

public struct SystemPulseSample: Equatable, Sendable {
    public let timestamp: Date
    public let cpuPercent: Double
    public let memoryUsedGB: Double
    public let memoryTotalGB: Double
    public let memoryPercent: Double
    public let batteryPercent: Int?
    public let isCharging: Bool
    public let batteryRemainingMinutes: Int?
    public let diskFreeGB: Double
    public let diskTotalGB: Double

    public init(
        timestamp: Date = Date(),
        cpuPercent: Double,
        memoryUsedGB: Double,
        memoryTotalGB: Double,
        memoryPercent: Double,
        batteryPercent: Int? = nil,
        isCharging: Bool = false,
        batteryRemainingMinutes: Int? = nil,
        diskFreeGB: Double,
        diskTotalGB: Double
    ) {
        self.timestamp = timestamp
        self.cpuPercent = min(max(cpuPercent, 0), 100)
        self.memoryUsedGB = max(memoryUsedGB, 0)
        self.memoryTotalGB = max(memoryTotalGB, 0.1)
        self.memoryPercent = min(max(memoryPercent, 0), 100)
        self.batteryPercent = batteryPercent.map { min(max($0, 0), 100) }
        self.isCharging = isCharging
        self.batteryRemainingMinutes = batteryRemainingMinutes
        self.diskFreeGB = max(diskFreeGB, 0)
        self.diskTotalGB = max(diskTotalGB, 0.1)
    }

    public var compactMenuBarLabel: String {
        String(format: "CPU %d%% · MEM %d%%", Int(cpuPercent.rounded()), Int(memoryPercent.rounded()))
    }
}

public struct SystemPulseSettings: Codable, Equatable, Sendable {
    public var showInMenuBar: Bool = false
    public var lowDiskWarningGB: Double = 15.0
    public var highMemoryWarningPercent: Double = 88.0

    public init(showInMenuBar: Bool = false, lowDiskWarningGB: Double = 15.0, highMemoryWarningPercent: Double = 88.0) {
        self.showInMenuBar = showInMenuBar
        self.lowDiskWarningGB = lowDiskWarningGB
        self.highMemoryWarningPercent = highMemoryWarningPercent
    }
}

public struct SystemPulseHistory: Equatable, Sendable {
    public private(set) var samples: [SystemPulseSample] = []
    public static let maxSamples = 60

    public init() {}

    public mutating func append(_ sample: SystemPulseSample) {
        samples.append(sample)
        if samples.count > Self.maxSamples {
            samples.removeFirst(samples.count - Self.maxSamples)
        }
    }

    public var latest: SystemPulseSample? { samples.last }

    public var peakCPU: Double {
        samples.map(\.cpuPercent).max() ?? 0
    }

    public func healthAlert(settings: SystemPulseSettings) -> String? {
        guard let latest else { return nil }
        if latest.diskFreeGB < settings.lowDiskWarningGB {
            return String(format: "磁盘剩余仅 %.1f GB，建议清理缓存或大文件。", latest.diskFreeGB)
        }
        if latest.memoryPercent >= settings.highMemoryWarningPercent {
            return String(format: "内存占用已达 %.0f%%（%.1f / %.0f GB），可关闭闲置标签页释放内存。", latest.memoryPercent, latest.memoryUsedGB, latest.memoryTotalGB)
        }
        return nil
    }
}

/// Zero-permission native macOS Mach / IOKit / FileManager system telemetry probe.
@MainActor
final class SystemPulseProbe {
    private var previousTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?

    func sample(now: Date = Date()) -> SystemPulseSample {
        let cpu = sampleCPU()
        let mem = sampleMemory()
        let bat = sampleBattery()
        let disk = sampleDisk()
        return SystemPulseSample(
            timestamp: now,
            cpuPercent: cpu,
            memoryUsedGB: mem.usedGB,
            memoryTotalGB: mem.totalGB,
            memoryPercent: mem.percent,
            batteryPercent: bat?.percent,
            isCharging: bat?.charging ?? false,
            batteryRemainingMinutes: bat?.remainingMinutes,
            diskFreeGB: disk.freeGB,
            diskTotalGB: disk.totalGB
        )
    }

    private func sampleCPU() -> Double {
        var cpuCount: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0
        let status = host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &cpuCount, &cpuInfo, &numCPUInfo)
        guard status == KERN_SUCCESS, let cpuInfo else { return 0 }
        defer {
            let size = vm_size_t(numCPUInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: cpuInfo), size)
        }

        var user: UInt64 = 0
        var system: UInt64 = 0
        var idle: UInt64 = 0
        var nice: UInt64 = 0
        let stride = Int(CPU_STATE_MAX)
        for i in 0..<Int(cpuCount) {
            let base = i * stride
            user += UInt64(bitPattern: Int64(cpuInfo[base + Int(CPU_STATE_USER)]))
            system += UInt64(bitPattern: Int64(cpuInfo[base + Int(CPU_STATE_SYSTEM)]))
            idle += UInt64(bitPattern: Int64(cpuInfo[base + Int(CPU_STATE_IDLE)]))
            nice += UInt64(bitPattern: Int64(cpuInfo[base + Int(CPU_STATE_NICE)]))
        }
        let current = (user, system, idle, nice)
        defer { previousTicks = current }
        guard let prev = previousTicks else { return 0 }
        let dUser = user >= prev.user ? user - prev.user : 0
        let dSys = system >= prev.system ? system - prev.system : 0
        let dIdle = idle >= prev.idle ? idle - prev.idle : 0
        let dNice = nice >= prev.nice ? nice - prev.nice : 0
        let total = dUser + dSys + dIdle + dNice
        guard total > 0 else { return 0 }
        return Double(dUser + dSys + dNice) / Double(total) * 100.0
    }

    private func sampleMemory() -> (usedGB: Double, totalGB: Double, percent: Double) {
        let totalBytes = Double(ProcessInfo.processInfo.physicalMemory)
        let totalGB = totalBytes / 1_073_741_824.0
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (0, totalGB, 0) }
        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let page = Double(pageSize)
        // Match macOS Activity Monitor formula: internal (anonymous) + wired + compressed
        let usedBytes = Double(stats.internal_page_count + stats.wire_count + stats.compressor_page_count - stats.purgeable_count) * page
        let clampedUsed = max(0, min(usedBytes, totalBytes))
        let usedGB = clampedUsed / 1_073_741_824.0
        let pct = totalBytes > 0 ? (clampedUsed / totalBytes * 100.0) : 0
        return (usedGB, totalGB, pct)
    }

    private func sampleBattery() -> (percent: Int, charging: Bool, remainingMinutes: Int?)? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  (desc[kIOPSTypeKey as String] as? String) == (kIOPSInternalBatteryType as String),
                  let current = desc[kIOPSCurrentCapacityKey as String] as? Int,
                  let maxCap = desc[kIOPSMaxCapacityKey as String] as? Int,
                  maxCap > 0 else { continue }
            let pct = Int((Double(current) / Double(maxCap) * 100.0).rounded())
            let charging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false
            let minsKey = charging ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey
            let rawMins = desc[minsKey as String] as? Int
            let validMins = (rawMins != nil && rawMins! > 0 && rawMins! < 24 * 60) ? rawMins : nil
            return (pct, charging, validMins)
        }
        return nil
    }

    private func sampleDisk() -> (freeGB: Double, totalGB: Double) {
        let root = URL(fileURLWithPath: "/")
        guard let values = try? root.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]) else {
            return (0, 1)
        }
        let free = Double(values.volumeAvailableCapacityForImportantUsage ?? 0) / 1_000_000_000.0
        let total = Double(values.volumeTotalCapacity ?? 1) / 1_000_000_000.0
        return (free, total)
    }
}
