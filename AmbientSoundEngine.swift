import AVFoundation
import Foundation
import os

public enum AmbientChannel: String, CaseIterable, Codable, Identifiable, Sendable {
    case rain, ocean, fireplace, cafe, pink
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .rain: "窗外细雨"
        case .ocean: "海浪潮汐"
        case .fireplace: "壁炉柴火"
        case .cafe: "深夜咖啡"
        case .pink: "粉红噪音"
        }
    }
    public var symbol: String {
        switch self {
        case .rain: "cloud.rain.fill"
        case .ocean: "water.waves"
        case .fireplace: "flame.fill"
        case .cafe: "cup.and.saucer.fill"
        case .pink: "waveform"
        }
    }
}

public struct AmbientPreset: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let levels: [AmbientChannel: Double]
    public static let all: [AmbientPreset] = [
        AmbientPreset(id: "rainy-study", title: "雨夜书房", levels: [.rain: 0.65, .fireplace: 0.35]),
        AmbientPreset(id: "coast", title: "海风放空", levels: [.ocean: 0.72, .pink: 0.18]),
        AmbientPreset(id: "cafe-deep", title: "咖啡馆专注", levels: [.cafe: 0.60, .rain: 0.30]),
        AmbientPreset(id: "pure-pink", title: "深度白噪", levels: [.pink: 0.55])
    ]
}

/// Pure Codable mixer state tested independently of hardware audio output.
public struct AmbientMixerState: Codable, Equatable, Sendable {
    public var levels: [AmbientChannel: Double]
    public var masterVolume: Double
    public var autoPlayWithFocus: Bool

    public init(
        levels: [AmbientChannel: Double] = [.rain: 0.55, .fireplace: 0.25],
        masterVolume: Double = 0.65,
        autoPlayWithFocus: Bool = true
    ) {
        self.levels = levels
        self.masterVolume = Self.clamp(masterVolume)
        self.autoPlayWithFocus = autoPlayWithFocus
    }

    public func level(for channel: AmbientChannel) -> Double {
        Self.clamp(levels[channel] ?? 0)
    }

    public mutating func setLevel(_ value: Double, for channel: AmbientChannel) {
        let clamped = Self.clamp(value)
        if clamped <= 0.001 {
            levels.removeValue(forKey: channel)
        } else {
            levels[channel] = clamped
        }
    }

    public mutating func apply(preset: AmbientPreset) {
        levels = preset.levels.mapValues(Self.clamp)
    }

    public var hasActiveChannel: Bool {
        AmbientChannel.allCases.contains { level(for: $0) > 0.01 }
    }

    private static func clamp(_ v: Double) -> Double {
        v.isFinite ? min(max(v, 0), 1) : 0
    }
}

/// Thread-safe parameter box shared between main actor and real-time audio render thread.
private final class AmbientRenderParams: @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock()
    private var rain: Float = 0
    private var ocean: Float = 0
    private var fireplace: Float = 0
    private var cafe: Float = 0
    private var pink: Float = 0
    private var master: Float = 0.65
    private var playing = false

    func update(state: AmbientMixerState, isPlaying: Bool) {
        lock.withLock {
            rain = Float(state.level(for: .rain))
            ocean = Float(state.level(for: .ocean))
            fireplace = Float(state.level(for: .fireplace))
            cafe = Float(state.level(for: .cafe))
            pink = Float(state.level(for: .pink))
            master = Float(min(max(state.masterVolume, 0), 1))
            playing = isPlaying
        }
    }

    func snapshot() -> (Float, Float, Float, Float, Float, Float, Bool) {
        lock.withLock { (rain, ocean, fireplace, cafe, pink, master, playing) }
    }
}

/// Pure offline procedural ambient sound engine using AVAudioEngine + AVAudioSourceNode.
@MainActor
final class AmbientAudioController {
    private let params = AmbientRenderParams()
    private var engine: AVAudioEngine?
    private var sourceNode: AVAudioSourceNode?
    private(set) var isPlaying = false

    func sync(state: AmbientMixerState, playing: Bool) {
        let shouldRun = playing && state.hasActiveChannel && state.masterVolume > 0.01
        isPlaying = shouldRun
        params.update(state: state, isPlaying: shouldRun)
        if shouldRun {
            startEngineIfNeeded()
        } else {
            stopEngine()
        }
    }

    func stop() {
        isPlaying = false
        params.update(state: AmbientMixerState(levels: [:], masterVolume: 0), isPlaying: false)
        stopEngine()
    }

    private func startEngineIfNeeded() {
        if let engine, engine.isRunning { return }
        let engine = self.engine ?? AVAudioEngine()
        let outputFormat = engine.outputNode.inputFormat(forBus: 0)
        let sampleRate = max(Float(outputFormat.sampleRate), 44_100)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 2) else { return }

        if sourceNode == nil {
            let shared = self.params
            var rng: UInt32 = 0x51A7_9E3B
            var b0: Float = 0, b1: Float = 0, b2: Float = 0, b3: Float = 0, b4: Float = 0, b5: Float = 0, b6: Float = 0
            var brown: Float = 0
            var rainLP: Float = 0
            var oceanLP: Float = 0
            var cafeLP: Float = 0
            var wavePhase: Float = 0
            var gainSmooth: Float = 0

            let node = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList -> OSStatus in
                let (rainLvl, oceanLvl, fireLvl, cafeLvl, pinkLvl, master, active) = shared.snapshot()
                let targetGain: Float = active ? master : 0
                let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
                let waveStep: Float = (2.0 * Float.pi * 0.11) / sampleRate

                for frame in 0..<Int(frameCount) {
                    // Fast deterministic LCG white noise [-1, 1]
                    rng = rng &* 1664525 &+ 1013904223
                    let white = (Float(Int32(bitPattern: rng)) / Float(Int32.max))

                    // Paul Kellet pink noise filter
                    b0 = 0.99886 * b0 + white * 0.0555179
                    b1 = 0.99332 * b1 + white * 0.0750759
                    b2 = 0.96900 * b2 + white * 0.1538520
                    b3 = 0.86650 * b3 + white * 0.3104856
                    b4 = 0.55000 * b4 + white * 0.5329522
                    b5 = -0.7616 * b5 - white * 0.0168980
                    let pinkSample = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.045
                    b6 = white * 0.115926

                    // Brown noise for cozy fireplace rumble
                    brown = (brown + 0.02 * white) / 1.02
                    let brownSample = brown * 0.85

                    // Rain: filtered pink + soft high-frequency patter
                    rainLP += 0.18 * (white - rainLP)
                    let rainSample = (rainLP * 0.22 + pinkSample * 0.85) * rainLvl

                    // Ocean: slow breathing wave envelope on low-pass pink
                    wavePhase += waveStep
                    if wavePhase > 2 * Float.pi { wavePhase -= 2 * Float.pi }
                    let swell = 0.35 + 0.65 * (0.5 + 0.5 * sinf(wavePhase))
                    oceanLP += 0.045 * (pinkSample * 2.2 - oceanLP)
                    let oceanSample = oceanLP * swell * oceanLvl

                    // Fireplace: warm brown + occasional soft crackle
                    let crackle: Float = (rng & 0x3FFF) == 1 ? white * 0.32 : 0
                    let fireSample = (brownSample * 0.25 + crackle) * fireLvl

                    // Cafe: warm mid-low hum bed
                    cafeLP += 0.08 * (pinkSample * 1.6 - cafeLP)
                    let cafeSample = (cafeLP * 0.9 + brownSample * 0.08) * cafeLvl

                    // Smooth gain ramp to prevent clicks
                    gainSmooth += 0.002 * (targetGain - gainSmooth)
                    let mixed = (rainSample + oceanSample + fireSample + cafeSample + pinkSample * pinkLvl) * gainSmooth * 0.55
                    let clamped = max(-0.85, min(0.85, mixed))

                    for buf in abl {
                        if let ptr = buf.mData?.assumingMemoryBound(to: Float.self) {
                            ptr[frame] = clamped
                        }
                    }
                }
                return noErr
            }
            engine.attach(node)
            if #available(macOS 27.0, *) {
                try? engine.connectNode(node, to: engine.mainMixerNode, format: format)
            } else {
                engine.connect(node, to: engine.mainMixerNode, format: format)
            }
            self.sourceNode = node
            self.engine = engine
        }

        do {
            try engine.start()
        } catch {
            isPlaying = false
        }
    }

    private func stopEngine() {
        engine?.pause()
    }
}
