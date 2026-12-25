import AVFoundation

/// Every sound in Halcyon 96 is synthesized here at launch; there are no audio files.
final class Sound {
    static let shared = Sound()

    enum Effect: Hashable {
        case chime, shutdown, post, ding, error, click, open, close, minimize
        case seek, solved, squash, hit, lifeLost, patch, fanfare, firework
        case dtmf(Character), busy, handshake, connect
        case coin, pickup, door, push, splash, step, ouch
        /// Halcyon Mail: a new letter, a dial-in with nothing new, a code lock opening.
        case mail, dialIn, unlock
        /// The hiccup screen and its runaway bits.
        case hiccup, bit
        /// An earthquake, and a pinball bumper.
        case rumble, pop
        /// One Tune Box cell: a pitch row (0-7) in a voice, or a drum row (8-10).
        case note(Int, Int)
    }

    private let rate = 44_100.0
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private var cache: [Effect: AVAudioPCMBuffer] = [:]
    private let format: AVAudioFormat
    private var sessionReady = false
    private let queue = DispatchQueue(label: "halcyon.sound")
    private let loopPlayer = AVAudioPlayerNode()
    /// One-shot songs (startup tune previews) get their own player so they never stop a Tune Box loop.
    private let previewPlayer = AVAudioPlayerNode()
    /// Which Tune Box window owns the loop right now.
    private var loopOwner: UUID?

    /// Posted with the new owner (or nil) whenever a window's loop is taken over or stopped by the system.
    static let loopOwnerChanged = Notification.Name("HalcyonLoopOwnerChanged")

    var enabled: Bool { Prefs.shared.soundOn }

    private init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        for _ in 0..<10 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        for p in [loopPlayer, previewPlayer] {
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
        }
        engine.mainMixerNode.outputVolume = 0.9

        // Calls, Siri, alarms and headphone changes stop the engine. It restarts on the next
        // sound (startIfNeeded); a playing loop is gone, so tell its window.
        let nc = NotificationCenter.default
        nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            guard let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            self?.loopLost()
        }
        nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            self?.loopLost()
        }
    }

    /// Main thread only. Starts (or restarts) the engine; playing a node on a stopped engine would crash.
    private func startIfNeeded() -> Bool {
        if engine.isRunning { return true }
        do {
            if !sessionReady {
                try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
                sessionReady = true
            }
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
        } catch {
            return false
        }
        return engine.isRunning
    }

    private func loopLost() {
        guard loopOwner != nil else { return }
        loopOwner = nil
        NotificationCenter.default.post(name: Self.loopOwnerChanged, object: nil)
    }

    /// Builds the slower buffers ahead of time so the boot chime starts on cue.
    func warmUp() {
        guard enabled else { return }
        queue.async {
            for e in [Effect.chime, .post, .click, .open, .close, .ding] { _ = self.buffer(e) }
        }
    }

    func play(_ e: Effect, volume: Float = 1) {
        guard enabled else { return }
        queue.async {
            let buf = self.buffer(e)
            DispatchQueue.main.async {
                guard self.enabled, self.startIfNeeded() else { return }
                let p = self.players[self.next]
                self.next = (self.next + 1) % self.players.count
                p.stop()
                p.volume = volume
                p.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
                p.play()
            }
        }
    }

    func stopAll() {
        DispatchQueue.main.async {
            self.players.forEach { $0.stop() }
            self.previewPlayer.stop()
            self.loopPlayer.stop()
            self.loopLost()
        }
    }

    // MARK: Tune Box playback

    /// Plays `make()` (rendered off the main thread) round and round until `stopLoop`.
    /// Calling it again from the same owner swaps the loop at the next bar line; another
    /// owner takes the loop over and the old owner hears about it via `loopOwnerChanged`.
    func playLoop(owner: UUID, _ make: @escaping () -> [Float], started: @escaping (Date) -> Void = { _ in }) {
        guard enabled else { return }
        queue.async {
            let buf = self.makeBuffer(make(), peak: 0.8)
            DispatchQueue.main.async {
                guard self.enabled, self.startIfNeeded() else { return }
                if self.loopOwner != owner {
                    self.loopPlayer.stop()
                    self.loopOwner = owner
                    NotificationCenter.default.post(name: Self.loopOwnerChanged, object: owner)
                }
                let wasPlaying = self.loopPlayer.isPlaying
                self.loopPlayer.scheduleBuffer(buf, at: nil, options: wasPlaying ? [.loops, .interruptsAtLoop] : [.loops], completionHandler: nil)
                if !wasPlaying {
                    self.loopPlayer.play()
                    started(Date())
                }
            }
        }
    }

    /// Stops the loop if `owner` still owns it (nil stops whatever is playing).
    func stopLoop(owner: UUID? = nil) {
        DispatchQueue.main.async {
            guard owner == nil || owner == self.loopOwner else { return }
            self.loopPlayer.stop()
            self.loopOwner = nil
        }
    }

    /// One-shot playback of rendered samples (e.g. a tune used as the startup sound).
    func playSamples(_ make: @escaping () -> [Float]) {
        guard enabled else { return }
        queue.async {
            let buf = self.makeBuffer(make(), peak: 0.8)
            DispatchQueue.main.async {
                guard self.enabled, self.startIfNeeded() else { return }
                self.previewPlayer.stop()
                self.previewPlayer.scheduleBuffer(buf, at: nil, options: [], completionHandler: nil)
                self.previewPlayer.play()
            }
        }
    }

    private func makeBuffer(_ samples: [Float], peak target: Float) -> AVAudioPCMBuffer {
        var s = samples.isEmpty ? [0] : samples
        let peak = s.map(abs).max() ?? 1
        if peak > target { let g = target / peak; for i in s.indices { s[i] *= g } }
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(s.count))!
        b.frameLength = AVAudioFrameCount(s.count)
        s.withUnsafeBufferPointer { src in b.floatChannelData![0].update(from: src.baseAddress!, count: s.count) }
        return b
    }

    /// Renders a Tune Box pattern. `loop` folds the ringing tails back to the start so it repeats seamlessly.
    func renderTune(_ t: Tune, times: Int = 1, loop: Bool) -> [Float] {
        let step = 60.0 / Double(t.bpm) / 4
        let total = n(step * Double(Tune.steps * times))
        var s = [Float](repeating: 0, count: total + n(2.2))
        for k in 0..<(Tune.steps * times) {
            let at = Double(k) * step
            for r in 0..<Tune.rows where t[r, k % Tune.steps] {
                voice(&s, at: at, row: r, voice: t.voice, len: step)
            }
        }
        guard loop else { return s }
        for i in total..<s.count { s[i % total] += s[i] }
        return Array(s[0..<total])
    }

    private func voice(_ s: inout [Float], at t: Double, row: Int, voice: Int, len: Double) {
        if row >= Tune.notes {
            switch row - Tune.notes {
            case 0: sine(&s, at: t, f: 150, dur: 0.2, amp: 0.55, slideTo: 42, fade: 0.09)
            case 1: noise(&s, at: t, dur: 0.15, amp: 0.32, smooth: 0.75); sine(&s, at: t, f: 190, dur: 0.06, amp: 0.16)
            default: noise(&s, at: t, dur: 0.045, amp: 0.16, smooth: 1)
            }
            return
        }
        let f = Tune.freqs[row]
        switch voice {
        case 0: bell(&s, at: t, f: f, amp: 0.2, decay: 0.32)
        case 1:
            square(&s, at: t, f: f, dur: len * 0.92, amp: 0.07)
            square(&s, at: t, f: f * 2, dur: len * 0.35, amp: 0.025)
        case 2:
            sine(&s, at: t, f: f, dur: len * 1.9, amp: 0.13, fade: 0.05)
            sine(&s, at: t, f: f * 2, dur: len * 1.9, amp: 0.06, fade: 0.05)
            sine(&s, at: t, f: f * 3, dur: len * 1.9, amp: 0.03, fade: 0.05)
        case 3:
            // Pluck (SoundWave 16): bright at first, the high harmonics die away fastest.
            bell(&s, at: t, f: f, amp: 0.22, decay: 0.22, partials: [(1, 1), (2, 0.5), (3, 0.3), (4, 0.18), (5, 0.1)])
        default:
            // Synth (SoundWave 16): two slightly detuned saw-ish stacks.
            for (k, a) in [(1.0, Float(0.07)), (2.0, 0.035), (3.0, 0.022), (4.0, 0.015)] {
                sine(&s, at: t, f: f * k, dur: len * 1.4, amp: a, fade: 0.04)
                sine(&s, at: t, f: f * k * 1.006, dur: len * 1.4, amp: a * 0.8, fade: 0.04)
            }
        }
    }

    // MARK: synthesis

    private func buffer(_ e: Effect) -> AVAudioPCMBuffer {
        if let b = cache[e] { return b }
        var s = render(e)
        let peak = s.map(abs).max() ?? 1
        if peak > 0 { let g = Float(0.85) / max(peak, 0.85); for i in s.indices { s[i] *= g } }
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(s.count))!
        b.frameLength = AVAudioFrameCount(s.count)
        s.withUnsafeBufferPointer { src in b.floatChannelData![0].update(from: src.baseAddress!, count: s.count) }
        cache[e] = b
        return b
    }

    private func n(_ seconds: Double) -> Int { Int(seconds * rate) }

    /// Bell-like partial stack with exponential decay.
    private func bell(_ s: inout [Float], at t: Double, f: Double, amp: Float, decay: Double, partials: [(Double, Float)] = [(1, 1), (2, 0.28), (3.01, 0.1), (4.2, 0.05)]) {
        let start = n(t), len = min(s.count - start, n(decay * 5))
        guard len > 0 else { return }
        for i in 0..<len {
            let tt = Double(i) / rate
            let env = Float(min(1, tt / 0.006) * exp(-tt / decay))
            var v: Float = 0
            for (k, a) in partials { v += a * Float(sin(2 * .pi * f * k * tt)) * Float(exp(-tt * (k - 1) * 1.5)) }
            s[start + i] += v * env * amp
        }
    }

    /// Soft pad of a few detuned harmonics with a slow swell.
    private func pad(_ s: inout [Float], at t: Double, f: Double, dur: Double, amp: Float) {
        let start = n(t), len = min(s.count - start, n(dur))
        guard len > 0 else { return }
        for i in 0..<len {
            let tt = Double(i) / rate
            let env = Float(min(1, tt / 0.5) * min(1, (dur - tt) / 1.4))
            var v = 0.0
            for (k, a) in [(1.0, 1.0), (2.0, 0.35), (3.0, 0.15), (4.0, 0.06)] {
                v += a * (sin(2 * .pi * f * k * tt) + sin(2 * .pi * f * 1.003 * k * tt)) * 0.5
            }
            s[start + i] += Float(v) * env * amp
        }
    }

    private func square(_ s: inout [Float], at t: Double, f: Double, dur: Double, amp: Float, slideTo: Double? = nil) {
        let start = n(t), len = min(s.count - start, n(dur))
        guard len > 0 else { return }
        var ph = 0.0
        for i in 0..<len {
            let k = Double(i) / Double(len)
            let fr = slideTo.map { f + ($0 - f) * k } ?? f
            ph += fr / rate
            let env = Float(min(1, Double(i) / 80) * min(1, Double(len - i) / 300))
            s[start + i] += (ph.truncatingRemainder(dividingBy: 1) < 0.5 ? 1 : -1) * amp * env
        }
    }

    private func sine(_ s: inout [Float], at t: Double, f: Double, dur: Double, amp: Float, slideTo: Double? = nil, fade: Double = 0.01) {
        let start = n(t), len = min(s.count - start, n(dur))
        guard len > 0 else { return }
        var ph = 0.0
        for i in 0..<len {
            let k = Double(i) / Double(len)
            let fr = slideTo.map { f * pow($0 / f, k) } ?? f
            ph += fr / rate
            let tt = Double(i) / rate, rem = Double(len - i) / rate
            let env = Float(min(1, tt / 0.004) * min(1, rem / fade))
            s[start + i] += Float(sin(2 * .pi * ph)) * amp * env
        }
    }

    private func noise(_ s: inout [Float], at t: Double, dur: Double, amp: Float, smooth: Float = 0.3) {
        let start = n(t), len = min(s.count - start, n(dur))
        guard len > 0 else { return }
        var y: Float = 0
        for i in 0..<len {
            y += (Float.random(in: -1...1) - y) * smooth
            let env = Float(Double(len - i) / Double(len))
            s[start + i] += y * amp * env
        }
    }

    /// Small Schroeder reverb so the chimes ring in a room.
    private func reverb(_ dry: [Float], wet: Float, size: Double = 1) -> [Float] {
        var out = dry
        let combs = [29.7, 37.1, 41.1, 43.7].map { Int($0 * size * rate / 1000) }
        var sum = [Float](repeating: 0, count: dry.count)
        for d in combs {
            var buf = [Float](repeating: 0, count: d), idx = 0
            for i in dry.indices {
                let y = buf[idx]
                buf[idx] = dry[i] + y * 0.8
                sum[i] += y
                idx = (idx + 1) % d
            }
        }
        for (ms, g) in [(5.0, Float(0.7)), (1.7, Float(0.7))] {
            let d = Int(ms * rate / 1000)
            var buf = [Float](repeating: 0, count: d), idx = 0
            for i in sum.indices {
                let b = buf[idx]
                let y = -g * sum[i] + b
                buf[idx] = sum[i] + g * y
                sum[i] = y
                idx = (idx + 1) % d
            }
        }
        for i in out.indices { out[i] = dry[i] * (1 - wet * 0.5) + sum[i] * wet * 0.25 }
        return out
    }

    private static let dtmfRows: [Character: Double] = ["1": 697, "2": 697, "3": 697, "4": 770, "5": 770, "6": 770, "7": 852, "8": 852, "9": 852, "*": 941, "0": 941, "#": 941]
    private static let dtmfCols: [Character: Double] = ["1": 1209, "4": 1209, "7": 1209, "*": 1209, "2": 1336, "5": 1336, "8": 1336, "0": 1336, "3": 1477, "6": 1477, "9": 1477, "#": 1477]

    private func render(_ e: Effect) -> [Float] {
        switch e {
        case .chime:
            // A rolled F-major-add-9 swell that lands on a high bell: the Halcyon startup sound.
            var s = [Float](repeating: 0, count: n(5.2))
            pad(&s, at: 0, f: 87.31, dur: 4.4, amp: 0.10)
            pad(&s, at: 0.05, f: 174.61, dur: 4.2, amp: 0.10)
            pad(&s, at: 0.4, f: 261.63, dur: 3.8, amp: 0.07)
            let roll: [(Double, Double, Float)] = [(0.00, 349.23, 0.30), (0.12, 440.00, 0.26), (0.24, 523.25, 0.26),
                                                   (0.36, 783.99, 0.24), (0.52, 659.25, 0.22), (0.70, 1046.50, 0.26),
                                                   (1.10, 1567.98, 0.16), (1.12, 1396.91, 0.10)]
            for (t, f, a) in roll { bell(&s, at: t, f: f, amp: a, decay: 0.9) }
            bell(&s, at: 1.6, f: 698.46, amp: 0.18, decay: 1.4)
            bell(&s, at: 1.6, f: 880.00, amp: 0.14, decay: 1.4)
            return reverb(s, wet: 0.9, size: 1.6)
        case .shutdown:
            var s = [Float](repeating: 0, count: n(4.0))
            pad(&s, at: 0, f: 130.81, dur: 3.0, amp: 0.10)
            for (i, f) in [1046.50, 783.99, 622.25, 523.25, 392.00].enumerated() {
                bell(&s, at: Double(i) * 0.22, f: f, amp: 0.26, decay: 0.8)
            }
            return reverb(s, wet: 0.9, size: 1.6)
        case .post:
            var s = [Float](repeating: 0, count: n(0.2))
            square(&s, at: 0, f: 988, dur: 0.16, amp: 0.25)
            return s
        case .ding:
            var s = [Float](repeating: 0, count: n(1.4))
            bell(&s, at: 0, f: 1174.66, amp: 0.35, decay: 0.35)
            bell(&s, at: 0.09, f: 880.00, amp: 0.30, decay: 0.45)
            return reverb(s, wet: 0.6)
        case .error:
            var s = [Float](repeating: 0, count: n(0.4))
            square(&s, at: 0, f: 196, dur: 0.12, amp: 0.2)
            square(&s, at: 0.16, f: 147, dur: 0.16, amp: 0.2)
            return s
        case .click:
            var s = [Float](repeating: 0, count: n(0.03))
            noise(&s, at: 0, dur: 0.012, amp: 0.25, smooth: 0.6)
            sine(&s, at: 0, f: 2400, dur: 0.008, amp: 0.15)
            return s
        case .open:
            var s = [Float](repeating: 0, count: n(0.12))
            sine(&s, at: 0, f: 520, dur: 0.09, amp: 0.25, slideTo: 1300, fade: 0.04)
            return s
        case .close:
            var s = [Float](repeating: 0, count: n(0.12))
            sine(&s, at: 0, f: 1100, dur: 0.09, amp: 0.22, slideTo: 420, fade: 0.04)
            return s
        case .minimize:
            var s = [Float](repeating: 0, count: n(0.14))
            sine(&s, at: 0, f: 900, dur: 0.12, amp: 0.18, slideTo: 300, fade: 0.05)
            return s
        case .seek:
            // A hard-disk head skittering to a new cluster.
            var s = [Float](repeating: 0, count: n(0.12))
            for k in 0..<4 { noise(&s, at: Double(k) * 0.022, dur: 0.012, amp: 0.3, smooth: 0.7) }
            sine(&s, at: 0.09, f: 180, dur: 0.02, amp: 0.2)
            return s
        case .solved:
            var s = [Float](repeating: 0, count: n(0.9))
            for (i, f) in [523.25, 659.25, 783.99, 1046.50].enumerated() { square(&s, at: Double(i) * 0.09, f: f, dur: 0.08, amp: 0.12) }
            square(&s, at: 0.38, f: 1046.5, dur: 0.4, amp: 0.1)
            square(&s, at: 0.38, f: 1318.5, dur: 0.4, amp: 0.06)
            return s
        case .squash:
            var s = [Float](repeating: 0, count: n(0.14))
            noise(&s, at: 0, dur: 0.1, amp: 0.4, smooth: 0.25)
            square(&s, at: 0, f: 300, dur: 0.07, amp: 0.12, slideTo: 80)
            return s
        case .hit:
            var s = [Float](repeating: 0, count: n(0.1))
            square(&s, at: 0, f: 420, dur: 0.06, amp: 0.15, slideTo: 620)
            return s
        case .lifeLost:
            var s = [Float](repeating: 0, count: n(0.5))
            square(&s, at: 0, f: 440, dur: 0.4, amp: 0.16, slideTo: 110)
            return s
        case .patch:
            var s = [Float](repeating: 0, count: n(0.6))
            for k in 0..<8 { square(&s, at: Double(k) * 0.05, f: 600 + Double(k) * 120, dur: 0.05, amp: 0.1) }
            noise(&s, at: 0.35, dur: 0.25, amp: 0.3)
            return s
        case .fanfare:
            var s = [Float](repeating: 0, count: n(2.2))
            let notes: [(Double, Double, Double)] = [(0, 523.25, 0.12), (0.14, 523.25, 0.12), (0.28, 523.25, 0.12), (0.42, 659.25, 0.3),
                                                     (0.78, 587.33, 0.12), (0.92, 659.25, 0.12), (1.06, 783.99, 0.9)]
            for (t, f, d) in notes { square(&s, at: t, f: f, dur: d, amp: 0.11); square(&s, at: t, f: f / 2, dur: d, amp: 0.06) }
            return s
        case .firework:
            var s = [Float](repeating: 0, count: n(0.7))
            sine(&s, at: 0, f: 300, dur: 0.25, amp: 0.1, slideTo: 1600)
            noise(&s, at: 0.25, dur: 0.4, amp: 0.35, smooth: 0.4)
            return s
        case .dtmf(let c):
            var s = [Float](repeating: 0, count: n(0.2))
            if let a = Self.dtmfRows[c], let b = Self.dtmfCols[c] {
                sine(&s, at: 0, f: a, dur: 0.18, amp: 0.25)
                sine(&s, at: 0, f: b, dur: 0.18, amp: 0.25)
            }
            return s
        case .busy:
            var s = [Float](repeating: 0, count: n(1.6))
            for k in 0..<3 {
                sine(&s, at: Double(k) * 0.5, f: 480, dur: 0.25, amp: 0.2)
                sine(&s, at: Double(k) * 0.5, f: 620, dur: 0.25, amp: 0.2)
            }
            return s
        case .handshake:
            // Original modem squeal: answer tone, warble, two bursts of hiss.
            var s = [Float](repeating: 0, count: n(3.0))
            sine(&s, at: 0, f: 2100, dur: 0.7, amp: 0.16)
            for k in 0..<10 { sine(&s, at: 0.75 + Double(k) * 0.06, f: k % 2 == 0 ? 1200 : 2400, dur: 0.06, amp: 0.13) }
            noise(&s, at: 1.4, dur: 0.5, amp: 0.25, smooth: 0.9)
            for k in 0..<14 { square(&s, at: 1.9 + Double(k) * 0.04, f: [980, 1650, 1180, 1850][k % 4], dur: 0.04, amp: 0.06) }
            noise(&s, at: 2.45, dur: 0.5, amp: 0.2, smooth: 0.95)
            return s
        case .connect:
            var s = [Float](repeating: 0, count: n(0.6))
            for (i, f) in [784.0, 1046.5, 1568.0].enumerated() { sine(&s, at: Double(i) * 0.1, f: f, dur: 0.25, amp: 0.2, fade: 0.1) }
            return s
        case .coin:
            var s = [Float](repeating: 0, count: n(0.25))
            square(&s, at: 0, f: 988, dur: 0.06, amp: 0.12)
            square(&s, at: 0.06, f: 1319, dur: 0.16, amp: 0.12)
            return s
        case .pickup:
            var s = [Float](repeating: 0, count: n(0.35))
            for (i, f) in [523.25, 659.25, 783.99, 1046.5].enumerated() { square(&s, at: Double(i) * 0.05, f: f, dur: 0.05, amp: 0.1) }
            return s
        case .door:
            var s = [Float](repeating: 0, count: n(0.4))
            noise(&s, at: 0, dur: 0.05, amp: 0.3, smooth: 0.5)
            square(&s, at: 0.05, f: 110, dur: 0.25, amp: 0.12, slideTo: 220)
            return s
        case .push:
            var s = [Float](repeating: 0, count: n(0.12))
            noise(&s, at: 0, dur: 0.1, amp: 0.25, smooth: 0.15)
            return s
        case .splash:
            var s = [Float](repeating: 0, count: n(0.5))
            noise(&s, at: 0, dur: 0.45, amp: 0.35, smooth: 0.5)
            sine(&s, at: 0, f: 400, dur: 0.2, amp: 0.15, slideTo: 120)
            return s
        case .step:
            var s = [Float](repeating: 0, count: n(0.04))
            square(&s, at: 0, f: 220, dur: 0.025, amp: 0.06)
            return s
        case .ouch:
            var s = [Float](repeating: 0, count: n(0.5))
            square(&s, at: 0, f: 600, dur: 0.12, amp: 0.15, slideTo: 300)
            square(&s, at: 0.14, f: 300, dur: 0.3, amp: 0.15, slideTo: 90)
            return s
        case .mail:
            // A short modem chirp, then a bright three-note "you have mail" bell.
            var s = [Float](repeating: 0, count: n(1.6))
            for k in 0..<6 { sine(&s, at: Double(k) * 0.035, f: k % 2 == 0 ? 1200 : 2200, dur: 0.035, amp: 0.08) }
            for (i, f) in [783.99, 987.77, 1318.51].enumerated() { bell(&s, at: 0.3 + Double(i) * 0.13, f: f, amp: 0.26, decay: 0.4) }
            return reverb(s, wet: 0.5)
        case .dialIn:
            var s = [Float](repeating: 0, count: n(1.1))
            sine(&s, at: 0, f: 2100, dur: 0.3, amp: 0.1)
            for k in 0..<8 { sine(&s, at: 0.32 + Double(k) * 0.05, f: k % 2 == 0 ? 1200 : 2400, dur: 0.05, amp: 0.08) }
            noise(&s, at: 0.75, dur: 0.3, amp: 0.12, smooth: 0.9)
            return s
        case .unlock:
            var s = [Float](repeating: 0, count: n(1.4))
            noise(&s, at: 0, dur: 0.03, amp: 0.4, smooth: 0.5)
            square(&s, at: 0.05, f: 180, dur: 0.06, amp: 0.15)
            for (i, f) in [523.25, 659.25, 783.99, 1046.5, 1318.51].enumerated() { bell(&s, at: 0.2 + Double(i) * 0.08, f: f, amp: 0.22, decay: 0.5) }
            return reverb(s, wet: 0.6)
        case .hiccup:
            var s = [Float](repeating: 0, count: n(0.9))
            for k in 0..<10 { square(&s, at: Double(k) * 0.07, f: 900 - Double(k) * 70 + (k % 2 == 0 ? 120 : 0), dur: 0.06, amp: 0.12) }
            noise(&s, at: 0.7, dur: 0.15, amp: 0.25, smooth: 0.3)
            return s
        case .bit:
            var s = [Float](repeating: 0, count: n(0.12))
            square(&s, at: 0, f: 1568, dur: 0.04, amp: 0.1)
            square(&s, at: 0.04, f: 2093, dur: 0.06, amp: 0.1)
            return s
        case .rumble:
            var s = [Float](repeating: 0, count: n(1.4))
            noise(&s, at: 0, dur: 1.3, amp: 0.5, smooth: 0.97)
            sine(&s, at: 0, f: 48, dur: 1.2, amp: 0.35, slideTo: 30, fade: 0.4)
            return s
        case .pop:
            var s = [Float](repeating: 0, count: n(0.18))
            sine(&s, at: 0, f: 520, dur: 0.12, amp: 0.3, slideTo: 260, fade: 0.05)
            square(&s, at: 0, f: 1040, dur: 0.03, amp: 0.06)
            return s
        case .note(let row, let v):
            var s = [Float](repeating: 0, count: n(1.2))
            voice(&s, at: 0, row: row, voice: v, len: 0.18)
            return s
        }
    }
}
