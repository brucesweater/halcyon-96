import SwiftUI

/// DESKTOP PINBALL: an original table built from the desktop. The bumpers are My Disk,
/// Notepad and Paint, the drain is the Trash. Light H-A-L for a bigger multiplier, knock
/// down the Y2K targets, hit the mailbox three times for mail, and feed the pet's saucer.
/// Tap the left or right half to flip; shake the iPhone (or press Nudge) to nudge.
/// A mission line under the score says what to go for next; each finished mission pays out,
/// and the whole chain (or a big enough score) lights an extra ball. Every drained ball
/// counts up its bonus before the next one comes.
final class PinballGame: ObservableObject {
    typealias P = SIMD2<Double>
    enum Phase { case title, playing, over }

    struct Wall {
        enum Kind: Equatable { case wall, slingL, slingR, drop(Int), mail, gate }
        var a: P
        var b: P
        var kind = Kind.wall
        var bounce = 0.45
    }

    struct Flipper {
        let pivot: P
        let rest: Double
        let up: Double
        var length: Double
        var angle: Double
        var omega = 0.0
        var tip: P { pivot + P(cos(angle), sin(angle)) * length }
    }

    static let W = 300.0, H = 500.0
    static let r = 6.0
    static let lanes = [111.0, 141.0, 171.0]
    static let laneY = 52.0
    static let bumpers = [P(100, 165), P(182, 165), P(141, 216)]
    static let bumperR = 15.0
    static let saucer = P(206, 300)
    static let dropY = [232.0, 254.0, 276.0]
    static let laneStart = P(281, 474)

    /// What the overlays show; follows `state` a moment later so drawing never publishes.
    @Published private(set) var phase = Phase.title
    private(set) var state = Phase.title
    @Published var difficulty = Prefs.shared.startingDifficulty("pinball")

    var walls: [Wall] = []
    var left: Flipper
    var right: Flipper
    var leftDown = false, rightDown = false
    var ball = laneStart, vel = P(0, 0)
    var inLane = true
    var charging = false, charge = 0.0
    var held: Double?
    var score = 0, balls = 3, ballNo = 1, mult = 1
    var lit = [false, false, false]
    var drops = [true, true, true]
    var dropsDownAt: Double?
    var mailHits = 0, bumperHits = 0
    var flashes: [String: Double] = [:]
    var message: (text: String, until: Double)?
    var saveUntil = 0.0
    /// The ball saver works once per ball: a saved ball's relaunch doesn't re-arm it.
    var saverUsed = false
    var tilted = false
    var nudges: [Double] = []
    var now = 0.0
    var last: Double?
    var newBest = false
    var turbo = false

    /// The mission chain, in order. Its progress lives across balls; finishing all five starts it again.
    enum Mission: Int, CaseIterable { case hal, mail, y2k, saucer, bumpers }
    var mission = Mission.hal
    /// How many times round the chain this game, from 1; rewards grow with it.
    var missionSet = 1
    var missionBumps = 0
    var missionsDone = 0
    var missionsThisBall = 0
    /// When the last mission was finished and what it paid, for the HUD's flash.
    var missionDone: (at: Double, reward: Int)?
    var targetHits = 0
    /// Extra balls won this game; the HUD counts them in.
    var extras = 0
    var scoreBallLit = false
    /// Points floating up from where they were scored, in table units.
    struct Pop { var p: P; var text: String; var born: Double; var color: UInt32 }
    var pops: [Pop] = []
    /// The end-of-ball bonus being counted up; the next ball waits until it's done.
    struct Tally {
        var bumpers, targets, missions, mult, total: Int
        var start: Double
        var counted = 0
        var nextTick = 0.0
    }
    var tally: Tally?

    var bumperGoal: Int { difficulty.pick(15, 20, 25) }
    var missionReward: Int { 15_000 * missionSet }
    /// One extra ball a game for reaching this score.
    var extraBallScore: Int { difficulty.pick(100_000, 150_000, 200_000) }

    init() {
        left = Flipper(pivot: P(86, 440), rest: 0.49, up: -0.38, length: 52, angle: 0.49)
        right = Flipper(pivot: P(196, 440), rest: .pi - 0.49, up: .pi + 0.38, length: 52, angle: .pi - 0.49)
        buildTable()
    }

    private func buildTable() {
        var w: [Wall] = []
        // The rounded top, from the left wall over to the shooter lane.
        let c = P(150, 150), rad = 140.0
        var prev = P(10, 150)
        for i in 1...28 {
            let t = Double.pi + Double.pi * Double(i) / 28
            let p = c + P(cos(t), sin(t)) * rad
            w.append(Wall(a: prev, b: p))
            prev = p
        }
        w += [
            Wall(a: P(10, 150), b: P(10, 385)),                  // left side
            // Guides to the flippers, lifted by the flipper's thickness so the ball rolls on smoothly.
            Wall(a: P(12.9, 381), b: P(88.9, 436)),
            Wall(a: P(272, 150), b: P(272, 385)),                // lane wall, playfield side
            Wall(a: P(269.1, 381), b: P(193.1, 436)),
            Wall(a: P(272, 385), b: P(272, 496)),                // lane wall, lower part
            Wall(a: P(290, 150), b: P(290, 496)),                // outer wall of the shooter lane
            Wall(a: P(272, 150), b: P(290, 150), kind: .gate),   // one way: out of the lane only
            Wall(a: P(272, 481), b: P(290, 481)),                // the plunger's tip
            // Slingshots: the slanted edge kicks.
            Wall(a: P(36, 320), b: P(36, 372)), Wall(a: P(36, 372), b: P(72, 396)), Wall(a: P(72, 396), b: P(36, 320), kind: .slingL, bounce: 0.6),
            Wall(a: P(246, 320), b: P(246, 372)), Wall(a: P(246, 372), b: P(210, 396)), Wall(a: P(210, 396), b: P(246, 320), kind: .slingR, bounce: 0.6),
            // The mailbox target on the right.
            Wall(a: P(262, 244), b: P(262, 276), kind: .mail, bounce: 0.6),
        ]
        // Posts between the top lanes.
        for x in [96.0, 126, 156, 186] { w.append(Wall(a: P(x, 36), b: P(x, 66))) }
        // Y2K drop targets on the left.
        for (i, y) in Self.dropY.enumerated() { w.append(Wall(a: P(20, y - 9), b: P(20, y + 9), kind: .drop(i), bounce: 0.5)) }
        walls = w
    }

    var maxBalls: Int { difficulty.pick(5, 3, 3) }
    var gravity: Double { difficulty.pick(560, 620, 700) }
    var saveTime: Double { difficulty.pick(15, 8, 4) }

    func start() {
        score = 0
        message = nil
        balls = maxBalls
        ballNo = 1
        newBest = false
        turbo = Turbo.on
        mission = .hal
        missionSet = 1
        missionBumps = 0
        missionsDone = 0
        missionDone = nil
        extras = 0
        scoreBallLit = false
        pops = []
        tally = nil
        flashes = [:]
        let len = difficulty.pick(56.0, 52, 48)
        left.length = len
        right.length = len
        newBall()
        state = .playing
        phase = .playing
        Sound.shared.play(.open)
    }

    private func newBall() {
        ball = Self.laneStart
        vel = P(0, 0)
        inLane = true
        held = nil
        mult = 1
        lit = [false, false, false]
        drops = [true, true, true]
        dropsDownAt = nil
        mailHits = 0
        bumperHits = 0
        targetHits = 0
        missionsThisBall = 0
        tilted = false
        nudges = []
        saverUsed = false
        saveUntil = 0
    }

    // MARK: controls

    /// Which halves have a finger on them; a drag sends "down" again every time the finger moves.
    private var touching = [false, false]

    func press(_ side: Int, _ down: Bool) {
        let fresh = down && !touching[side]
        touching[side] = down
        guard state == .playing else { return }
        if let t = tally {
            // A new tap hurries the bonus count along (not a finger still flipping at the drain);
            // the flippers rest meanwhile.
            if down { if fresh && now - t.start > 0.5 { skipTally() } } else if side == 0 { leftDown = false } else { rightDown = false }
            return
        }
        if inLane {
            // In the shooter lane, any touch pulls the plunger; letting go launches.
            // A finger lifted here may have been holding a flipper up as the ball drained.
            if !down { if side == 0 { leftDown = false } else { rightDown = false } }
            if down { charging = true } else if charging { launch() }
            return
        }
        guard !tilted else { return }
        if side == 0 {
            if down && !leftDown { Sound.shared.play(.click, volume: 0.6); rotateLanes(-1) }
            leftDown = down
        } else {
            if down && !rightDown { Sound.shared.play(.click, volume: 0.6); rotateLanes(1) }
            rightDown = down
        }
    }

    private func launch() {
        charging = false
        // The weakest launch scales with gravity, so even a quick tap on Hard clears the
        // one-way gate and reaches the top arc instead of resting on the gate.
        vel = P(0, -(700 * (gravity / 560).squareRoot() + 800 * charge))
        charge = 0
        inLane = false
        if !saverUsed { saveUntil = now + saveTime }
        Sound.shared.play(.push)
    }

    /// Lit lanes move with the flippers, like on a real table.
    private func rotateLanes(_ d: Int) {
        guard lit.contains(true) && !lit.allSatisfy({ $0 }) else { return }
        lit = d > 0 ? [lit[2], lit[0], lit[1]] : [lit[1], lit[2], lit[0]]
    }

    /// Shake or the Nudge button: a bump to the ball. Too many and the table tilts.
    func nudge() {
        guard state == .playing, !inLane, held == nil, !tilted, tally == nil else { return }
        vel += P(Double.random(in: -140...140), -170)
        nudges = nudges.filter { now - $0 < 4 } + [now]
        Sound.shared.play(.rumble, volume: 0.4)
        Haptics.pickUp()
        if nudges.count > 3 {
            tilted = true
            leftDown = false
            rightDown = false
            say(T("TILT!"))
            Sound.shared.play(.error)
        } else if nudges.count == 3 {
            say(T("Careful\u{2026}"))
        }
    }

    // MARK: simulation

    func step(_ t: Double) {
        let raw = min(1.0 / 30, last.map { t - $0 } ?? 0)
        last = t
        guard state == .playing else { return }
        let dt = raw * (turbo ? Turbo.factor : 1)
        var remaining = dt
        let h = 1.0 / 480
        while remaining > 0 {
            let s = min(h, remaining)
            sub(s)
            remaining -= s
            if state != .playing { break }
        }
        pops.removeAll { now - $0.born > 0.9 }
    }

    private func sub(_ h: Double) {
        now += h
        #if DEBUG
        if Prefs.flag("pinballAuto") { autopilot() }
        #endif
        if charging { charge = min(1, charge + h) }
        move(&left, leftDown, h)
        move(&right, rightDown, h)
        if let d = dropsDownAt, now - d > 1.2 { drops = [true, true, true]; dropsDownAt = nil }
        if tally != nil { stepTally(); return }

        if inLane { ball = Self.laneStart - P(0, charge * 14); return }
        if let hold = held {
            if now - hold > 1.2 {
                held = nil
                vel = P(-260, -560)
                ball = Self.saucer + P(-12, -12)
                Sound.shared.play(.push)
            }
            return
        }

        vel.y += gravity * h
        let speed = (vel * vel).sum().squareRoot()
        if speed > 1500 { vel *= 1500 / speed }
        ball += vel * h

        for i in walls.indices { collide(i) }
        flipper(left)
        flipper(right)
        for (i, b) in Self.bumpers.enumerated() { bumper(i, b) }
        sensors()

        // Back in the shooter lane after a weak launch.
        if ball.x > 272 && ball.y > 440 && abs(vel.y) < 40 { inLane = true; vel = P(0, 0) }
        if ball.y > Self.H + 10 { drain() }
    }

    private func move(_ f: inout Flipper, _ down: Bool, _ h: Double) {
        let target = down && !tilted ? f.up : f.rest
        let maxStep = 19 * h
        let d = max(-maxStep, min(maxStep, target - f.angle))
        f.angle += d
        f.omega = d / h
    }

    /// Distance from the ball to segment ab: the closest point and the push-out normal.
    private func closest(_ a: P, _ b: P) -> (q: P, n: P, dist: Double) {
        let ab = b - a
        let t = max(0, min(1, ((ball - a) * ab).sum() / max((ab * ab).sum(), 0.0001)))
        let q = a + ab * t
        let d = ball - q
        let dist = (d * d).sum().squareRoot()
        return (q, dist > 0.0001 ? d / dist : P(0, -1), dist)
    }

    private func collide(_ i: Int) {
        let w = walls[i]
        if case .drop(let k) = w.kind, !drops[k] { return }
        let (q, n, dist) = closest(w.a, w.b)
        guard dist < Self.r else { return }
        // The gate only stops balls falling back into the shooter lane.
        if w.kind == .gate && !(vel.y > 0 && n.y < 0) { return }
        let vn = (vel * n).sum()
        ball = q + n * Self.r
        guard vn < 0 else { return }
        vel -= n * (1 + w.bounce) * vn
        switch w.kind {
        case .slingL, .slingR:
            vel += n * 260
            add(100, at: q)
            flashes[w.kind == .slingL ? "slingL" : "slingR"] = now
            Sound.shared.play(.hit, volume: 0.7)
        case .drop(let k):
            drops[k] = false
            if !tilted { targetHits += 1 }
            add(5_000, at: q + P(16, 0))
            flashes["d\(k)"] = now
            Sound.shared.play(.squash)
            if !drops.contains(true) {
                add(25_000, at: P(52, 254), color: 0xF2CF4A)
                say(T("Y2K BUG SQUASHED!"))
                Sound.shared.play(.fanfare)
                dropsDownAt = now
                completed(.y2k, at: P(60, 230))
            }
        case .mail:
            mailHits += 1
            add(3_000, at: P(236, 250))
            flashes["mail"] = now
            if mailHits >= 3 {
                mailHits = 0
                add(25_000, at: P(226, 236), color: 0xF2CF4A)
                say(T("YOU'VE GOT MAIL!"))
                Sound.shared.play(.mail)
                completed(.mail, at: P(226, 218))
            } else {
                Sound.shared.play(.coin, volume: 0.7)
            }
        default:
            if vn < -250 { Sound.shared.play(.step, volume: 0.5) }
        }
    }

    private func flipper(_ f: Flipper) {
        let (q, n, dist) = closest(f.pivot, f.tip)
        let thick = 5.0
        guard dist < Self.r + thick else { return }
        // How fast that part of the flipper is moving.
        let arm = q - f.pivot
        let surface = P(-arm.y, arm.x) * f.omega
        let rel = vel - surface
        let vn = (rel * n).sum()
        ball = q + n * (Self.r + thick)
        guard vn < 0 else { return }
        vel -= n * 1.25 * vn
    }

    private func bumper(_ i: Int, _ c: P) {
        let d = ball - c
        let dist = (d * d).sum().squareRoot()
        guard dist < Self.r + Self.bumperR, dist > 0.001 else { return }
        let n = d / dist
        ball = c + n * (Self.r + Self.bumperR)
        let vn = (vel * n).sum()
        vel -= n * vn * (vn < 0 ? 1.0 : 0)
        vel += n * 420
        bumperHits += 1
        flashes["b\(i)"] = now
        add(1_000, at: c - P(0, Self.bumperR + 4))
        Sound.shared.play(.pop)
        if mission == .bumpers && !tilted {
            missionBumps += 1
            if missionBumps >= bumperGoal { completed(.bumpers, at: c - P(0, 40)) }
        }
    }

    private func sensors() {
        // Top lanes: H, A, L.
        for (i, x) in Self.lanes.enumerated() where !lit[i] && abs(ball.x - x) < 8 && abs(ball.y - Self.laneY) < 8 {
            lit[i] = true
            add(2_000, at: P(x, Self.laneY + 30))
            flashes["lane\(i)"] = now
            Sound.shared.play(.coin, volume: 0.8)
            if lit.allSatisfy({ $0 }) {
                mult = min(5, mult + 1)
                add(10_000, at: P(141, Self.laneY + 44), color: 0xF2CF4A)
                say(T("MULTIPLIER \u{00d7}{0}", mult))
                lit = [false, false, false]
                flashes["hal"] = now
                Sound.shared.play(.solved)
                completed(.hal, at: P(141, Self.laneY + 62))
            }
        }
        // The pet's saucer catches slow balls.
        let d = ball - Self.saucer
        if (d * d).sum() < 81 && (vel * vel).sum() < 700 * 700 {
            held = now
            ball = Self.saucer
            vel = P(0, 0)
            add(10_000, at: Self.saucer - P(0, 20))
            flashes["saucer"] = now
            say(PetStore.shared.pet.map { T("{0} KICKS IT BACK!", $0.design.name.uppercased()) } ?? T("SAUCER!"))
            Sound.shared.play(.pickup)
            completed(.saucer, at: Self.saucer - P(0, 40))
        }
    }

    // MARK: missions and extra balls

    /// What the mission line asks for right now, with its progress.
    var missionText: String {
        switch mission {
        case .hal: return T("Light H-A-L  {0}/3", lit.filter { $0 }.count)
        case .mail: return T("Hit the mailbox  {0}/3", mailHits)
        case .y2k: return T("Knock down Y2K  {0}/3", drops.filter { !$0 }.count)
        case .saucer: return T("Shoot the ball into the pet's saucer")
        case .bumpers: return T("Hit the bumpers  {0}/{1}", missionBumps, bumperGoal)
        }
    }

    /// Something on the table was finished; if it was the current mission, pay out and move on.
    private func completed(_ m: Mission, at p: P) {
        guard m == mission, !tilted, state == .playing else { return }
        let reward = missionReward
        add(reward, multiplied: false, at: p, color: 0x7CF08A)
        missionDone = (now, reward)
        missionsDone += 1
        missionsThisBall += 1
        DispatchQueue.main.async { Haptics.success() }
        if let next = Mission(rawValue: m.rawValue + 1) {
            mission = next
            if next == .bumpers { missionBumps = 0 }
            return
        }
        // The whole chain: a big payout, an extra ball, and round again for more.
        add(50_000 * missionSet, multiplied: false, at: P(141, 200), color: 0xF2CF4A)
        missionSet += 1
        mission = .hal
        extraBall()
        say(T("ALL MISSIONS! EXTRA BALL!"))
        Sound.shared.play(.firework)
    }

    private func extraBall() {
        balls += 1
        extras += 1
        flashes["extra"] = now
    }

    private func drain() {
        if now < saveUntil && !tilted {
            saverUsed = true
            saveUntil = 0
            say(T("BALL SAVED!"))
            Sound.shared.play(.ding)
            newBallKeepingScore()
            return
        }
        Sound.shared.play(.lifeLost)
        DispatchQueue.main.async { Haptics.drop() }
        // The flippers fall, and the bonus is counted up before the next ball.
        leftDown = false
        rightDown = false
        vel = P(0, 0)
        let total = tilted ? 0 : (bumperHits * 500 + targetHits * 1_000 + missionsThisBall * 5_000) * mult
        tally = Tally(bumpers: bumperHits, targets: targetHits, missions: missionsThisBall, mult: mult, total: total, start: now)
    }

    /// How long the count itself takes: longer for a bigger bonus, never long.
    private func tallyLength(_ t: Tally) -> Double { t.total == 0 ? 0 : min(1.6, 0.5 + Double(t.total) / 50_000) }
    /// The lines of the bonus card come up one by one before the count starts.
    static let tallyLead = 0.7

    private func stepTally() {
        guard var t = tally else { return }
        let len = tallyLength(t)
        let age = now - t.start - Self.tallyLead
        let target = age <= 0 ? 0 : len == 0 ? t.total : min(t.total, Int(Double(t.total) * age / len))
        if target > t.counted {
            add(target - t.counted, multiplied: false)
            t.counted = target
            if now >= t.nextTick {
                Sound.shared.play(.bit, volume: 0.45)
                t.nextTick = now + 0.07
            }
        }
        if age > len + 1.0 {
            tally = nil
            endBall()
        } else {
            tally = t
        }
    }

    /// A tap during the count: pay the rest now and move on shortly.
    private func skipTally() {
        guard var t = tally else { return }
        let len = tallyLength(t)
        if t.counted < t.total { add(t.total - t.counted, multiplied: false); t.counted = t.total }
        t.start = min(t.start, now - Self.tallyLead - len - 0.75)
        tally = t
    }

    private func endBall() {
        balls -= 1
        if balls <= 0 { finish(); return }
        ballNo += 1
        newBall()
    }

    /// A saved ball goes back to the plunger; the lights stay lit.
    private func newBallKeepingScore() {
        ball = Self.laneStart
        vel = P(0, 0)
        inLane = true
    }

    /// Scores points; with `at`, they also float up from that spot on the table.
    private func add(_ n: Int, multiplied: Bool = true, at p: P? = nil, color: UInt32 = 0xFFFFFF) {
        guard !tilted || !multiplied else { return }
        let points = multiplied ? n * mult : n
        score += points
        if let p {
            pops.append(Pop(p: p, text: "+" + points.formatted(), born: now, color: color))
            if pops.count > 10 { pops.removeFirst() }
        }
        if !scoreBallLit && score >= extraBallScore {
            scoreBallLit = true
            extraBall()
            say(T("EXTRA BALL!"))
            Sound.shared.play(.fanfare)
        }
    }

    private func say(_ s: String) { message = (s, now + 1.8) }

    private func finish() {
        state = .over
        let best = Prefs.shared.record("pinball", difficulty)
        if score > best {
            newBest = best > 0
            let (d, s) = (difficulty, score)
            DispatchQueue.main.async { Prefs.shared.setRecord("pinball", d, s) }
        }
        let s = score
        DispatchQueue.main.async {
            self.phase = .over
            Sound.shared.play(.error)
            if s >= 500_000 { Awards.earn("pinball-big") }
        }
        if newBest { Events.win("pinball") }
        Events.finish("pinball", score: score, won: false, difficulty: difficulty, turbo: turbo)
    }

    #if DEBUG
    /// -pinballAuto YES: launch, then flip when the ball comes near a flipper (for testing).
    private func autopilot() {
        if inLane {
            if !charging && held == nil { charging = true }
            if charge > 0.7 { launch() }
            return
        }
        let near = ball.y > 395 && ball.y < 452 && vel.y > 0
        leftDown = near && ball.x < 141
        rightDown = near && ball.x >= 141
    }
    #endif

    // MARK: drawing

    func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let hud = 46.0
        let k = min(size.width / Self.W, (size.height - hud) / Self.H)
        let ox = (size.width - Self.W * k) / 2, oy = hud + (size.height - hud - Self.H * k) / 2
        func v(_ p: P) -> CGPoint { CGPoint(x: ox + p.x * k, y: oy + p.y * k) }
        func age(_ key: String) -> Double { now - (flashes[key] ?? -9) }
        let blink = Int(now * 4) % 2 == 0

        // Score strip: the score and balls on top, the mission line below.
        ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: hud - 2)), with: .color(Color(hex: 0x141414)))
        ctx.fill(Path(CGRect(x: 0, y: 26, width: size.width, height: hud - 28)), with: .color(Color(hex: 0x232323)))
        ctx.draw(Text(score.formatted()).font(.halcyon(1.3, bold: true)).foregroundStyle(Color(hex: 0xF2CF4A)), at: CGPoint(x: 8, y: 13), anchor: .leading)
        let total = maxBalls + extras
        let extraHot = age("extra") < 2 && blink
        ctx.draw(Text(T("Ball {0}/{1}", min(ballNo, total), total) + (mult > 1 ? "  \u{00d7}\(mult)" : "")).font(.halcyon(bold: extraHot))
            .foregroundStyle(extraHot ? Color(hex: 0x7CF08A) : .white),
                 at: CGPoint(x: size.width - 8, y: 13), anchor: .trailing)
        // Five lamps, one per mission in the chain; the next one blinks.
        for j in 0..<Mission.allCases.count {
            let c = CGPoint(x: size.width - 8 - CGFloat(Mission.allCases.count - 1 - j) * 9 - 3, y: 35)
            let done = j < mission.rawValue
            let next = j == mission.rawValue && blink && state == .playing
            ctx.fill(Path(CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)),
                     with: .color(Color(hex: done ? 0xF2CF4A : next ? 0x4FC3C9 : 0x3A3F7A)))
        }
        var clip = ctx
        clip.clip(to: Path(CGRect(x: 0, y: 26, width: max(0, size.width - 58), height: hud - 28)))
        if let d = missionDone, now - d.at < 1.6 {
            clip.draw(Text(T("MISSION COMPLETE! +{0}", d.reward.formatted())).font(.halcyon(bold: true))
                .foregroundStyle(Color(hex: blink ? 0x7CF08A : 0xF2CF4A)), at: CGPoint(x: 8, y: 35), anchor: .leading)
        } else {
            let label = clip.resolve(Text(T("MISSION")).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0x4FC3C9)))
            clip.draw(label, at: CGPoint(x: 8, y: 35), anchor: .leading)
            clip.draw(Text(missionText).font(.halcyon()).foregroundStyle(.white),
                      at: CGPoint(x: 8 + label.measure(in: size).width + 8, y: 35), anchor: .leading)
        }

        // The table: a deep blue playfield with the kingfisher on it.
        var outline = Path()
        outline.move(to: v(P(10, 496)))
        for i in 0...28 {
            let a = Double.pi + Double.pi * Double(i) / 28
            outline.addLine(to: v(P(150 + cos(a) * 140, 150 + sin(a) * 140)))
        }
        outline.addLine(to: v(P(290, 496)))
        outline.closeSubpath()
        ctx.fill(outline, with: .linearGradient(Gradient(colors: [Color(hex: 0x23305A), Color(hex: 0x1E3A7A), Color(hex: 0x0E1430)]),
                                                startPoint: v(P(150, 0)), endPoint: v(P(150, 500))))
        drawSprite(PixelArt.kingfisher, ctx, v(P(141, 300)), 4 * k, opacity: 0.18)
        ctx.draw(Text(T("HALCYON")).font(.halcyon(1.2 * k, bold: true)).foregroundStyle(Color(hex: 0x4FC3C9).opacity(0.5)), at: v(P(141, 350)))

        // Walls.
        for w in walls {
            if case .drop = w.kind { continue }
            if w.kind == .mail || w.kind == .gate { continue }
            var p = Path()
            p.move(to: v(w.a)); p.addLine(to: v(w.b))
            ctx.stroke(p, with: .color(Color(hex: 0xC6C6BE)), style: StrokeStyle(lineWidth: 3 * k, lineCap: .round))
        }
        // Slingshots.
        for (key, pts) in [("slingL", [P(36, 320), P(36, 372), P(72, 396)]), ("slingR", [P(246, 320), P(246, 372), P(210, 396)])] {
            var tri = Path()
            tri.move(to: v(pts[0])); tri.addLine(to: v(pts[1])); tri.addLine(to: v(pts[2])); tri.closeSubpath()
            let hot = now - (flashes[key] ?? -9) < 0.12
            ctx.fill(tri, with: .color(Color(hex: hot ? 0xFFF2A8 : 0xE8822C)))
            ctx.stroke(tri, with: .color(.white), lineWidth: 2 * k)
        }
        // The current mission's part of the table blinks, so you can see where to aim.
        let playing = state == .playing && tally == nil
        let aim = { (m: Mission) in playing && self.mission == m && blink }
        // Top lanes H A L: a lane flashes as it lights, all three blink once the set is done.
        let halAge = age("hal")
        for (i, x) in Self.lanes.enumerated() {
            let c = v(P(x, Self.laneY + 18))
            let lamp = CGRect(x: c.x - 7 * k, y: c.y - 7 * k, width: 14 * k, height: 14 * k)
            let on = lit[i] || (halAge < 1 && Int(halAge * 8) % 2 == 0)
            let flash = age("lane\(i)") < 0.15
            ctx.fill(Path(ellipseIn: lamp), with: .color(Color(hex: flash ? 0xFFF2A8 : on ? 0xF2CF4A : 0x3A3F7A)))
            if aim(.hal) && !lit[i] { ctx.stroke(Path(ellipseIn: lamp.insetBy(dx: -2 * k, dy: -2 * k)), with: .color(Color(hex: 0x4FC3C9)), lineWidth: 1.5 * k) }
            ctx.draw(Text(["H", "A", "L"][i]).font(.halcyon(0.9 * k, bold: true)).foregroundStyle(on ? UI.ink : .white), at: c)
        }
        // Bumpers: desktop icons on round caps; a ring of light spreads from the one just hit.
        let icons = [PixelArt.computer, PixelArt.notepad, PixelArt.paint]
        for (i, b) in Self.bumpers.enumerated() {
            let c = v(b), rr = Self.bumperR * k
            let a = age("b\(i)")
            let hot = a < 0.1
            let ring: UInt32 = hot ? 0xF2CF4A : aim(.bumpers) ? 0xE8822C : 0x0E7C86
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr - 3 * k, y: c.y - rr - 3 * k, width: (rr + 3 * k) * 2, height: (rr + 3 * k) * 2)), with: .color(Color(hex: ring)))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)), with: .color(Color(hex: hot ? 0xFFF2A8 : 0xE6E6DE)))
            drawSprite(icons[i], ctx, c, 1.5 * k)
            if a < 0.28 {
                let out = rr + 3 * k + CGFloat(a / 0.28) * 14 * k
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - out, y: c.y - out, width: out * 2, height: out * 2)),
                           with: .color(Color(hex: 0xFFF2A8).opacity(1 - a / 0.28)), lineWidth: 2 * k)
            }
        }
        // Y2K drop targets: a white flash as one goes down.
        for (i, y) in Self.dropY.enumerated() {
            let r = CGRect(x: v(P(14, y - 9)).x, y: v(P(14, y - 9)).y, width: 7 * k, height: 18 * k)
            let flash = age("d\(i)") < 0.15
            ctx.fill(Path(r), with: .color(Color(hex: flash ? 0xFFFFFF : drops[i] ? 0xC8402E : 0x3A1E1E)))
            if drops[i] {
                ctx.draw(Text(["Y", "2", "K"][i]).font(.halcyon(0.75 * k, bold: true)).foregroundStyle(.white), at: CGPoint(x: r.midX, y: r.midY))
                if aim(.y2k) { ctx.stroke(Path(r.insetBy(dx: -1.5 * k, dy: -1.5 * k)), with: .color(Color(hex: 0x4FC3C9)), lineWidth: 1.5 * k) }
            }
        }
        // The mailbox target and its three lights.
        let mailHot = age("mail") < 0.15
        drawSprite(PixelArt.envelope, ctx, v(P(255, 260)), 1.6 * k, opacity: mailHot ? 1 : 0.85)
        for j in 0..<3 {
            let c = v(P(244, 240 + Double(j) * 14))
            let color: UInt32 = j < mailHits ? 0xF2CF4A : aim(.mail) && j == mailHits ? 0x4FC3C9 : 0x3A3F7A
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3 * k, y: c.y - 3 * k, width: 6 * k, height: 6 * k)), with: .color(Color(hex: color)))
        }
        // The pet's saucer.
        let sc = v(Self.saucer)
        let saucerHot = age("saucer") < 1.2 && Int(now * 8) % 2 == 0
        ctx.fill(Path(ellipseIn: CGRect(x: sc.x - 11 * k, y: sc.y - 11 * k, width: 22 * k, height: 22 * k)), with: .color(Color(hex: 0x141414)))
        ctx.stroke(Path(ellipseIn: CGRect(x: sc.x - 12 * k, y: sc.y - 12 * k, width: 24 * k, height: 24 * k)),
                   with: .color(Color(hex: saucerHot ? 0xFFF2A8 : aim(.saucer) ? 0x4FC3C9 : 0xF2A6BE)), lineWidth: 2 * k)
        if held != nil, let pet = PetStore.shared.pet {
            PetArt.draw(pet.design, .happy, in: ctx, at: CGPoint(x: sc.x - 8 * 1.6 * k, y: sc.y - 26 * k), pixel: 1.6 * k)
        }
        // The Trash, waiting for the ball.
        drawSprite(PixelArt.trash, ctx, v(P(141, 486)), 1.4 * k, opacity: 0.9)
        // Flippers.
        for f in [left, right] {
            var p = Path()
            p.move(to: v(f.pivot)); p.addLine(to: v(f.tip))
            ctx.stroke(p, with: .color(.white), style: StrokeStyle(lineWidth: 11 * k, lineCap: .round))
            ctx.stroke(p, with: .color(Color(hex: 0xC8402E)), style: StrokeStyle(lineWidth: 6 * k, lineCap: .round))
        }
        // Plunger.
        let py = 482 + charge * 14
        ctx.fill(Path(CGRect(x: v(P(274, py)).x, y: v(P(274, py)).y, width: 14 * k, height: (500 - py) * k)), with: .color(Color(hex: 0x9EA19A)))
        // The ball (gone into the Trash while its bonus is counted).
        if tally == nil {
            let bc = v(ball), br = Self.r * k
            ctx.fill(Path(ellipseIn: CGRect(x: bc.x - br, y: bc.y - br, width: br * 2, height: br * 2)), with: .color(Color(hex: 0xC6C6BE)))
            ctx.fill(Path(ellipseIn: CGRect(x: bc.x - br * 0.5, y: bc.y - br * 0.6, width: br * 0.7, height: br * 0.7)), with: .color(.white))
            ctx.stroke(Path(ellipseIn: CGRect(x: bc.x - br, y: bc.y - br, width: br * 2, height: br * 2)), with: .color(Color(hex: 0x6E706C)), lineWidth: 1)
        }

        // Points floating up from where they were scored.
        for p in pops {
            let a = now - p.born
            let at = v(p.p - P(0, a * 30))
            let fade = a < 0.55 ? 1 : max(0, 1 - (a - 0.55) / 0.35)
            let text = Text(p.text).font(.halcyon(0.9, bold: true))
            ctx.draw(text.foregroundStyle(Color.black.opacity(0.8 * fade)), at: CGPoint(x: at.x + 1, y: at.y + 1))
            ctx.draw(text.foregroundStyle(Color(hex: p.color).opacity(fade)), at: at)
        }

        if inLane && state == .playing {
            ctx.draw(Text(T("Hold, then let go to launch")).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0xF2CF4A)), at: v(P(141, 395)))
        }
        if let m = message, m.until > now {
            let t = ctx.resolve(Text(m.text).font(.halcyon(1.3, bold: true)).foregroundStyle(UI.ink))
            let s = t.measure(in: size)
            let box = CGRect(x: size.width / 2 - s.width / 2 - 10, y: v(P(141, 120)).y - s.height / 2 - 6, width: s.width + 20, height: s.height + 12)
            ctx.fill(Path(box), with: .color(Color(hex: 0xF2CF4A)))
            ctx.stroke(Path(box), with: .color(UI.ink), lineWidth: 2)
            ctx.draw(t, at: CGPoint(x: box.midX, y: box.midY))
        }
        if tilted && tally == nil { ctx.draw(Text(T("TILT")).font(.halcyon(2.5, bold: true)).foregroundStyle(Color(hex: 0xC8402E)), at: v(P(141, 260))) }
        if let t = tally { drawTally(t, &ctx, size, v(P(141, 270))) }
    }

    /// The end-of-ball card: what you hit this ball, then the bonus counting up.
    private func drawTally(_ t: Tally, _ ctx: inout GraphicsContext, _ size: CGSize, _ center: CGPoint) {
        let a = now - t.start
        var lines: [(String, UInt32)] = [(T("END OF BALL {0}", ballNo), 0xF2CF4A)]
        if tilted {
            lines.append((T("TILT: no bonus"), 0xC8402E))
        } else {
            lines += [
                (T("Bumpers {0} \u{00d7} {1}", t.bumpers, 500.formatted()), 0xFFFFFF),
                (T("Y2K targets {0} \u{00d7} {1}", t.targets, 1_000.formatted()), 0xFFFFFF),
                (T("Missions {0} \u{00d7} {1}", t.missions, 5_000.formatted()), 0xFFFFFF),
                (T("Multiplier \u{00d7}{0}", t.mult), 0x4FC3C9),
            ]
        }
        lines.append((T("BONUS {0}", t.counted.formatted()), 0x7CF08A))
        let rows = lines.map { ctx.resolve(Text($0.0).font(.halcyon(bold: $0.1 != 0xFFFFFF)).foregroundStyle(Color(hex: $0.1))) }
        let sizes = rows.map { $0.measure(in: size) }
        let lineH = (sizes.map(\.height).max() ?? 14) + 4
        let w = min(size.width - 16, (sizes.map(\.width).max() ?? 100) + 28)
        let h = lineH * CGFloat(rows.count) + 16
        let box = CGRect(x: UI.snap(center.x - w / 2), y: UI.snap(center.y - h / 2), width: UI.snap(w), height: UI.snap(h))
        ctx.fill(Path(box), with: .color(Color(hex: 0x141414).opacity(0.92)))
        ctx.stroke(Path(box), with: .color(Color(hex: 0xF2CF4A)), lineWidth: 2)
        for (i, row) in rows.enumerated() {
            // The lines come up one at a time; the total stays until the count begins.
            let shown = i == rows.count - 1 ? a > Self.tallyLead * 0.8 : a > Double(i) * Self.tallyLead / Double(rows.count)
            guard shown else { continue }
            ctx.draw(row, at: CGPoint(x: box.midX, y: box.minY + 8 + lineH * (CGFloat(i) + 0.5)))
        }
    }
}

struct PinballView: View {
    @ObservedObject var win: WindowModel
    @EnvironmentObject var prefs: Prefs
    @StateObject private var game = PinballGame()

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                TimelineView(.animation(paused: win.minimized || !win.isActive || game.phase != .playing)) { tl in
                    Canvas { ctx, size in
                        game.step(tl.date.timeIntervalSinceReferenceDate)
                        game.draw(&ctx, size)
                    }
                }
                // Two halves: each holds its own flipper, so both can be pressed at once.
                HStack(spacing: 0) {
                    half(0)
                    half(1)
                }
                overlay
            }
            .bevel(.sunken, fill: Color(hex: 0x0E1430))
            HStack(spacing: 6) {
                Button(T("Nudge")) { game.nudge() }.disabled(game.phase != .playing)
                Spacer()
                Text(T("Tap left or right to flip. Shake to nudge.")).font(.halcyon()).foregroundStyle(UI.shadow).lineLimit(1).minimumScaleFactor(0.7)
            }
            .buttonStyle(.retro)
        }
        .padding(6)
        .onChange(of: win.isActive) { game.last = nil; game.leftDown = false; game.rightDown = false }
        .onChange(of: win.minimized) { game.last = nil }
        .onReceive(NotificationCenter.default.publisher(for: Quake.shook)) { _ in if win.isActive { game.nudge() } }
    }

    private func half(_ side: Int) -> some View {
        Color.black.opacity(0.001)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { _ in game.press(side, true) }
                .onEnded { _ in game.press(side, false) })
    }

    @ViewBuilder
    private var overlay: some View {
        switch game.phase {
        case .title:
            card {
                Sprite(rows: PixelArt.pinball, pixel: 3)
                Text(T("DESKTOP PINBALL")).font(.halcyon(1.8, bold: true))
                Text(T("Tap the left or right half to flip. Hold anywhere to pull the plunger, then let go.\n\nLight H-A-L for a bigger multiplier. Knock down Y2K. Hit the mailbox three times. Feed the pet's saucer. Don't let the ball fall in the Trash!"))
                    .font(.halcyon()).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Text(rules).font(.halcyon()).foregroundStyle(UI.teal).multilineTextAlignment(.center)
                picker
                Button(T("Start")) { game.start() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
        case .over:
            card {
                Text(T("Game Over")).font(.halcyon(2, bold: true)).foregroundStyle(Color(hex: 0xC8402E))
                Text(game.score.formatted()).font(.halcyon(1.6, bold: true))
                if game.newBest { Text(T("New best!")).font(.halcyon(bold: true)).foregroundStyle(UI.teal) }
                if game.missionsDone > 0 {
                    Text(T("Missions done: {0}", game.missionsDone) + (game.extras > 0 ? "  \u{00b7}  " + T("Extra balls: {0}", game.extras) : ""))
                        .font(.halcyon()).foregroundStyle(Color(hex: 0xC8602E)).multilineTextAlignment(.center)
                }
                Text(T("Wren's 1999 score: {0}", HallOfFame.wren("pinball", game.difficulty).formatted())).font(.halcyon())
                picker
                Button(T("Play Again")) { game.start() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
        case .playing:
            if !win.isActive && !win.minimized {
                Text(T("PAUSED")).font(.halcyon(1.5, bold: true)).foregroundStyle(UI.ink).padding(10).bevel(.raised)
            }
        }
    }

    private var rules: String {
        let level = switch game.difficulty {
        case .easy: T("Easy: 5 balls, long ball saver, big flippers.")
        case .medium: T("Medium: 3 balls.")
        case .hard: T("Hard: 3 balls, short flippers, heavy ball.")
        }
        return level + "\n" + T("Follow the MISSION line: finish all five for an extra ball. Another comes at {0}.", game.extraBallScore.formatted())
    }

    private var picker: some View {
        DifficultyPicker(value: game.difficulty) { d in
            prefs.setDifficulty(d, "pinball")
            game.difficulty = d
        }
    }

    private func card<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(spacing: 9, content: c)
            .foregroundStyle(UI.ink)
            .padding(14)
            .frame(maxWidth: 290)
            .bevel(.raised)
            .compositingGroup()
            .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
    }
}
