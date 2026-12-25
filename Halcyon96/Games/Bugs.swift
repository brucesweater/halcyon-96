import SwiftUI

/// Y2K BUGS: it is 23:59 on 31 December 1999. Bugs crawl down the calendar toward
/// the system date. Squash them for one minute until the year 2000 arrives.
/// Quick squashes in a row build a combo (x2, x3, x4); a miss, an escaped bug or a pause
/// breaks it. With 16 seconds to go the Millennium Bug comes down, and it takes many taps.
final class BugsGame: ObservableObject {
    enum Phase { case title, playing, won, lost }
    /// `backup` is a blue disk that gives a life back; `millennium` is the boss.
    enum Kind { case mite, runner, beetle, patch, backup, millennium }

    struct Bug {
        var x: CGFloat, y: CGFloat
        var baseX: CGFloat
        var speed: CGFloat
        var wobble: CGFloat
        var phase: CGFloat
        var kind: Kind
        var hp: Int
        var drift: CGFloat = 0
        var maxHP = 1
        /// Seconds left of the white flash after a hit (the Millennium Bug).
        var hit: CGFloat = 0

        /// Power-ups fall too, but never hurt the date.
        var harmless: Bool { kind.isDisk }
    }

    struct Bit { var x, y, vx, vy: CGFloat; var life: CGFloat; var color: Color; var size: CGFloat }
    struct Splat { var x, y: CGFloat; var age: CGFloat; var color: Color; var seed: Int }
    /// Floating text: points, combo steps, "+1 LIFE".
    struct Pop { var x, y: CGFloat; var text: String; var color: Color; var age: CGFloat = 0; var big = false }

    static let length: Double = 60
    static let headerH: CGFloat = 36, footerH: CGFloat = 40
    /// When the Millennium Bug comes down, and when the last-ten-seconds countdown starts.
    static let bossAt: Double = 44, rushAt: Double = 50
    static let yellow = Color(hex: 0xF2CF4A), red = Color(hex: 0xC8402E), orange = Color(hex: 0xE8822C)

    /// What the overlays show; follows `state` one runloop later so the
    /// render pass never publishes.
    @Published private(set) var phase = Phase.title
    /// True once a finished game's last effects have played out, so the loop can stop.
    @Published private(set) var resting = false
    private(set) var state = Phase.title
    var score = 0
    var bugs: [Bug] = []
    var bits: [Bit] = []
    var splats: [Splat] = []
    var pops: [Pop] = []
    var lives = 3
    /// Easy: slower bugs, more patches, 5 lives. Hard: faster, busier, 2 lives.
    @Published var difficulty = Prefs.shared.startingDifficulty("bugs")
    var maxLives: Int { difficulty.pick(5, 3, 2) }
    var elapsed: Double = 0
    var spawnIn: Double = 0.6
    var flash: Double = 0
    /// Seconds of screen shake left (a bug got to the date).
    var shake: Double = 0
    var lastTick: Date?
    var size = CGSize(width: 300, height: 400)
    var fireworkIn: Double = 0
    /// Fireworks after midnight stop after a while so the window can rest.
    var fireworksLeft: Double = 0
    var newBest = false
    var turbo = false

    /// Squashes in a row; resets on a miss, an escaped bug or when `chainLeft` runs out.
    var chain = 0
    var chainLeft: Double = 0
    var bestMult = 1
    var squashedCount = 0
    var bossSpawned = false
    var bossBeaten = false
    var bannerLeft: Double = 0
    var backupsLeft = 1
    private var lastCount = 0
    private var restQueued = false

    /// How long the combo waits for the next squash (only while bugs are on screen).
    var chainWindow: Double { difficulty.pick(2.4, 2.0, 1.7) }
    /// x2 after 4 squashes in a row, x3 after 10, x4 after 18.
    var mult: Int { chain >= 18 ? 4 : chain >= 10 ? 3 : chain >= 4 ? 2 : 1 }

    func start() {
        bugs = []; bits = []; splats = []; pops = []
        lives = maxLives; score = 0; elapsed = 0; spawnIn = 0.6; flash = 0; shake = 0
        chain = 0; chainLeft = 0; bestMult = 1; squashedCount = 0
        bossSpawned = false; bossBeaten = false; bannerLeft = 0; lastCount = 0
        backupsLeft = difficulty.pick(2, 1, 1)
        lastTick = nil
        turbo = Turbo.on
        newBest = false
        restQueued = false
        resting = false
        state = .playing
        phase = .playing
        Sound.shared.play(.click)
    }

    var clock: String {
        let s = min(60, Int(elapsed))
        return s >= 60 ? "01/01/2000 00:00:00" : String(format: "12/31/1999 23:59:%02d", s)
    }

    // MARK: simulation

    func step(_ now: Date) {
        let dt = min(0.05, lastTick.map { now.timeIntervalSince($0) } ?? 0) * (turbo ? Turbo.factor : 1)
        lastTick = now
        let t = CGFloat(dt)
        flash = max(0, flash - dt)
        shake = max(0, shake - dt)
        bannerLeft = max(0, bannerLeft - dt)

        for i in bits.indices { bits[i].x += bits[i].vx * t; bits[i].y += bits[i].vy * t; bits[i].vy += 260 * t; bits[i].life -= t }
        bits.removeAll { $0.life <= 0 }
        for i in splats.indices { splats[i].age += t }
        splats.removeAll { $0.age > 2.5 }
        for i in pops.indices { pops[i].age += t; pops[i].y -= (pops[i].big ? 22 : 36) * t }
        pops.removeAll { $0.age > ($0.big ? 1.2 : 0.8) }

        if state == .won {
            fireworksLeft -= dt
            fireworkIn -= dt
            if fireworksLeft > 0 {
                if fireworkIn <= 0 { firework(); fireworkIn = Double.random(in: 0.35...0.8) }
            } else if bits.isEmpty { rest() }
            return
        }
        if state == .lost {
            if bits.isEmpty && pops.isEmpty && shake <= 0 { rest() }
            return
        }
        guard state == .playing else { return }

        elapsed += dt
        if elapsed >= Self.length { win(); return }
        #if DEBUG
        // -bugsAuto YES: squash the lowest bug a few times a second (for testing the ending).
        if Prefs.flag("bugsAuto"), Int(elapsed * 4) != Int((elapsed - dt) * 4), let low = bugs.max(by: { $0.y < $1.y }) {
            DispatchQueue.main.async { self.tap(CGPoint(x: low.x, y: low.y)) }
        }
        #endif

        // The combo only runs down while there is something to squash.
        if chain > 0, bugs.contains(where: { !$0.harmless }) {
            chainLeft -= dt
            if chainLeft <= 0 { chain = 0 }
        }

        // The last ten seconds tick out loud.
        if elapsed >= Self.rushAt {
            let left = Int((Self.length - elapsed).rounded(.up))
            if left != lastCount {
                lastCount = left
                Sound.shared.play(left <= 3 ? .bit : .click, volume: 0.6)
            }
        }

        if !bossSpawned && elapsed >= Self.bossAt { spawnBoss() }

        spawnIn -= dt
        if spawnIn <= 0 {
            spawn()
            let k = elapsed / Self.length
            spawnIn = (1.5 - 1.1 * k) * difficulty.pick(1.35, 1.0, 0.75) * Double.random(in: 0.7...1.2) * (elapsed >= Self.rushAt ? 0.8 : 1)
        }

        let bottom = size.height - Self.footerH
        for i in bugs.indices.reversed() {
            var b = bugs[i]
            let boss = b.kind == .millennium
            b.phase += t * (b.kind == .runner ? 9 : boss ? 3 : 5)
            b.y += b.speed * t
            b.baseX += b.drift * t
            b.drift *= 0.94
            b.hit = max(0, b.hit - t)
            let edge: CGFloat = boss ? 30 : 16
            b.x = min(max(edge, b.baseX + sin(b.phase) * b.wobble), size.width - edge)
            bugs[i] = b
            if b.y > bottom - (boss ? 22 : 6) {
                bugs.remove(at: i)
                if b.harmless { continue }
                hurt(b, bottom)
                if lives <= 0 { lose(); return }
            }
        }
    }

    /// A bug reached the system date: lose a life (two for the Millennium Bug), shake, flash red.
    private func hurt(_ b: Bug, _ bottom: CGFloat) {
        let boss = b.kind == .millennium
        lives = max(0, lives - (boss ? 2 : 1))
        flash = boss ? 0.8 : 0.5
        shake = boss ? 0.6 : 0.35
        chain = 0
        chainLeft = 0
        Sound.shared.play(boss ? .rumble : .lifeLost)
        Events.ouch()
        burst(b.x, bottom - 4, color: Self.red, n: boss ? 24 : 10)
    }

    private func spawn() {
        let k = elapsed / Self.length
        let r = Double.random(in: 0..<1)
        let kind: Kind
        let patch = difficulty.pick(0.08, 0.05, 0.03), busy = difficulty.pick(0.5, 1.0, 1.5)
        let backup = lives < maxLives && backupsLeft > 0 && elapsed > 12 && !bugs.contains { $0.kind == .backup }
            && Double.random(in: 0..<1) < difficulty.pick(0.07, 0.05, 0.04)
        if backup { kind = .backup; backupsLeft -= 1 }
        else if r < patch && elapsed > 8 { kind = .patch }
        else if r < patch + 0.25 * k * busy { kind = .runner }
        else if r < patch + 0.1 + 0.4 * k * busy { kind = .beetle }
        else { kind = .mite }
        let x = CGFloat.random(in: 26...(size.width - 26))
        let base: CGFloat = (30 + CGFloat(k) * 32) * difficulty.pick(0.75, 1.0, 1.3)
        let speed: CGFloat
        switch kind {
        case .mite: speed = base * CGFloat.random(in: 0.9...1.3)
        case .runner: speed = base * 2.1
        case .beetle: speed = base * 0.75
        case .patch, .backup: speed = 70
        case .millennium: speed = base
        }
        bugs.append(Bug(x: x, y: Self.headerH + 6, baseX: x, speed: speed, wobble: kind.isDisk ? 6 : CGFloat.random(in: 6...22),
                        phase: CGFloat.random(in: 0...6), kind: kind, hp: kind == .beetle ? 2 : 1))
    }

    /// The Millennium Bug: slow, tough, and timed to reach the date a few seconds before midnight.
    private func spawnBoss() {
        bossSpawned = true
        let hp = difficulty.pick(6, 9, 12)
        let top = Self.headerH + 30, travel = size.height - Self.footerH - 22 - top
        let x = size.width / 2
        bugs.append(Bug(x: x, y: top, baseX: x, speed: travel / CGFloat(difficulty.pick(14, 12, 10)), wobble: min(40, size.width * 0.18),
                        phase: 0, kind: .millennium, hp: hp, maxHP: hp))
        bannerLeft = 2.4
        Sound.shared.play(.rumble)
    }

    func tap(_ p: CGPoint) {
        guard state == .playing else { return }
        var best: Int?
        var bestY: CGFloat = -1
        for (i, b) in bugs.enumerated() {
            let r: CGFloat = b.kind == .millennium ? 42 : b.kind == .beetle ? 32 : 28
            if hypot(b.x - p.x, b.y - p.y) < r && b.y > bestY { best = i; bestY = b.y }
        }
        guard let i = best else { miss(p); return }
        var b = bugs[i]
        switch b.kind {
        case .patch:
            bugs.remove(at: i)
            Sound.shared.play(.patch)
            burst(b.x, b.y, color: Self.yellow, n: 18)
            // The patch fixes every bug on screen but leaves disks alone and only dents the Millennium Bug.
            var n = 0
            for j in bugs.indices.reversed() where !bugs[j].harmless {
                if bugs[j].kind == .millennium {
                    bugs[j].hp -= 3
                    bugs[j].hit = 0.25
                    if bugs[j].hp <= 0 { let boss = bugs.remove(at: j); bossDown(boss) }
                    continue
                }
                squashFX(bugs[j])
                bugs.remove(at: j)
                n += 1
            }
            squashedCount += n
            squashed(50 + n * 10, b.x, b.y)
        case .backup:
            bugs.remove(at: i)
            Sound.shared.play(.coin)
            Haptics.success()
            burst(b.x, b.y, color: Color(hex: 0x3A7BD5), n: 14)
            if lives < maxLives {
                lives += 1
                pops.append(Pop(x: b.x, y: b.y - 14, text: T("+1 LIFE"), color: Color(hex: 0x3A7BD5), big: true))
            } else {
                squashed(100, b.x, b.y)
            }
        case .millennium:
            b.hp -= 1
            b.hit = 0.12
            if b.hp <= 0 {
                bugs.remove(at: i)
                bossDown(b)
                return
            }
            // Knocked back up the page, and a little angrier each time.
            b.y = max(Self.headerH + 24, b.y - 12)
            b.speed *= 1.05
            bugs[i] = b
            Sound.shared.play(.hit)
            burst(b.x, b.y, color: Self.color(.millennium), n: 5)
            squashed(20, b.x, b.y - 20)
            // Every third hit shakes a mite loose.
            if b.hp % 3 == 0 {
                let d: CGFloat = Bool.random() ? -1 : 1
                bugs.append(Bug(x: b.x, y: b.y + 10, baseX: b.x, speed: 50, wobble: 8, phase: 0, kind: .mite, hp: 1, drift: d * 180))
            }
        case .beetle where b.hp > 1:
            b.hp -= 1
            bugs.remove(at: i)
            Sound.shared.play(.hit)
            burst(b.x, b.y, color: Self.color(.beetle), n: 6)
            squashed(15, b.x, b.y)
            for d in [-1.0, 1.0] as [CGFloat] {
                bugs.append(Bug(x: b.x, y: b.y, baseX: b.x, speed: b.speed * 1.4, wobble: 8, phase: 0, kind: .mite, hp: 1, drift: d * 160))
            }
        default:
            bugs.remove(at: i)
            Sound.shared.play(.squash)
            squashFX(b)
            squashedCount += 1
            squashed(b.kind == .runner ? 25 : 10, b.x, b.y)
        }
    }

    /// One more squash for the combo: scores `base` times the multiplier and shows the points.
    private func squashed(_ base: Int, _ x: CGFloat, _ y: CGFloat) {
        let before = mult
        chain += 1
        chainLeft = chainWindow
        let m = mult
        bestMult = max(bestMult, m)
        let pts = base * m
        score += pts
        pops.append(Pop(x: x, y: y - 8, text: "+\(pts)", color: m > 1 ? Self.orange : UI.ink))
        if m > before {
            pops.append(Pop(x: x, y: y - 30, text: T("x{0}", m) + "!", color: Self.red, big: true))
            // Each step of the combo rings a higher note.
            Sound.shared.play(.note([4, 2, 0][min(2, m - 2)], 3))
        }
    }

    /// A tap on empty paper: a puff of dust, and the combo is gone.
    private func miss(_ p: CGPoint) {
        for _ in 0..<4 {
            let a = CGFloat.random(in: 0..<(2 * .pi)), v = CGFloat.random(in: 30...70)
            bits.append(Bit(x: p.x, y: p.y, vx: cos(a) * v, vy: sin(a) * v - 30, life: 0.3, color: UI.shadow, size: UI.px * 1.5))
        }
        if chain >= 4 { pops.append(Pop(x: p.x, y: p.y - 10, text: T("MISS"), color: UI.shadow)) }
        chain = 0
        chainLeft = 0
    }

    private func bossDown(_ b: Bug) {
        bossBeaten = true
        squashedCount += 1
        Sound.shared.play(.solved)
        Haptics.success()
        for k in 0..<3 {
            splats.append(Splat(x: b.x + CGFloat(k - 1) * 14, y: b.y + CGFloat(k % 2) * 8, age: 0, color: Self.color(.millennium), seed: Int.random(in: 0..<1000)))
        }
        burst(b.x, b.y, color: Self.color(.millennium), n: 16)
        burst(b.x, b.y, color: Color(hex: 0x7CF08A), n: 16)
        burst(b.x, b.y, color: Self.yellow, n: 10)
        squashed(250, b.x, b.y)
        pops.append(Pop(x: size.width / 2, y: size.height * 0.4, text: T("Y2K BUG SQUASHED!"), color: Self.red, big: true))
    }

    private func squashFX(_ b: Bug) {
        let c = Self.color(b.kind)
        splats.append(Splat(x: b.x, y: b.y, age: 0, color: c, seed: Int.random(in: 0..<1000)))
        burst(b.x, b.y, color: c, n: 8)
    }

    private func burst(_ x: CGFloat, _ y: CGFloat, color: Color, n: Int) {
        for _ in 0..<n {
            let a = CGFloat.random(in: 0..<(2 * .pi)), v = CGFloat.random(in: 60...180)
            bits.append(Bit(x: x, y: y, vx: cos(a) * v, vy: sin(a) * v - 60, life: CGFloat.random(in: 0.4...0.8), color: color, size: UI.px * 2))
        }
    }

    private func firework() {
        let x = CGFloat.random(in: 40...(size.width - 40)), y = CGFloat.random(in: 60...(size.height * 0.55))
        let colors = [Self.yellow, Color(hex: 0x4FC3C9), Color(hex: 0xF2A6BE), Self.orange, Color(hex: 0xA6DC70), .white]
        let c = colors.randomElement()!
        for k in 0..<26 {
            let a = CGFloat(k) / 26 * 2 * .pi, v = CGFloat.random(in: 90...150)
            bits.append(Bit(x: x, y: y, vx: cos(a) * v, vy: sin(a) * v, life: CGFloat.random(in: 0.8...1.3), color: c, size: UI.px * 2))
        }
        Sound.shared.play(.firework, volume: 0.6)
    }

    private func win() {
        elapsed = Self.length
        for b in bugs { squashFX(b) }
        bugs.removeAll()
        chain = 0
        score += lives * 100
        set(.won)
        fireworkIn = 0.3
        fireworksLeft = 8
        record()
        Sound.shared.play(.fanfare)
        Events.win("bugs")
        Events.finish("bugs", score: score, won: true, difficulty: difficulty, turbo: turbo)
    }

    private func set(_ s: Phase) {
        state = s
        DispatchQueue.main.async { self.phase = s }
    }

    /// The last effects have finished: let the view pause its loop.
    private func rest() {
        guard !restQueued else { return }
        restQueued = true
        DispatchQueue.main.async { if self.state != .playing { self.resting = true } }
    }

    private func lose() {
        chain = 0
        set(.lost)
        record()
        Sound.shared.play(.error)
        Events.finish("bugs", score: score, won: false, difficulty: difficulty, turbo: turbo)
    }

    private func record() {
        let best = Prefs.shared.record("bugs", difficulty)
        if score > best {
            newBest = best > 0
            // record() runs inside the Canvas drawing pass; settings publish changes, so save afterwards.
            let (d, s) = (difficulty, score)
            DispatchQueue.main.async { Prefs.shared.setRecord("bugs", d, s) }
        }
    }

    static func color(_ k: Kind) -> Color {
        switch k {
        case .mite: Color(hex: 0x3E9A48)
        case .runner: red
        case .beetle: Color(hex: 0x7A4AA8)
        case .patch: yellow
        case .backup: Color(hex: 0x3A7BD5)
        case .millennium: Color(hex: 0x3A2A4A)
        }
    }

    // MARK: sprites (head points down: they are walking toward the date)

    static let mite = [
        ["k.....k", ".k...k.", "..kkk..", "kkCCCkk", "..CCC..", "kkCCCkk", "..kkk..", ".k.k.k."],
        [".k...k.", "k.....k", "..kkk..", ".kCCCk.", "k.CCC.k", ".kCCCk.", "..kkk..", "k..k..k"],
    ]
    static let beetle = [
        ["..k......k..", "...k....k...", "....kkkk....", "..kkCCCCkk..", ".kCCCCkCCCCk", "kCCCCCkCCCCCk", "kCCCCCkCCCCCk", ".kCCCCkCCCCk.", "..kkCCCCkk..", "....kwwk....", "...k.kk.k...", "..k......k.."],
        ["...k....k...", "..k......k..", "....kkkk....", "..kkCCCCkk..", "kkCCCCkCCCCkk", ".kCCCCkCCCCk.", "kCCCCCkCCCCCk", "kkCCCCkCCCCkk", "..kkCCCCkk..", "....kwwk....", "..k..kk..k..", "...k....k..."],
    ]
    static let patch = ["kkkkkkkkk.", "kyywwwwyyk", "kyywwkwyyk", "kyywwwwyyk", "kyyyyyyyyk", "kyykkkkyyk", "kykwwwwkyk", "kykwwwwkyk", "kykwwwwkyk", "kkkkkkkkkk"]
    /// The BACKUP disk: blue, with a red cross on its label.
    static let backup = ["kkkkkkkkk.", "kbbwwwwbbk", "kbbwwkwbbk", "kbbwwwwbbk", "kbbbbbbbbk", "kbkkkkkkbk", "kbkwrrwkbk", "kbkrrrrkbk", "kbkwrrwkbk", "kkkkkkkkkk"]
    /// The Millennium Bug wears "00" on its shell and has red eyes.
    static let millennium = [
        ["..k..........k..", "...k........k...", "....kkkkkkkk....", "..kkCCCCCCCCkk..", "kkCCCgggCgggCCkk", ".kCCCgCgCgCgCCk.", "kkCCCgCgCgCgCCkk",
         ".kCCCgCgCgCgCCk.", "kkCCCgggCgggCCkk", "..kCCCCCCCCCCk..", "...kkCCCCCCkk...", "....kwrkkrwk....", "...k..kkkk..k...", "..k..k....k..k.."],
        ["...k........k...", "..k..........k..", "....kkkkkkkk....", "..kkCCCCCCCCkk..", ".kCCCgggCgggCCk.", "kkCCCgCgCgCgCCkk", ".kCCCgCgCgCgCCk.",
         "kkCCCgCgCgCgCCkk", ".kCCCgggCgggCCk.", "..kCCCCCCCCCCk..", "...kkCCCCCCkk...", "....kwrkkrwk....", "..k...kkkk...k..", "...k..k..k..k..."],
    ]

    func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let p = UI.px * 2.5

        if shake > 0 {
            let a = CGFloat(shake) * 14
            ctx.translateBy(x: .random(in: -a...a), y: .random(in: -a...a))
        }

        for s in splats {
            let a = max(0, 1 - s.age / 2.5)
            var rng = s.seed
            for _ in 0..<7 {
                rng = (rng &* 1103515245 &+ 12345) & 0x7fffffff
                let dx = CGFloat(rng % 9) - 4, dy = CGFloat((rng / 9) % 9) - 4
                ctx.fill(Path(CGRect(x: s.x + dx * p * 0.8, y: s.y + dy * p * 0.8, width: p * 1.5, height: p * 1.5)), with: .color(s.color.opacity(0.55 * a)))
            }
        }

        // The last ten seconds, big and faint behind the bugs.
        if state == .playing && elapsed >= Self.rushAt {
            let left = Self.length - elapsed
            let pulse = left - left.rounded(.down)
            ctx.draw(Text("\(Int(left.rounded(.up)))").font(.halcyon(7, bold: true)).foregroundStyle(Self.red.opacity(0.1 + 0.2 * pulse)),
                     at: CGPoint(x: size.width / 2, y: (Self.headerH + size.height - Self.footerH) / 2))
        }

        for b in bugs {
            let frame = Int(b.phase * 0.6) % 2
            let rows: [String]
            switch b.kind {
            case .mite, .runner: rows = Self.mite[frame]
            case .beetle: rows = Self.beetle[frame]
            case .patch: rows = Self.patch
            case .backup: rows = Self.backup
            case .millennium: rows = Self.millennium[frame]
            }
            let w = CGFloat(rows.map(\.count).max() ?? 0) * p, h = CGFloat(rows.count) * p
            let ox = b.x - w / 2, oy = b.y - h / 2
            let body = b.hit > 0 ? Color.white : b.kind == .beetle && b.hp == 1 ? Color(hex: 0xB08AD8) : Self.color(b.kind)
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    let c: Color
                    switch ch {
                    case "k": c = UI.ink
                    case "C": c = body
                    case "w": c = .white
                    case "y": c = Self.yellow
                    case "b": c = Self.color(.backup)
                    case "r": c = Color(hex: 0xF25A3C)
                    case "g": c = Color(hex: 0x7CF08A)
                    default: continue
                    }
                    ctx.fill(Path(CGRect(x: ox + CGFloat(x) * p, y: oy + CGFloat(y) * p, width: p, height: p)), with: .color(c))
                }
            }
            if b.kind == .millennium {
                // Health bar over its head.
                let bar = CGRect(x: b.x - 24, y: oy - 9, width: 48, height: 5)
                ctx.fill(Path(bar), with: .color(UI.ink))
                ctx.fill(Path(CGRect(x: bar.minX + 1, y: bar.minY + 1, width: (bar.width - 2) * CGFloat(max(0, b.hp)) / CGFloat(b.maxHP), height: 3)),
                         with: .color(Color(hex: 0xF25A3C)))
            }
        }

        if state == .won {
            // Midnight: the room goes dark for the fireworks.
            ctx.fill(Path(CGRect(x: -20, y: -20, width: size.width + 40, height: size.height + 40)), with: .color(Color(hex: 0x0B1030).opacity(0.82)))
        }

        for b in bits {
            ctx.fill(Path(CGRect(x: b.x, y: b.y, width: b.size, height: b.size)), with: .color(b.color.opacity(Double(min(1, b.life * 2)))))
        }

        for o in pops {
            let life: CGFloat = o.big ? 1.2 : 0.8
            let a = Double(min(1, (life - o.age) * 4))
            ctx.draw(Text(o.text).font(.halcyon(o.big ? 1.5 : 1, bold: true)).foregroundStyle(o.color.opacity(a)), at: CGPoint(x: o.x, y: o.y))
        }

        if bannerLeft > 0 && Int(bannerLeft * 6) % 2 == 0 {
            let at = CGPoint(x: size.width / 2, y: Self.headerH + 70)
            ctx.draw(Text(T("MILLENNIUM BUG!")).font(.halcyon(1.75, bold: true)).foregroundStyle(UI.ink), at: CGPoint(x: at.x + UI.px, y: at.y + UI.px))
            ctx.draw(Text(T("MILLENNIUM BUG!")).font(.halcyon(1.75, bold: true)).foregroundStyle(Self.red), at: at)
        }

        if flash > 0 {
            ctx.fill(Path(CGRect(x: -20, y: -20, width: size.width + 40, height: size.height + 40)), with: .color(Self.red.opacity(flash * 0.5)))
        }

        // System date strip. When a bug gets in, the date glitches back to 1900 for a moment.
        let strip = CGRect(x: -20, y: size.height - Self.footerH, width: size.width + 40, height: Self.footerH + 20)
        ctx.fill(Path(strip), with: .color(Color(hex: 0x10201C)))
        let glitch = state == .lost || (state == .playing && flash > 0 && Int(flash * 16) % 2 == 0)
        let dateColor = glitch ? Self.red : Color(hex: 0x7CF08A)
        let date = glitch ? "01/01/1900 00:00:00" : clock
        let midY = size.height - Self.footerH / 2
        ctx.draw(Text(date).font(.halcyon(1.25, bold: true)).foregroundStyle(dateColor), at: CGPoint(x: 10, y: midY), anchor: .leading)
        for i in 0..<maxLives {
            let r = CGRect(x: size.width - 20 - CGFloat(i) * 18, y: midY - 6, width: 12, height: 12)
            ctx.fill(Path(r), with: .color(i < lives ? Color(hex: 0x4FC3C9) : Color(hex: 0x2A3A36)))
            ctx.fill(Path(r.insetBy(dx: 3, dy: 3)), with: .color(i < lives ? .white.opacity(0.8) : .clear))
        }

        // Score in the calendar's header, the combo to its left and the combo timer under it.
        let scoreText = "\(score)"
        ctx.draw(Text(scoreText).font(.halcyon(1.25, bold: true)).foregroundStyle(.white),
                 at: CGPoint(x: size.width - 10, y: Self.headerH / 2), anchor: .trailing)
        if state == .playing && chain > 0 {
            let m = mult
            if m > 1 {
                let x = size.width - 18 - UI.textWidth(scoreText, scale: 1.25, bold: true)
                ctx.draw(Text(T("x{0}", m)).font(.halcyon(1.25, bold: true)).foregroundStyle(Self.yellow),
                         at: CGPoint(x: x, y: Self.headerH / 2), anchor: .trailing)
            }
            let f = CGFloat(max(0, chainLeft / chainWindow))
            ctx.fill(Path(CGRect(x: 0, y: Self.headerH - UI.px * 2, width: size.width * f, height: UI.px * 2)), with: .color(Self.yellow))
        }
    }
}

extension BugsGame.Kind {
    /// The two falling disks.
    var isDisk: Bool { self == .patch || self == .backup }
}

struct BugsView: View {
    @ObservedObject var win: WindowModel
    @EnvironmentObject var prefs: Prefs
    @StateObject private var game = BugsGame()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                CalendarPage()
                TimelineView(.animation(paused: win.minimized || !win.isActive || game.phase == .title || game.resting)) { tl in
                    Canvas { ctx, size in
                        game.size = size
                        game.step(tl.date)
                        game.draw(&ctx, size)
                    }
                }
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture(coordinateSpace: .local).onEnded { e in game.tap(e.location) })

                overlay
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .bevel(.sunken, fill: UI.paper)
        .padding(4)
        .onChange(of: win.isActive) { game.lastTick = nil }
    }

    @ViewBuilder
    private var overlay: some View {
        switch game.phase {
        case .title:
            card {
                Sprite(rows: PixelArt.bug, pixel: 3)
                Text(T("Y2K BUGS")).font(.halcyon(2, bold: true))
                Text(T("It's 11:59 PM on New Year's Eve, 1999. Tap the bugs before they reach the system date!\n\nQuick squashes build a combo; a miss breaks it. Purple bugs split. PATCH squashes everything. BACKUP gives back a life.\n\nLast comes the Millennium Bug. Hold on for 60 seconds."))
                    .font(.halcyon()).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                picker
                if prefs.record("bugs", game.difficulty) > 0 {
                    Text(T("Best score: {0}", prefs.record("bugs", game.difficulty))).font(.halcyon(bold: true)).foregroundStyle(UI.teal)
                }
                Button(T("Start")) { game.start() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
        case .won:
            card {
                Text(T("HAPPY 2000!")).font(.halcyon(2, bold: true)).foregroundStyle(UI.orange)
                Text(T("The computers survived midnight.")).font(.halcyon())
                Text(T("Score {0}", game.score)).font(.halcyon(1.5, bold: true))
                if game.newBest { Text(T("New best!")).font(.halcyon(bold: true)).foregroundStyle(UI.teal) }
                stats
                picker
                Button(T("Play Again")) { game.start() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
            .padding(.top, 120)
        case .lost:
            card {
                Text(T("SYSTEM DATE: 1900")).font(.halcyon(1.5, bold: true)).foregroundStyle(Color(hex: 0xC8402E))
                Text(T("The bugs got in. Your computer thinks it's 1900 now.")).font(.halcyon()).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(T("Score {0}", game.score)).font(.halcyon(1.5, bold: true))
                if game.newBest { Text(T("New best!")).font(.halcyon(bold: true)).foregroundStyle(UI.teal) }
                stats
                picker
                Button(T("Try Again")) { game.start() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
        case .playing:
            if !win.isActive && !win.minimized {
                Text(T("PAUSED")).font(.halcyon(1.5, bold: true)).foregroundStyle(UI.ink).padding(10).bevel(.raised)
            }
        }
    }

    /// How the run went: bugs squashed, the best combo, and the Millennium Bug.
    private var stats: some View {
        VStack(spacing: 4) {
            Text(T("{0} bugs squashed · best combo x{1}", game.squashedCount, game.bestMult)).font(.halcyon())
            if game.bossBeaten {
                Text(T("Millennium Bug squashed!")).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0xC8402E))
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var picker: some View {
        DifficultyPicker(value: game.difficulty) { d in
            prefs.setDifficulty(d, "bugs")
            game.difficulty = d
        }
    }

    private func card<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(spacing: 10, content: c)
            .foregroundStyle(UI.ink)
            .padding(14)
            .frame(maxWidth: 270)
            .bevel(.raised)
            .compositingGroup()
            .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
    }
}

/// December 1999, the page the bugs crawl across.
struct CalendarPage: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(T("DECEMBER 1999")).font(.halcyon(1.25, bold: true)).foregroundStyle(.white)
                Spacer()
            }
            .padding(.horizontal, 10)
            .frame(height: BugsGame.headerH)
            .background(Color(hex: 0xC8402E))
            GeometryReader { g in
                let cw = g.size.width / 7, ch = (g.size.height - BugsGame.footerH - 20) / 5
                ZStack(alignment: .topLeading) {
                    ForEach(0..<7, id: \.self) { d in
                        Text(T("S M T W T F S").split(separator: " ").map(String.init)[d]).font(.halcyon(bold: true)).foregroundStyle(UI.shadow)
                            .frame(width: cw, height: 20)
                            .offset(x: CGFloat(d) * cw)
                    }
                    // 1 December 1999 was a Wednesday.
                    ForEach(1...31, id: \.self) { day in
                        let slot = day + 2
                        Text("\(day)")
                            .font(.halcyon(bold: day == 31))
                            .foregroundStyle(day == 31 ? Color(hex: 0xC8402E) : Color(hex: 0xA8AAA4))
                            .frame(width: cw - 6, height: ch - 6, alignment: .topLeading)
                            .padding(3)
                            .background(day == 31 ? Color(hex: 0xFCE3DE) : Color.clear)
                            .overlay(Rectangle().stroke(Color(hex: 0xE2E2DA), lineWidth: 1))
                            .offset(x: CGFloat(slot % 7) * cw, y: 20 + CGFloat(slot / 7) * ch)
                    }
                }
            }
        }
        .background(Color(hex: 0xFFFDF6))
    }
}
