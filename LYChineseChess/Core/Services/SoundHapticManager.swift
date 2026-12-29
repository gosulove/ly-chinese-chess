import Foundation
import AVFoundation
import UIKit

/// 内置木质棋子音效合成与震动反馈管理器（纯原生，零外部音频资源依赖）
@MainActor
public final class SoundHapticManager {
    public static let shared = SoundHapticManager()

    public enum Effect: CaseIterable {
        case select
        case move
        case capture
        case check
        case victory
        case defeat
    }

    private var soundBuffers: [Effect: Data] = [:]
    private var activePlayers: [AVAudioPlayer] = []

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let notificationFeedback = UINotificationFeedbackGenerator()

    private init() {
        configureAudioSession()
        prebuildSounds()
        lightImpact.prepare()
        mediumImpact.prepare()
        heavyImpact.prepare()
        notificationFeedback.prepare()
    }

    private func configureAudioSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // 静音或模拟器环境下允许静默忽略音频会话错误
        }
    }

    public func play(_ effect: Effect, soundEnabled: Bool, hapticsEnabled: Bool) {
        if soundEnabled {
            playSound(effect)
        }
        if hapticsEnabled {
            triggerHaptic(effect)
        }
    }

    private func playSound(_ effect: Effect) {
        guard let data = soundBuffers[effect] else { return }
        do {
            let player = try AVAudioPlayer(data: data)
            switch effect {
            case .select:  player.volume = 0.45
            case .capture: player.volume = 1.0
            default:       player.volume = 0.82
            }
            player.prepareToPlay()
            player.play()
            activePlayers.removeAll { !$0.isPlaying }
            activePlayers.append(player)
        } catch {
            // 忽略单次播放异常
        }
    }

    private func triggerHaptic(_ effect: Effect) {
        switch effect {
        case .select:
            lightImpact.impactOccurred(intensity: 0.7)
            lightImpact.prepare()
        case .move:
            mediumImpact.impactOccurred(intensity: 0.82)
            mediumImpact.prepare()
        case .capture:
            // 重击拍子震动：主重击 + 35ms 后的木子回弹余震
            heavyImpact.impactOccurred(intensity: 1.0)
            heavyImpact.prepare()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.035) { [weak self] in
                self?.mediumImpact.impactOccurred(intensity: 0.78)
                self?.mediumImpact.prepare()
            }
        case .check:
            notificationFeedback.notificationOccurred(.warning)
            heavyImpact.impactOccurred(intensity: 0.92)
            notificationFeedback.prepare()
        case .victory:
            notificationFeedback.notificationOccurred(.success)
            notificationFeedback.prepare()
        case .defeat:
            notificationFeedback.notificationOccurred(.error)
            notificationFeedback.prepare()
        }
    }

    // MARK: - 内存 WAV 合成器（清脆木质落子声 / 厚重吃子拍击声 / 将军提示音 / 胜负古风弦音）

    private func prebuildSounds() {
        soundBuffers[.select] = synthesizeWoodTap(duration: 0.045, baseFreq: 680, gain: 0.35, doubleKnock: false, crispBoost: false)
        soundBuffers[.move] = synthesizeWoodTap(duration: 0.095, baseFreq: 420, gain: 0.82, doubleKnock: false, crispBoost: false)
        soundBuffers[.capture] = synthesizeWoodTap(duration: 0.190, baseFreq: 278, gain: 1.0, doubleKnock: true, crispBoost: true)
        soundBuffers[.check] = synthesizeCheckChime()
        soundBuffers[.victory] = synthesizePentatonicArpeggio(frequencies: [523.25, 659.25, 783.99, 1046.50], step: 0.085)
        soundBuffers[.defeat] = synthesizePentatonicArpeggio(frequencies: [440.0, 392.0, 329.63], step: 0.12)
    }

    private func synthesizeWoodTap(
        duration: Double,
        baseFreq: Double,
        gain: Double,
        doubleKnock: Bool,
        crispBoost: Bool
    ) -> Data {
        let sampleRate = 44_100
        let totalSamples = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: totalSamples)
        var rng: UInt32 = 0x1234_5678

        func nextNoise() -> Double {
            rng = rng &* 1_664_525 &+ 1_013_904_223
            let normalized = Double(rng >> 16) / 65535.0
            return normalized * 2.0 - 1.0
        }

        for i in 0..<totalSamples {
            let t = Double(i) / Double(sampleRate)
            // 主木质共振包络
            let env = exp(-t * (crispBoost ? 40.0 : 48.0))
            let knock = sin(2.0 * .pi * baseFreq * t) * 0.56
                + sin(2.0 * .pi * (baseFreq * 2.26) * t) * (crispBoost ? 0.34 : 0.28)
                + sin(2.0 * .pi * (baseFreq * 3.85) * t) * (crispBoost ? 0.22 : 0.14)
            // 落子瞬间清脆硬木高频瞬态
            let clickEnv = exp(-t * (crispBoost ? 210.0 : 260.0))
            let click = nextNoise() * clickEnv * (crispBoost ? 0.64 : 0.42)

            var val = (knock * env + click) * gain

            if doubleKnock && t >= 0.018 {
                let t2 = t - 0.018
                let env2 = exp(-t2 * 36.0)
                let knock2 = sin(2.0 * .pi * (baseFreq * 0.86) * t2) * 0.68
                    + sin(2.0 * .pi * (baseFreq * 2.05) * t2) * 0.34
                let click2 = nextNoise() * exp(-t2 * 190.0) * 0.48
                val += (knock2 * env2 + click2) * gain * 0.82
            }

            let clamped = max(-1.0, min(1.0, val))
            samples[i] = Int16(clamped * Double(Int16.max))
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private func synthesizeCheckChime() -> Data {
        let sampleRate = 44_100
        let duration = 0.34
        let totalSamples = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: totalSamples)

        for i in 0..<totalSamples {
            let t = Double(i) / Double(sampleRate)
            // 短促醒目的磬声 + 警示双音
            let env1 = exp(-t * 14.0)
            let tone1 = sin(2.0 * .pi * 740.0 * t) * 0.55 + sin(2.0 * .pi * 1480.0 * t) * 0.22
            var val = tone1 * env1 * 0.72

            if t >= 0.095 {
                let t2 = t - 0.095
                let env2 = exp(-t2 * 12.0)
                let tone2 = sin(2.0 * .pi * 987.77 * t2) * 0.6 + sin(2.0 * .pi * 1975.5 * t2) * 0.18
                val += tone2 * env2 * 0.75
            }

            let clamped = max(-1.0, min(1.0, val))
            samples[i] = Int16(clamped * Double(Int16.max))
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private func synthesizePentatonicArpeggio(frequencies: [Double], step: Double) -> Data {
        let sampleRate = 44_100
        let duration = Double(frequencies.count) * step + 0.35
        let totalSamples = Int(Double(sampleRate) * duration)
        var samples = [Int16](repeating: 0, count: totalSamples)

        for i in 0..<totalSamples {
            let t = Double(i) / Double(sampleRate)
            var sum = 0.0
            for (idx, freq) in frequencies.enumerated() {
                let start = Double(idx) * step
                if t >= start {
                    let dt = t - start
                    let env = min(1.0, dt / 0.008) * exp(-dt * 7.5)
                    let note = sin(2.0 * .pi * freq * dt) * 0.65
                        + sin(2.0 * .pi * freq * 2.0 * dt) * 0.25
                        + sin(2.0 * .pi * freq * 3.0 * dt) * 0.10
                    sum += note * env * 0.42
                }
            }
            let clamped = max(-1.0, min(1.0, sum))
            samples[i] = Int16(clamped * Double(Int16.max))
        }
        return encodeWAV(samples: samples, sampleRate: sampleRate)
    }

    private func encodeWAV(samples: [Int16], sampleRate: Int) -> Data {
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = 36 + dataSize
        let byteRate = UInt32(sampleRate * 2)
        var data = Data()
        data.reserveCapacity(44 + Int(dataSize))

        func appendUInt32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }
        func appendUInt16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendUInt32(chunkSize)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendUInt32(16)             // PCM fmt chunk size
        appendUInt16(1)              // PCM format
        appendUInt16(1)              // Mono
        appendUInt32(UInt32(sampleRate))
        appendUInt32(byteRate)
        appendUInt16(2)              // Block align
        appendUInt16(16)             // Bits per sample
        data.append(contentsOf: "data".utf8)
        appendUInt32(dataSize)

        samples.withUnsafeBufferPointer { buffer in
            for s in buffer {
                var le = s.littleEndian
                withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
            }
        }
        return data
    }
}
