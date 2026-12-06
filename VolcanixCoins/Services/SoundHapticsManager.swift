import AVFoundation
import UIKit

/// Procedural audio synthesizer + tactile haptics engine for Volcanix Coins.
/// Synthesizes volcanic spins, coin chimes, eruptions, and jackpot fanfares natively via AVAudioEngine.
@MainActor
final class SoundHapticsManager: ObservableObject {
    @Published var soundEnabled: Bool {
        didSet { UserDefaults.standard.set(soundEnabled, forKey: "vx_sound_enabled") }
    }
    @Published var hapticsEnabled: Bool {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "vx_haptics_enabled") }
    }

    private var audioEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private let sampleRate: Double = 44100.0
    private var audioReady = false

    init() {
        self.soundEnabled = UserDefaults.standard.object(forKey: "vx_sound_enabled") as? Bool ?? true
        self.hapticsEnabled = UserDefaults.standard.object(forKey: "vx_haptics_enabled") as? Bool ?? true
        setupAudio()
    }

    private func setupAudio() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            let engine = AVAudioEngine()
            let node = AVAudioPlayerNode()
            engine.attach(node)
            let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
            engine.connect(node, to: engine.mainMixerNode, format: format)
            try engine.start()
            self.audioEngine = engine
            self.playerNode = node
            self.audioReady = true
        } catch {
            self.audioReady = false
        }
    }

    func playTap() {
        if hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        playTone(freqStart: 540, freqEnd: 720, duration: 0.045, volume: 0.14)
    }

    func playSpin() {
        if hapticsEnabled {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
        playTone(freqStart: 220, freqEnd: 410, duration: 0.12, volume: 0.18)
    }

    func playCoinLand() {
        if hapticsEnabled {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
        playTone(freqStart: 880, freqEnd: 1320, duration: 0.09, volume: 0.18)
    }

    func playEruption() {
        if hapticsEnabled {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        }
        playTone(freqStart: 130, freqEnd: 65, duration: 0.28, volume: 0.26)
    }

    func playWin() {
        if hapticsEnabled {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        playArpeggio(freqs: [523.25, 659.25, 783.99, 1046.50], stepDuration: 0.075, volume: 0.2)
    }

    func playGrandJackpot() {
        if hapticsEnabled {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        playArpeggio(freqs: [523.25, 659.25, 783.99, 1046.50, 1318.51, 1567.98], stepDuration: 0.085, volume: 0.24)
    }

    func playLoss() {
        if hapticsEnabled {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
        playArpeggio(freqs: [392.0, 349.23, 293.66], stepDuration: 0.11, volume: 0.18)
    }

    private func playTone(freqStart: Double, freqEnd: Double, duration: Double, volume: Float) {
        guard soundEnabled, audioReady, let node = playerNode else { return }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return }
        buffer.frameLength = frameCount
        guard let channel = buffer.floatChannelData?[0] else { return }

        var phase = 0.0
        for i in 0..<Int(frameCount) {
            let t = Double(i) / Double(frameCount)
            let freq = freqStart + (freqEnd - freqStart) * t
            let env = Float(sin(.pi * t))
            channel[i] = Float(sin(phase)) * volume * env
            phase += 2.0 * .pi * freq / sampleRate
        }
        schedule(buffer, on: node)
    }

    private func playArpeggio(freqs: [Double], stepDuration: Double, volume: Float) {
        guard soundEnabled, audioReady, let node = playerNode else { return }
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }
        let stepFrames = Int(sampleRate * stepDuration)
        let totalFrames = stepFrames * freqs.count
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(totalFrames)) else { return }
        buffer.frameLength = AVAudioFrameCount(totalFrames)
        guard let channel = buffer.floatChannelData?[0] else { return }

        for (stepIdx, freq) in freqs.enumerated() {
            let base = stepIdx * stepFrames
            for i in 0..<stepFrames {
                let t = Double(i) / Double(stepFrames)
                let env = Float(sin(.pi * t))
                let sample = sin(2.0 * .pi * freq * Double(i) / sampleRate)
                channel[base + i] = Float(sample) * volume * env
            }
        }
        schedule(buffer, on: node)
    }

    private func schedule(_ buffer: AVAudioPCMBuffer, on node: AVAudioPlayerNode) {
        if let engine = audioEngine, !engine.isRunning {
            try? engine.start()
        }
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !node.isPlaying {
            node.play()
        }
    }
}
