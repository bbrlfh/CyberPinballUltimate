import Foundation
import AVFoundation
import UIKit

/// 纯代码赛博朋克音频合成引擎（零外部音频文件依赖）
final class SynthSoundManager: @unchecked Sendable {
    static let shared = SynthSoundManager()

    enum SoundEffect: String {
        case flipperUp
        case flipperDown
        case spinnerTick
        case portalWarp
        case kickbackLaser
        case bossHit
        case bossShieldBreak
        case bossDefeated
        case empGlitch
        case overdriveAlarm
        case nudgeWarning
        case tiltBuzz
        case orbitBoost
        case dropTarget
        case dropTargetClear
        case cybLane
        case cybComplete
        case plungerLaunch
        case ballSave
        case ballDrain
        case slingshot
        case uiTap
    }

    private let engine = AVAudioEngine()
    private let format: AVAudioFormat
    private let sampleRate: Double = 44100.0
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayerIndex = 0
    private var bufferCache: [String: AVAudioPCMBuffer] = [:]
    private let queue = DispatchQueue(label: "com.cyberpinball.synth", qos: .userInteractive)
    private var isEngineRunning = false

    // 碰撞器递增音阶（C4 五声音阶扩展到两八度）
    private let bumperScaleHz: [Double] = [
        261.63, 311.13, 349.23, 392.00, 466.16,
        523.25, 622.25, 698.46, 783.99, 932.33, 1046.50
    ]

    var isSoundEnabled: Bool = true

    private init() {
        self.format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        setupAudioSession()
        setupEngine()
        prewarmBuffers()
    }

    private func setupAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // 在模拟器或无音频硬件环境下静默降级
        }
    }

    private func setupEngine() {
        let reverb = AVAudioUnitReverb()
        reverb.loadFactoryPreset(.smallRoom)
        reverb.wetDryMix = 16

        engine.attach(reverb)
        engine.connect(reverb, to: engine.mainMixerNode, format: format)

        // 创建 14 个并发播放器节点以支持高速连击和风车连续音效
        for _ in 0..<14 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: reverb, format: format)
            players.append(player)
        }

        engine.mainMixerNode.outputVolume = 0.78
        startEngineIfNeeded()
    }

    private func startEngineIfNeeded() {
        guard !engine.isRunning else {
            isEngineRunning = true
            return
        }
        do {
            try engine.start()
            isEngineRunning = true
        } catch {
            isEngineRunning = false
        }
    }

    private func prewarmBuffers() {
        queue.async { [weak self] in
            guard let self else { return }
            let effects: [SoundEffect] = [
                .flipperUp, .flipperDown, .spinnerTick, .portalWarp,
                .kickbackLaser, .bossHit, .bossShieldBreak, .bossDefeated,
                .empGlitch, .overdriveAlarm, .nudgeWarning, .tiltBuzz,
                .orbitBoost, .dropTarget, .dropTargetClear, .cybLane,
                .cybComplete, .plungerLaunch, .ballSave, .ballDrain,
                .slingshot, .uiTap
            ]
            for fx in effects {
                self.bufferCache[fx.rawValue] = self.synthesizeEffect(fx)
            }
            for (idx, freq) in self.bumperScaleHz.enumerated() {
                self.bufferCache["bumper_\(idx)"] = self.synthesizeBumper(frequency: freq)
            }
        }
    }

    // MARK: - 公开播放接口
    func play(_ effect: SoundEffect, volume: Float = 0.85) {
        guard isSoundEnabled else { return }
        queue.async { [weak self] in
            guard let self else { return }
            self.startEngineIfNeeded()
            guard self.isEngineRunning else { return }

            let buffer: AVAudioPCMBuffer
            if let cached = self.bufferCache[effect.rawValue] {
                buffer = cached
            } else {
                buffer = self.synthesizeEffect(effect)
                self.bufferCache[effect.rawValue] = buffer
            }
            self.schedule(buffer: buffer, volume: volume)
        }
    }

    func playBumperHit(comboStep: Int) {
        guard isSoundEnabled else { return }
        let idx = max(0, min(bumperScaleHz.count - 1, comboStep % bumperScaleHz.count))
        let key = "bumper_\(idx)"
        queue.async { [weak self] in
            guard let self else { return }
            self.startEngineIfNeeded()
            guard self.isEngineRunning else { return }
            let buffer = self.bufferCache[key] ?? self.synthesizeBumper(frequency: self.bumperScaleHz[idx])
            self.bufferCache[key] = buffer
            self.schedule(buffer: buffer, volume: 0.9)
        }
    }

    func playSpinnerTick(speedFactor: Double) {
        guard isSoundEnabled else { return }
        let clamped = max(0.7, min(1.8, speedFactor))
        let pitchBucket = Int((clamped * 10).rounded())
        let key = "spinner_\(pitchBucket)"
        queue.async { [weak self] in
            guard let self else { return }
            self.startEngineIfNeeded()
            guard self.isEngineRunning else { return }
            if let cached = self.bufferCache[key] {
                self.schedule(buffer: cached, volume: 0.55)
            } else {
                let buf = self.synthesizeSpinner(pitchMultiplier: Double(pitchBucket) / 10.0)
                self.bufferCache[key] = buf
                self.schedule(buffer: buf, volume: 0.55)
            }
        }
    }

    private func schedule(buffer: AVAudioPCMBuffer, volume: Float) {
        guard !players.isEmpty else { return }
        let player = players[nextPlayerIndex]
        nextPlayerIndex = (nextPlayerIndex + 1) % players.count
        player.stop()
        player.volume = volume
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    // MARK: - 波形合成核心 DSP
    private func makeBuffer(duration: Double, generator: (_ t: Double, _ progress: Double) -> Double) -> AVAudioPCMBuffer {
        let frameCount = AVAudioFrameCount(max(1, Int(duration * sampleRate)))
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        guard let data = buffer.floatChannelData?[0] else { return buffer }

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let p = Double(i) / Double(frameCount)
            let sample = max(-0.98, min(0.98, generator(t, p)))
            data[i] = Float(sample)
        }
        return buffer
    }

    private func synthesizeBumper(frequency: Double) -> AVAudioPCMBuffer {
        synthesizeToneBurst(
            startFreq: frequency * 1.45,
            endFreq: frequency,
            duration: 0.16,
            fmDepth: 110,
            fmRatio: 2.0,
            gain: 0.52
        )
    }

    private func synthesizeSpinner(pitchMultiplier: Double) -> AVAudioPCMBuffer {
        let baseFreq = 1150.0 * pitchMultiplier
        return makeBuffer(duration: 0.036) { t, p in
            let env = exp(-p * 9.0) * (1.0 - p)
            let wave = sin(2.0 * .pi * baseFreq * t) + 0.45 * sin(2.0 * .pi * baseFreq * 2.5 * t)
            let click = (p < 0.08) ? (Double.random(in: -1...1) * 0.4) : 0.0
            return (wave * 0.42 + click) * env
        }
    }

    private func synthesizeToneBurst(
        startFreq: Double,
        endFreq: Double,
        duration: Double,
        fmDepth: Double,
        fmRatio: Double,
        gain: Double
    ) -> AVAudioPCMBuffer {
        var phase = 0.0
        var modPhase = 0.0
        let dt = 1.0 / sampleRate
        return makeBuffer(duration: duration) { _, p in
            let freq = startFreq + (endFreq - startFreq) * pow(p, 0.55)
            phase += 2.0 * .pi * freq * dt
            modPhase += 2.0 * .pi * (freq * fmRatio) * dt
            let mod = sin(modPhase) * fmDepth * (1.0 - p)
            let carrier = sin(phase + mod * 0.02)
            let sub = 0.35 * sin(phase * 0.5)
            let attack = min(1.0, p * 40.0)
            let decay = exp(-p * 5.2)
            return (carrier + sub) * attack * decay * gain
        }
    }

    private func synthesizeEffect(_ effect: SoundEffect) -> AVAudioPCMBuffer {
        switch effect {
        case .flipperUp:
            var phase = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.085) { _, p in
                let freq = 140.0 + 380.0 * (1.0 - p)
                phase += 2.0 * .pi * freq * dt
                let thump = sin(phase)
                let snap = (p < 0.14) ? Double.random(in: -0.5...0.5) : 0.0
                let env = exp(-p * 8.0)
                return (thump * 0.55 + snap) * env
            }

        case .flipperDown:
            return synthesizeToneBurst(startFreq: 190, endFreq: 85, duration: 0.06, fmDepth: 20, fmRatio: 1.5, gain: 0.35)

        case .spinnerTick:
            return synthesizeSpinner(pitchMultiplier: 1.0)

        case .portalWarp:
            var phase = 0.0
            var lfoPhase = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.58) { _, p in
                let baseFreq = 180.0 + 520.0 * sin(p * .pi)
                lfoPhase += 2.0 * .pi * 14.0 * dt
                let vibrato = sin(lfoPhase) * 45.0
                phase += 2.0 * .pi * (baseFreq + vibrato) * dt
                let w1 = sin(phase)
                let w2 = 0.5 * sin(phase * 1.5)
                let w3 = 0.3 * sin(phase * 0.5)
                let env = sin(p * .pi) * (0.65 + 0.35 * sin(lfoPhase))
                return (w1 + w2 + w3) * env * 0.42
            }

        case .kickbackLaser:
            var phase = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.28) { _, p in
                let freq = p < 0.25 ? (980.0 - p * 2200.0) : (430.0 + (p - 0.25) * 1400.0)
                phase += 2.0 * .pi * freq * dt
                let saw = 2.0 * (phase / (2.0 * .pi) - floor(0.5 + phase / (2.0 * .pi)))
                let env = exp(-p * 4.5)
                return (saw * 0.4 + sin(phase) * 0.4) * env * 0.65
            }

        case .bossHit:
            var phase = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.30) { _, p in
                let freq = 135.0 * exp(-p * 3.0) + 45.0
                phase += 2.0 * .pi * freq * dt
                let sub = sin(phase)
                let crunch = Double.random(in: -1...1) * exp(-p * 12.0) * 0.45
                let env = exp(-p * 5.5)
                return (sub * 0.72 + crunch) * env * 0.8
            }

        case .bossShieldBreak:
            var phase = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.45) { _, p in
                let freq = 920.0 * exp(-p * 2.8) + 120.0
                phase += 2.0 * .pi * freq * dt
                let metal = sin(phase) * sin(phase * 2.41)
                let noise = Double.random(in: -0.6...0.6) * exp(-p * 8.0)
                return (metal * 0.6 + noise) * exp(-p * 4.0) * 0.75
            }

        case .bossDefeated:
            var p1 = 0.0
            var p2 = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.85) { _, p in
                let boomFreq = 110.0 * exp(-p * 4.0) + 32.0
                p1 += 2.0 * .pi * boomFreq * dt
                let step = Int(p * 6.0)
                let arpNotes = [523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98]
                let arpFreq = arpNotes[min(arpNotes.count - 1, step)]
                p2 += 2.0 * .pi * arpFreq * dt
                let explosion = (sin(p1) * 0.65 + Double.random(in: -0.5...0.5) * exp(-p * 5.0)) * exp(-p * 3.2)
                let victory = sin(p2) * 0.32 * min(1.0, p * 4.0) * (1.0 - p)
                return (explosion + victory) * 0.72
            }

        case .empGlitch:
            var phase = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.42) { _, p in
                let stutter = Int(p * 16.0) % 2 == 0 ? 1.0 : 0.25
                let freq = 680.0 * (1.0 - p * 0.75) + (Double.random(in: -90...90))
                phase += 2.0 * .pi * freq * dt
                let square = sin(phase) >= 0 ? 0.5 : -0.5
                let staticNoise = Double.random(in: -0.45...0.45)
                return (square * 0.55 + staticNoise) * stutter * exp(-p * 3.0) * 0.68
            }

        case .overdriveAlarm:
            var phase = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.65) { _, p in
                let cycle = (p * 3.0).truncatingRemainder(dividingBy: 1.0)
                let freq = 440.0 + 520.0 * sin(cycle * .pi)
                phase += 2.0 * .pi * freq * dt
                let saw = 2.0 * (phase / (2.0 * .pi) - floor(0.5 + phase / (2.0 * .pi)))
                return (saw * 0.45 + sin(phase * 2.0) * 0.25) * (1.0 - p * 0.3) * 0.58
            }

        case .nudgeWarning:
            return synthesizeToneBurst(startFreq: 320, endFreq: 240, duration: 0.11, fmDepth: 60, fmRatio: 1.4, gain: 0.5)

        case .tiltBuzz:
            var p1 = 0.0
            var p2 = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.55) { _, p in
                p1 += 2.0 * .pi * 92.0 * dt
                p2 += 2.0 * .pi * 98.0 * dt
                let sq1 = sin(p1) >= 0 ? 0.5 : -0.5
                let sq2 = sin(p2) >= 0 ? 0.5 : -0.5
                return (sq1 + sq2) * 0.42 * exp(-p * 2.2)
            }

        case .orbitBoost:
            return synthesizeToneBurst(startFreq: 340, endFreq: 1280, duration: 0.34, fmDepth: 85, fmRatio: 2.0, gain: 0.55)

        case .dropTarget:
            return synthesizeToneBurst(startFreq: 660, endFreq: 880, duration: 0.13, fmDepth: 55, fmRatio: 1.5, gain: 0.5)

        case .dropTargetClear:
            var p1 = 0.0
            var p2 = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.35) { _, p in
                p1 += 2.0 * .pi * 523.25 * dt
                p2 += 2.0 * .pi * 783.99 * dt
                return (sin(p1) + sin(p2) * 0.8 + sin(p1 * 2.0) * 0.5) * 0.32 * exp(-p * 4.5)
            }

        case .cybLane:
            return synthesizeToneBurst(startFreq: 740, endFreq: 980, duration: 0.1, fmDepth: 30, fmRatio: 2.0, gain: 0.45)

        case .cybComplete:
            var phase = 0.0
            let dt = 1.0 / sampleRate
            return makeBuffer(duration: 0.40) { _, p in
                let notes = [523.25, 659.25, 783.99, 1046.5]
                let freq = notes[min(3, Int(p * 4.0))]
                phase += 2.0 * .pi * freq * dt
                return (sin(phase) + 0.35 * sin(phase * 2.0)) * 0.45 * (1.0 - p * 0.5)
            }

        case .plungerLaunch:
            return synthesizeToneBurst(startFreq: 160, endFreq: 720, duration: 0.24, fmDepth: 75, fmRatio: 1.8, gain: 0.6)

        case .ballSave:
            return synthesizeToneBurst(startFreq: 380, endFreq: 1120, duration: 0.30, fmDepth: 120, fmRatio: 2.5, gain: 0.6)

        case .ballDrain:
            return synthesizeToneBurst(startFreq: 380, endFreq: 68, duration: 0.38, fmDepth: 40, fmRatio: 1.5, gain: 0.55)

        case .slingshot:
            return synthesizeToneBurst(startFreq: 520, endFreq: 210, duration: 0.09, fmDepth: 95, fmRatio: 2.2, gain: 0.52)

        case .uiTap:
            return synthesizeToneBurst(startFreq: 980, endFreq: 1320, duration: 0.045, fmDepth: 15, fmRatio: 2.0, gain: 0.32)
        }
    }
}

/// 触觉反馈辅助类
enum HapticsManager {
    @MainActor
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle, enabled: Bool) {
        guard enabled else { return }
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    @MainActor
    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType, enabled: Bool) {
        guard enabled else { return }
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(type)
    }
}
