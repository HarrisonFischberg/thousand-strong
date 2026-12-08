import AVFoundation
import QuartzCore

enum SFX: String, CaseIterable {
    case shot, hit, gateBreak, bossHit, win, lose, uiTap, warning
    /// Crowd feedback (exp_crowd_sounds): a rising chime for a bigger gain, a low thud for a loss.
    case gainSmall, gainMid, gainBig, squadLoss

    /// Which chime a pickup of `gain` soldiers plays: bigger gain, higher and longer.
    static func squadGain(_ gain: Int) -> SFX {
        gain >= 20 ? .gainBig : gain >= 5 ? .gainMid : .gainSmall
    }

    /// Minimum seconds between two plays, so a 60-unit squad doesn't machine-gun the mixer.
    var minInterval: CFTimeInterval {
        switch self {
        case .shot: return 0.07
        case .hit: return 0.05
        default: return 0.03
        }
    }

    var volume: Float {
        switch self {
        case .shot: return 0.35
        case .hit: return 0.4
        default: return 0.9
        }
    }
}

/// Plays short SFX through a small pool of player nodes plus one looping music node.
/// Every sound is synthesized at launch; to swap in real assets, add files named after
/// the `SFX` raw values (and `music`) to Resources/Audio and `loadBundled` will prefer them.
final class AudioManager {
    static let shared = AudioManager()

    var soundEnabled = true
    var musicEnabled = true { didSet { updateMusic() } }

    private let engine = AVAudioEngine()
    private let musicPlayer = AVAudioPlayerNode()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [SFX: AVAudioPCMBuffer] = [:]
    private var musicBuffer: AVAudioPCMBuffer?
    private var lastPlayed: [SFX: CFTimeInterval] = [:]
    private var nextPlayer = 0
    private var ready = false
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    func start() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        let format = self.format
        DispatchQueue.global(qos: .userInitiated).async {
            var made: [SFX: AVAudioPCMBuffer] = [:]
            for sfx in SFX.allCases {
                made[sfx] = Self.loadBundled(sfx.rawValue, format: format) ?? Synth.buffer(for: sfx, format: format)
            }
            let music = Self.loadBundled("music", format: format) ?? Synth.musicLoop(format: format)
            DispatchQueue.main.async { self.finishSetup(buffers: made, music: music) }
        }
    }

    private func finishSetup(buffers: [SFX: AVAudioPCMBuffer], music: AVAudioPCMBuffer?) {
        self.buffers = buffers
        musicBuffer = music
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        engine.attach(musicPlayer)
        engine.connect(musicPlayer, to: engine.mainMixerNode, format: format)
        musicPlayer.volume = 0.35
        do {
            try engine.start()
            ready = true
            updateMusic()
        } catch {
            ready = false
        }
    }

    func play(_ sfx: SFX) {
        guard ready, soundEnabled, let buffer = buffers[sfx] else { return }
        let now = CACurrentMediaTime()
        if let last = lastPlayed[sfx], now - last < sfx.minInterval { return }
        lastPlayed[sfx] = now
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.volume = sfx.volume
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
    }

    private func updateMusic() {
        guard ready, let musicBuffer else { return }
        if musicEnabled {
            if !musicPlayer.isPlaying {
                musicPlayer.scheduleBuffer(musicBuffer, at: nil, options: .loops)
                musicPlayer.play()
            }
        } else {
            musicPlayer.stop()
        }
    }

    /// Bundled replacement files must be 44.1 kHz mono to match the player format.
    private static func loadBundled(_ name: String, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        for ext in ["caf", "wav", "m4a"] {
            guard let url = Bundle.main.url(forResource: name, withExtension: ext),
                  let file = try? AVAudioFile(forReading: url),
                  file.processingFormat.sampleRate == format.sampleRate,
                  file.processingFormat.channelCount == format.channelCount,
                  let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                                frameCapacity: AVAudioFrameCount(file.length)),
                  (try? file.read(into: buffer)) != nil else { continue }
            return buffer
        }
        return nil
    }
}

/// Tiny offline synthesizer for the placeholder sound set.
enum Synth {
    static let rate = 44_100.0

    static func make(_ seconds: Double, format: AVAudioFormat, _ sample: (Double) -> Double) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(seconds * rate)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        for i in 0..<Int(frames) {
            data[i] = Float(max(-1, min(1, sample(Double(i) / rate))))
        }
        return buf
    }

    static func square(_ phase: Double) -> Double { phase.truncatingRemainder(dividingBy: 1) < 0.5 ? 1 : -1 }
    static func saw(_ phase: Double) -> Double { 2 * phase.truncatingRemainder(dividingBy: 1) - 1 }
    static func tri(_ phase: Double) -> Double { 1 - 4 * abs(phase.truncatingRemainder(dividingBy: 1) - 0.5) }
    static func sin2pi(_ phase: Double) -> Double { sin(2 * .pi * phase) }
    static func noise() -> Double { Double.random(in: -1...1) }

    /// Sequence of notes, each `step` long, rendered with `wave` and a decaying envelope.
    static func arpeggio(_ freqs: [Double], step: Double, wave: @escaping (Double) -> Double, amp: Double,
                         format: AVAudioFormat) -> AVAudioPCMBuffer? {
        make(step * Double(freqs.count) + 0.1, format: format) { t in
            let idx = min(Int(t / step), freqs.count - 1)
            let local = t - Double(idx) * step
            return wave(freqs[idx] * t) * amp * exp(-local * 9)
        }
    }

    static func buffer(for sfx: SFX, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        switch sfx {
        case .shot:
            return make(0.07, format: format) { t in
                let f = 1100 - 9000 * t
                return square(f * t) * 0.18 * exp(-t * 45)
            }
        case .hit:
            var lp = 0.0
            return make(0.06, format: format) { t in
                lp += (noise() - lp) * 0.35
                return lp * 0.5 * exp(-t * 60)
            }
        case .gateBreak:
            return make(0.32, format: format) { t in
                let notes = [988.0, 1319, 1976]
                let idx = min(Int(t / 0.07), 2)
                let tone = sin(2 * .pi * notes[idx] * t) * 0.35 * exp(-(t - Double(idx) * 0.07) * 14)
                return tone + noise() * 0.08 * exp(-t * 18)
            }
        case .bossHit:
            var lp = 0.0
            return make(0.4, format: format) { t in
                lp += (noise() - lp) * 0.08
                let f = 75 - 40 * t
                return sin(2 * .pi * f * t) * 0.8 * exp(-t * 7) + lp * 0.6 * exp(-t * 10)
            }
        case .win:
            return arpeggio([523, 659, 784, 1047, 1319], step: 0.11, wave: tri, amp: 0.45, format: format)
        case .lose:
            return arpeggio([392, 330, 262, 196], step: 0.18, wave: saw, amp: 0.25, format: format)
        case .uiTap:
            return make(0.04, format: format) { t in sin(2 * .pi * 1400 * t) * 0.3 * exp(-t * 90) }
        case .gainSmall:
            return arpeggio([1047, 1319], step: 0.05, wave: sin2pi, amp: 0.3, format: format)
        case .gainMid:
            return arpeggio([1175, 1568, 2093], step: 0.05, wave: sin2pi, amp: 0.32, format: format)
        case .gainBig:
            return arpeggio([1319, 1760, 2349, 3136], step: 0.05, wave: sin2pi, amp: 0.34, format: format)
        case .squadLoss:
            var lp = 0.0
            return make(0.3, format: format) { t in
                lp += (noise() - lp) * 0.12
                let f = 150 - 280 * t
                return sin(2 * .pi * max(f, 45) * t) * 0.7 * exp(-t * 12) + lp * 0.3 * exp(-t * 20)
            }
        case .warning:
            return make(0.9, format: format) { t in
                let f = Int(t / 0.15) % 2 == 0 ? 660.0 : 880.0
                return square(f * t) * 0.16 * (t.truncatingRemainder(dividingBy: 0.15) < 0.12 ? 1 : 0)
            }
        }
    }

    /// 8-second loop at 120 bpm: kick, saw bass, and a soft minor arpeggio.
    static func musicLoop(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let beat = 0.5
        let bassNotes = [55.0, 55, 43.65, 49]          // A1 A1 F1 G1, one per bar
        let chords: [[Double]] = [[220, 261.6, 329.6], [220, 261.6, 329.6], [174.6, 220, 261.6], [196, 246.9, 293.7]]
        var lp = 0.0
        return make(8.0, format: format) { t in
            let bar = min(Int(t / 2.0), 3)
            let inBeat = t.truncatingRemainder(dividingBy: beat)
            let kick = sin(2 * .pi * (50 + 120 * exp(-inBeat * 30)) * inBeat) * exp(-inBeat * 12) * 0.55
            let sixteenth = beat / 4
            let inSix = t.truncatingRemainder(dividingBy: sixteenth)
            let bassRaw = saw(bassNotes[bar] * t) * (Int(t / sixteenth) % 2 == 0 ? 1 : 0.6)
            lp += (bassRaw - lp) * 0.05
            let bass = lp * 0.5 * exp(-inSix * 6)
            let chord = chords[bar]
            let arpNote = chord[Int(t / sixteenth) % chord.count] * 2
            let arp = tri(arpNote * t) * 0.12 * exp(-inSix * 14)
            return kick + bass + arp
        }
    }
}
