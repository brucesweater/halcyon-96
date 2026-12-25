import SwiftUI

/// BYTE SNAKE (贪吃蛇): steer the snake to the apples and grow. Golden floppies are worth
/// extra while they last, and a stray Y2K bug is a moving snack. Easy lets you pass
/// through the walls; Hard is fast and drops bad sectors in your way as you grow.
/// Apples eaten in quick succession build a combo; the bar in the score strip shows how
/// long you have to reach the next one. Tap the score strip (or the middle pad key) to pause.
final class SnakeGame: ObservableObject {
    static let cols = 15, rows = 18
    static let hudH: CGFloat = 26

    enum Phase { case title, playing, over }
    struct P: Hashable { var x: Int, y: Int }

    /// What the overlays show; follows `state` one runloop later so drawing never publishes.
    @Published private(set) var phase = Phase.title
    private(set) var state = Phase.title
    @Published var difficulty = Prefs.shared.startingDifficulty("snake")

    var snake: [P] = []
    var dir = P(x: 1, y: 0)
    var turns: [P] = []
    var apple = P(x: 0, y: 0)
    var golden: (p: P, until: Double)?
    var bug: (p: P, next: Double)?
    var walls: Set<P> = []
    var score = 0
    var eaten = 0
    var newBest = false
    var lastTick: Double?
    var acc = 0.0
    var crashAt: Double?
    /// Game time: runs only while a game is being played, so a pause (or an inactive
    /// window) never makes a golden floppy expire or the bug jump while you look away.
    var now = 0.0
    /// Set by the player or by the window going inactive; the loop stays stopped until Resume.
    @Published var paused = false

    /// Steps taken this run; combos and the gulp running down the body count in steps.
    var steps = 0
    /// Apples in a row, each reached before `comboDeadline` (a step number) ran out.
    var combo = 0
    var bestCombo = 0
    var comboDeadline = 0
    var comboWindow = 1
    /// Steps at which something went down; that bulge travels down the body.
    var gulps: [Int] = []
    /// Pixel crumbs and floating points; drawn from game time, gone when their time is up.
    struct Spark { var x, y, vx, vy, born: Double; var color: UInt32 }
    struct Pop { var x, y, born: Double; var text: String; var color: UInt32 }
    var sparks: [Spark] = []
    var pops: [Pop] = []

    /// Battle: two snakes on one iPhone. Player 2 sits at the top; first to win 3 rounds.
    @Published var players = 1
    var snake2: [P] = []
    var dir2 = P(x: -1, y: 0)
    var turns2: [P] = []
    var score2 = 0
    var wins = [0, 0]
    /// Who won the round just played: 0, 1, or 2 for a draw.
    var roundResult: Int?
    var champion: Int?
    var turbo = false

    var wraps: Bool { difficulty == .easy }
    /// Seconds per step: slower on Easy, quicker on Hard, a little quicker with every apple.
    var interval: Double {
        let (start, floor) = difficulty.pick((0.20, 0.13), (0.15, 0.09), (0.12, 0.065))
        return max(floor, start - Double(eaten) * 0.003) / (turbo ? Turbo.factor : 1)
    }
    var applePoints: Int { difficulty.pick(10, 15, 20) }
    /// Steps of slack on top of the shortest way to the next apple, for a combo.
    var comboSlack: Int { difficulty.pick(10, 8, 7) }
    /// Extra points for the n-th apple in a row: a third of an apple more each time, up to double.
    func comboBonus(_ n: Int) -> Int { n < 2 ? 0 : applePoints * min(n - 1, 3) / 3 }
    /// Seconds of frozen crash before the Game Over card comes up.
    static let crashFreeze = 1.1

    /// Pauses or resumes a game in progress (the pad's middle key, or a tap on the score strip).
    func togglePause() {
        // Not during the freeze after a crash: the game is already over.
        guard state == .playing, phase == .playing, crashAt == nil else { return }
        paused.toggle()
        lastTick = nil
        turns = []
        turns2 = []
        Sound.shared.play(paused ? .close : .open, volume: 0.6)
        Haptics.tap()
    }

    /// The window went to the back or was minimized: hold the game until the player resumes.
    func holdForWindow() {
        lastTick = nil
        if state == .playing, phase == .playing, crashAt == nil { paused = true }
    }

    /// Picking the other mode after a game shows that mode's title card, not the last game's result.
    func choose(players n: Int) {
        guard n != players else { return }
        players = n
        if phase == .over { state = .title; phase = .title; score = 0 }
    }

    func start() {
        turbo = Turbo.on
        paused = false
        sparks = []
        pops = []
        gulps = []
        steps = 0
        combo = 0
        bestCombo = 0
        comboDeadline = 0
        if players == 2 {
            wins = [0, 0]
            champion = nil
            startRound()
            state = .playing
            phase = .playing
            Sound.shared.play(.open)
            return
        }
        let y = Self.rows / 2
        snake = [P(x: 5, y: y), P(x: 4, y: y), P(x: 3, y: y)]
        dir = P(x: 1, y: 0)
        turns = []
        // Nothing left over from a battle: no invisible player 2, no finished round.
        snake2 = []
        turns2 = []
        roundResult = nil
        champion = nil
        walls = []
        golden = nil
        bug = nil
        score = 0
        eaten = 0
        newBest = false
        acc = 0
        lastTick = nil
        crashAt = nil
        placeApple()
        state = .playing
        phase = .playing
        Sound.shared.play(.open)
    }

    /// A battle round: player 1 starts bottom left, player 2 top right.
    private func startRound() {
        snake = [P(x: 4, y: Self.rows - 3), P(x: 3, y: Self.rows - 3), P(x: 2, y: Self.rows - 3)]
        snake2 = [P(x: Self.cols - 5, y: 2), P(x: Self.cols - 4, y: 2), P(x: Self.cols - 3, y: 2)]
        dir = P(x: 1, y: 0)
        dir2 = P(x: -1, y: 0)
        turns = []
        turns2 = []
        walls = []
        golden = nil
        bug = nil
        score = 0
        score2 = 0
        eaten = 0
        acc = 0
        lastTick = nil
        crashAt = nil
        roundResult = nil
        sparks = []
        pops = []
        placeApple()
    }

    /// Queues a turn; reversing straight into yourself is ignored.
    func turn(_ dx: Int, _ dy: Int, player: Int = 0) {
        guard state == .playing, roundResult == nil, !paused else { return }
        if player == 1 {
            guard turns2.count < 3 else { return }
            let last = turns2.last ?? dir2
            if (dx == -last.x && dy == -last.y) || (dx == last.x && dy == last.y) { return }
            turns2.append(P(x: dx, y: dy))
            return
        }
        guard turns.count < 3 else { return }
        let last = turns.last ?? dir
        if dx == -last.x && dy == -last.y { return }
        if dx == last.x && dy == last.y { return }
        turns.append(P(x: dx, y: dy))
    }

    private func free(_ p: P) -> Bool { !snake.contains(p) && !snake2.contains(p) && !walls.contains(p) && p != apple && golden?.p != p && bug?.p != p }

    private func randomFree(awayFromHead: Int = 0) -> P? {
        let head = snake.first ?? P(x: 0, y: 0)
        var spots: [P] = []
        for y in 0..<Self.rows { for x in 0..<Self.cols {
            let p = P(x: x, y: y)
            if free(p) && abs(p.x - head.x) + abs(p.y - head.y) > awayFromHead { spots.append(p) }
        } }
        return spots.randomElement()
    }

    private func placeApple() { if let p = randomFree(awayFromHead: 2) { apple = p } }

    // MARK: simulation

    func step(_ t: Double) {
        let dt = min(0.1, lastTick.map { t - $0 } ?? 0)
        lastTick = t
        guard state == .playing, !paused else { return }
        now += dt
        sparks.removeAll { now - $0.born > 0.6 }
        pops.removeAll { now - $0.born > 0.9 }
        if players == 2 {
            stepBattle(dt)
            return
        }
        if let c = crashAt {
            if now - c > Self.crashFreeze { finish() }
            return
        }
        if let g = golden, now > g.until { golden = nil }
        if var b = bug, now > b.next {
            let options = [P(x: 1, y: 0), P(x: -1, y: 0), P(x: 0, y: 1), P(x: 0, y: -1)]
                .map { P(x: b.p.x + $0.x, y: b.p.y + $0.y) }
                .filter { $0.x >= 0 && $0.y >= 0 && $0.x < Self.cols && $0.y < Self.rows && !snake.contains($0) && !walls.contains($0) && $0 != apple && $0 != golden?.p }
            if let n = options.randomElement() { b.p = n }
            b.next = now + 0.6
            bug = b
        }
        acc += dt
        while acc >= interval && crashAt == nil {
            acc -= interval
            advance()
        }
    }

    // MARK: battle

    private func stepBattle(_ dt: Double) {
        if let c = crashAt {
            // A short pause to read who won the round, then the next round (or the end).
            if now - c > 1.8 {
                if champion != nil { finishBattle() } else { startRound() }
            }
            return
        }
        acc += dt
        while acc >= interval && crashAt == nil {
            acc -= interval
            advanceBattle()
        }
    }

    private func advanceBattle() {
        #if DEBUG
        if Prefs.flag("snakeAuto") { autopilot(); autopilot2() }
        #endif
        if !turns.isEmpty { dir = turns.removeFirst() }
        if !turns2.isEmpty { dir2 = turns2.removeFirst() }
        var h1 = P(x: snake[0].x + dir.x, y: snake[0].y + dir.y)
        var h2 = P(x: snake2[0].x + dir2.x, y: snake2[0].y + dir2.y)
        if wraps {
            h1 = P(x: (h1.x + Self.cols) % Self.cols, y: (h1.y + Self.rows) % Self.rows)
            h2 = P(x: (h2.x + Self.cols) % Self.cols, y: (h2.y + Self.rows) % Self.rows)
        }
        let eat1 = h1 == apple, eat2 = h2 == apple
        // A tail moves out of the way unless that snake is eating.
        let body1 = eat1 ? snake : Array(snake.dropLast())
        let body2 = eat2 ? snake2 : Array(snake2.dropLast())
        func outside(_ p: P) -> Bool { p.x < 0 || p.y < 0 || p.x >= Self.cols || p.y >= Self.rows }
        var dead1 = outside(h1) || body1.contains(h1) || body2.contains(h1)
        var dead2 = outside(h2) || body2.contains(h2) || body1.contains(h2)
        if h1 == h2 || (h1 == snake2[0] && h2 == snake[0]) { dead1 = true; dead2 = true }
        if dead1 || dead2 {
            crashAt = now
            let r = dead1 && dead2 ? 2 : dead1 ? 1 : 0
            roundResult = r
            if r < 2 { wins[r] += 1 }
            if wins.contains(3) { champion = wins[0] >= 3 ? 0 : 1 }
            Sound.shared.play(.lifeLost)
            if dead1 { burst(snake[0], [0xC8402E, 0xFFFFFF, 0x4FC3C9], count: 12, speed: 6) }
            if dead2 { burst(snake2[0], [0xC8402E, 0xFFFFFF, 0xF6B26B], count: 12, speed: 6) }
            DispatchQueue.main.async { Haptics.buzz() }
            return
        }
        snake.insert(h1, at: 0)
        if !eat1 { snake.removeLast() }
        snake2.insert(h2, at: 0)
        if !eat2 { snake2.removeLast() }
        if eat1 || eat2 {
            eaten += 1
            if eat1 { score += 1 } else { score2 += 1 }
            burst(apple, [0xC8402E, 0x3E9A48, 0xF2CF4A], count: 8, speed: 4)
            Sound.shared.play(.coin, volume: 0.8)
            placeApple()
        }
    }

    private func finishBattle() {
        state = .over
        DispatchQueue.main.async {
            self.phase = .over
            Sound.shared.play(.fanfare)
            Awards.earn("snake-battle")
            Wallet.shared.earn(5, for: T("Byte Snake battle"))
        }
    }

    #if DEBUG
    /// Player 2's autopilot: straight for the apple, without crashing if it can help it.
    private func autopilot2() {
        let head = snake2[0]
        let options = [P(x: 1, y: 0), P(x: -1, y: 0), P(x: 0, y: 1), P(x: 0, y: -1)].filter { d in
            guard !(d.x == -dir2.x && d.y == -dir2.y) else { return false }
            let n = P(x: head.x + d.x, y: head.y + d.y)
            return n.x >= 0 && n.y >= 0 && n.x < Self.cols && n.y < Self.rows && !snake2.dropLast().contains(n) && !snake.contains(n)
        }
        let best = options.min { a, b in
            abs(head.x + a.x - apple.x) + abs(head.y + a.y - apple.y) < abs(head.x + b.x - apple.x) + abs(head.y + b.y - apple.y)
        }
        if let b = best { turns2 = [b] }
    }
    #endif

    private func advance() {
        #if DEBUG
        if Prefs.flag("snakeAuto") { autopilot() }
        #endif
        if !turns.isEmpty { dir = turns.removeFirst() }
        steps += 1
        gulps.removeAll { steps - $0 > snake.count }
        var head = P(x: snake[0].x + dir.x, y: snake[0].y + dir.y)
        if wraps {
            head.x = (head.x + Self.cols) % Self.cols
            head.y = (head.y + Self.rows) % Self.rows
        }
        let outside = head.x < 0 || head.y < 0 || head.x >= Self.cols || head.y >= Self.rows
        // The tail moves out of the way this step, so you may follow it closely.
        if outside || walls.contains(head) || snake.dropLast().contains(head) {
            crashAt = now
            comboDeadline = 0
            burst(snake[0], [0xC8402E, 0xFFFFFF, 0x0E7C86, 0x141414], count: 16, speed: 7)
            Sound.shared.play(.lifeLost)
            DispatchQueue.main.async { Haptics.drop() }
            return
        }
        snake.insert(head, at: 0)
        var grow = 0
        if head == apple {
            grow = 1
            let wasTop = interval <= topSpeed
            eaten += 1
            combo = steps <= comboDeadline ? combo + 1 : 1
            bestCombo = max(bestCombo, combo)
            let points = applePoints + comboBonus(combo)
            score += points
            gulps.append(steps)
            burst(head, [0xC8402E, 0xE8822C, 0x3E9A48, 0xFFF2A8], count: 8 + min(combo, 4) * 2, speed: 4.5)
            popUp(head, "+\(points)", combo >= 2 ? 0xF2CF4A : 0xFFFFFF)
            Sound.shared.play(.coin, volume: 0.8)
            // A rising note for every apple in a row.
            if combo >= 2 { Sound.shared.play(.note(max(0, 6 - combo), 3), volume: 0.6) }
            placeApple()
            // The next combo lasts the shortest way to the new apple plus a little slack.
            comboWindow = distance(head, apple) + comboSlack
            comboDeadline = steps + comboWindow
            // On Medium and Hard the snake speeds up as it eats (up to a cap); say so every
            // five apples, and once when it can't go any faster.
            if difficulty != .easy {
                let top = interval <= topSpeed
                let word = !wasTop && top ? T("TOP SPEED!") : !top && eaten % 5 == 0 ? T("FASTER!") : nil
                if let word { popUp(P(x: head.x, y: head.y + (head.y < 2 ? 1 : -1)), word, 0x4FC3C9) }
            }
            if golden == nil, eaten % 5 == 0 || Int.random(in: 0..<8) == 0, let g = randomFree(awayFromHead: 3) {
                golden = (g, now + 6)
            }
            if bug == nil, eaten >= 3, Int.random(in: 0..<5) == 0, let b = randomFree(awayFromHead: 5) {
                bug = (b, now + 0.6)
            }
            if difficulty == .hard, eaten % 4 == 0, let w = randomFree(awayFromHead: 4) {
                walls.insert(w)
            }
        }
        if let g = golden, head == g.p {
            golden = nil
            grow = 2
            score += 50
            gulps.append(steps)
            burst(head, [0xF2CF4A, 0xFFF2A8, 0xFFFFFF], count: 14, speed: 5.5)
            popUp(head, "+50", 0xF2CF4A)
            Sound.shared.play(.pickup)
        }
        if let b = bug, head == b.p {
            bug = nil
            grow = 1
            score += 30
            gulps.append(steps)
            burst(head, [0x3E9A48, 0xA6DC70, 0x141414], count: 10, speed: 5)
            popUp(head, "+30", 0xA6DC70)
            Sound.shared.play(.squash)
        }
        // Growing = keeping the tail for a step or two.
        if grow == 0 { snake.removeLast() }
        else if grow == 2, let tail = snake.last { snake.append(tail) }
    }

    /// The fastest the speed ramp goes on this level (the seconds per step it stops at).
    private var topSpeed: Double {
        difficulty.pick(0.13, 0.09, 0.065) / (turbo ? Turbo.factor : 1) + 0.0001
    }

    /// Steps from a to b; on Easy the walls wrap, so the short way may go off the edge.
    private func distance(_ a: P, _ b: P) -> Int {
        var dx = abs(a.x - b.x), dy = abs(a.y - b.y)
        if wraps { dx = min(dx, Self.cols - dx); dy = min(dy, Self.rows - dy) }
        return dx + dy
    }

    /// A handful of pixel crumbs flying out of a cell.
    private func burst(_ p: P, _ colors: [UInt32], count: Int, speed: Double) {
        for i in 0..<count {
            let a = Double(i) / Double(count) * 2 * .pi + Double.random(in: -0.3...0.3)
            let v = speed * Double.random(in: 0.5...1)
            sparks.append(Spark(x: Double(p.x) + 0.5, y: Double(p.y) + 0.5, vx: cos(a) * v, vy: sin(a) * v - 2,
                                born: now, color: colors[i % colors.count]))
        }
        if sparks.count > 80 { sparks.removeFirst(sparks.count - 80) }
    }

    /// Points (or a word) floating up from a cell.
    private func popUp(_ p: P, _ text: String, _ color: UInt32) {
        pops.append(Pop(x: Double(p.x) + 0.5, y: Double(p.y) + 0.5, born: now, text: text, color: color))
        if pops.count > 6 { pops.removeFirst() }
    }

    #if DEBUG
    /// -snakeAuto YES: head for the nearest treat without crashing (for testing).
    private func autopilot() {
        let head = snake[0]
        let target = golden?.p ?? bug?.p ?? apple
        let options = [P(x: 1, y: 0), P(x: -1, y: 0), P(x: 0, y: 1), P(x: 0, y: -1)].filter { d in
            guard !(d.x == -dir.x && d.y == -dir.y) else { return false }
            var n = P(x: head.x + d.x, y: head.y + d.y)
            if wraps { n.x = (n.x + Self.cols) % Self.cols; n.y = (n.y + Self.rows) % Self.rows }
            return n.x >= 0 && n.y >= 0 && n.x < Self.cols && n.y < Self.rows && !walls.contains(n) && !snake.dropLast().contains(n) && !snake2.contains(n)
        }
        let best = options.min { a, b in
            abs(head.x + a.x - target.x) + abs(head.y + a.y - target.y) < abs(head.x + b.x - target.x) + abs(head.y + b.y - target.y)
        }
        if let b = best { turns = [b] }
    }
    #endif

    private func finish() {
        state = .over
        let best = Prefs.shared.record("snake", difficulty)
        if score > best {
            newBest = best > 0
            // finish() runs inside the Canvas drawing pass; settings publish changes, so save afterwards.
            let (d, s) = (difficulty, score)
            DispatchQueue.main.async { Prefs.shared.setRecord("snake", d, s) }
        }
        DispatchQueue.main.async {
            self.phase = .over
            Sound.shared.play(.error)
        }
        if newBest { Events.win("snake") } else { Events.ouch() }
        Events.finish("snake", score: score, won: false, difficulty: difficulty, turbo: turbo)
    }

    // MARK: drawing

    static let appleSprite = PetArt.foods[0].sprite
    static let goldSprite = ["kkkkkkkk", "kyywwyyk", "kyywwyyk", "kyyyyyyk", "kykkkkyk", "kykwwkyk", "kykwwkyk", "kkkkkkkk"]
    static let bugSprite = ["k.....k", ".k...k.", "..kkk..", "kkGGGkk", "..GGG..", "kkGGGkk", "..kkk..", ".k...k."]

    func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let top = Self.hudH
        let cell = floor(min(size.width / CGFloat(Self.cols), (size.height - top) / CGFloat(Self.rows)) * 3) / 3
        let bw = cell * CGFloat(Self.cols), bh = cell * CGFloat(Self.rows)
        let ox = ((size.width - bw) / 2 * 3).rounded() / 3, oy = top + ((size.height - top - bh) / 2 * 3).rounded() / 3
        func rect(_ p: P) -> CGRect { CGRect(x: ox + CGFloat(p.x) * cell, y: oy + CGFloat(p.y) * cell, width: cell, height: cell) }

        // Score strip.
        ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: top - 2)), with: .color(Color(hex: 0x10201C)))
        if players == 2 {
            let dots = { (n: Int) in String(repeating: "\u{25cf}", count: n) + String(repeating: "\u{25cb}", count: max(0, 3 - n)) }
            ctx.draw(Text(T("P1 {0}", dots(wins[0]))).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0x4FC3C9)),
                     at: CGPoint(x: 8, y: top / 2 - 1), anchor: .leading)
            // Player 2 reads it upside down, from the far side of the table.
            var flipped = ctx
            flipped.translateBy(x: size.width - 8, y: top / 2 - 1)
            flipped.rotate(by: .degrees(180))
            flipped.draw(Text(T("P2 {0}", dots(wins[1]))).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0xF6B26B)), at: .zero, anchor: .leading)
        } else {
            let best = max(Prefs.shared.record("snake", difficulty), score)
            ctx.draw(Text(T("Score {0}", score)).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0x7CF08A)),
                     at: CGPoint(x: 8, y: top / 2 - 1), anchor: .leading)
            ctx.draw(Text(T("Best {0}", best)).font(.halcyon()).foregroundStyle(Color(hex: 0x7CF08A).opacity(0.75)),
                     at: CGPoint(x: size.width - 8, y: top / 2 - 1), anchor: .trailing)
            // The combo: how many apples in a row, and a bar running down until the next one is too late.
            if crashAt == nil, combo >= 1, steps <= comboDeadline {
                let left = (Double(comboDeadline - steps) + 1 - min(1, acc / interval)) / Double(comboWindow + 1)
                let hot = combo >= 2
                ctx.draw(Text(hot ? T("COMBO \u{00d7}{0}", combo) : T("COMBO")).font(.halcyon(0.9, bold: hot))
                    .foregroundStyle(Color(hex: hot ? 0xF2CF4A : 0x7CF08A).opacity(hot ? 1 : 0.6)),
                         at: CGPoint(x: size.width / 2, y: top / 2 - 3))
                let bar = CGRect(x: UI.snap(size.width / 2 - 30), y: top - 7, width: 60, height: 3)
                ctx.fill(Path(bar), with: .color(Color(hex: 0x2A3A34)))
                ctx.fill(Path(CGRect(x: bar.minX, y: bar.minY, width: UI.snap(bar.width * max(0, min(1, left))), height: bar.height)),
                         with: .color(Color(hex: left < 0.3 ? 0xC8402E : hot ? 0xF2CF4A : 0x7CF08A)))
            }
        }

        // A crash shakes the board for a moment.
        let crashAge = crashAt.map { now - $0 }
        if let a = crashAge, a < 0.35 {
            ctx.translateBy(x: UI.snap(sin(a * 70) * (1 - a / 0.35) * cell * 0.3), y: 0)
        }

        // Board: a soft checkerboard; solid edge = walls, dashed edge = you can pass through.
        ctx.fill(Path(CGRect(x: ox, y: oy, width: bw, height: bh)), with: .color(Color(hex: 0xF4F2EA)))
        var check = Path()
        for y in 0..<Self.rows { for x in 0..<Self.cols where (x + y) % 2 == 0 { check.addRect(rect(P(x: x, y: y))) } }
        ctx.fill(check, with: .color(Color(hex: 0xE9E7DC)))
        let edge = Path(CGRect(x: ox, y: oy, width: bw, height: bh))
        ctx.stroke(edge, with: .color(wraps ? UI.teal : UI.ink), style: StrokeStyle(lineWidth: UI.px * 1.5, dash: wraps ? [6, 4] : []))

        for w in walls {
            let r = rect(w).insetBy(dx: 1, dy: 1)
            ctx.fill(Path(r), with: .color(UI.ink))
            var x = Path()
            x.move(to: CGPoint(x: r.minX + 4, y: r.minY + 4)); x.addLine(to: CGPoint(x: r.maxX - 4, y: r.maxY - 4))
            x.move(to: CGPoint(x: r.maxX - 4, y: r.minY + 4)); x.addLine(to: CGPoint(x: r.minX + 4, y: r.maxY - 4))
            ctx.stroke(x, with: .color(Color(hex: 0xC8402E)), lineWidth: 2)
        }

        guard !snake.isEmpty else { return }
        let bob = (Int(now * 3) % 2 == 0) ? 0 : -1.0
        drawSprite(Self.appleSprite, ctx, CGPoint(x: rect(apple).midX, y: rect(apple).midY + bob), cell / 9)
        if let g = golden, (g.until - now > 2 || Int(now * 6) % 2 == 0) {
            drawSprite(Self.goldSprite, ctx, CGPoint(x: rect(g.p).midX, y: rect(g.p).midY), cell / 9)
        }
        if let b = bug {
            drawSprite(Self.bugSprite, ctx, CGPoint(x: rect(b.p).midX, y: rect(b.p).midY), cell / 9)
        }

        // The snakes: striped bodies, heads with eyes that look where they are going.
        if players == 2 {
            drawSnake(&ctx, snake2, dir2, colors: (0xC8602E, 0xE8822C, 0xF6B26B), crashAge: roundResult != 1 ? crashAge : nil,
                      bulges: [], rect: rect, cell: cell)
        }
        let bulges = players == 1 ? Set(gulps.map { steps - $0 }) : []
        drawSnake(&ctx, snake, dir, colors: (0x0E7C86, 0x2E9AA4, 0x4FC3C9), crashAge: players == 1 || roundResult != 0 ? crashAge : nil,
                  bulges: bulges, rect: rect, cell: cell)

        // Crumbs and points, in board cells: they fly out, fall a little and fade.
        for s in sparks {
            let a = now - s.born
            let x = ox + CGFloat(s.x + s.vx * a) * cell, y = oy + CGFloat(s.y + s.vy * a + 9 * a * a) * cell
            let d = UI.snap(cell * 0.2 * (1 - a / 1.2))
            ctx.fill(Path(CGRect(x: UI.snap(x - d / 2), y: UI.snap(y - d / 2), width: d, height: d)),
                     with: .color(Color(hex: s.color).opacity(max(0, 1 - a / 0.6))))
        }
        for p in pops {
            let a = now - p.born
            let at = CGPoint(x: ox + CGFloat(p.x) * cell, y: oy + CGFloat(p.y - a * 1.4) * cell - cell * 0.4)
            let fade = a < 0.6 ? 1 : max(0, 1 - (a - 0.6) / 0.3)
            // An ink outline keeps light letters readable on the pale board.
            let ink = ctx.resolve(Text(p.text).font(.halcyon(bold: true)).foregroundStyle(UI.ink.opacity(fade)))
            for (dx, dy) in [(-1.0, 0.0), (1, 0), (0, -1), (0, 1), (1, 1)] { ctx.draw(ink, at: CGPoint(x: at.x + dx, y: at.y + dy)) }
            ctx.draw(Text(p.text).font(.halcyon(bold: true)).foregroundStyle(Color(hex: p.color).opacity(fade)), at: at)
        }
        // …and a white flash the moment the snake hits something.
        if let a = crashAge, a < 0.16 {
            ctx.fill(Path(CGRect(x: ox, y: oy, width: bw, height: bh)), with: .color(.white.opacity(0.7 * (1 - a / 0.16))))
        }

        if players == 2, let r = roundResult {
            let line = champion.map { $0 == 0 ? T("PLAYER 1 WINS!") : T("PLAYER 2 WINS!") }
                ?? (r == 2 ? T("DRAW!") : r == 0 ? T("PLAYER 1 WINS THE ROUND") : T("PLAYER 2 WINS THE ROUND"))
            let text = ctx.resolve(Text(line).font(.halcyon(1.2, bold: true)).foregroundStyle(UI.ink))
            let ts = text.measure(in: size)
            for up in [false, true] {
                var c = ctx
                c.translateBy(x: size.width / 2, y: oy + bh / 2)
                if up { c.rotate(by: .degrees(180)) }
                let box = CGRect(x: -ts.width / 2 - 8, y: 18, width: ts.width + 16, height: ts.height + 10)
                c.fill(Path(box), with: .color(Color(hex: 0xF2CF4A)))
                c.stroke(Path(box), with: .color(UI.ink), lineWidth: 2)
                c.draw(text, at: CGPoint(x: box.midX, y: box.midY))
            }
        }
    }

    /// `crashAge` is set for a snake that just crashed: it blinks red, then greys out from the
    /// head to the tail. `bulges` are the body segments with a swallowed treat in them.
    private func drawSnake(_ ctx: inout GraphicsContext, _ snake: [P], _ dir: P, colors: (UInt32, UInt32, UInt32), crashAge: Double?,
                           bulges: Set<Int>, rect: (P) -> CGRect, cell: CGFloat) {
        for (i, p) in snake.enumerated().reversed() {
            let r = rect(p)
            var inset: CGFloat = i == 0 ? 0.5 : (i == snake.count - 1 ? cell * 0.22 : cell * 0.1)
            if i > 0 && bulges.contains(i) { inset = -cell * 0.04 }
            let body = r.insetBy(dx: inset, dy: inset)
            var color = i == 0 ? Color(hex: colors.0) : (i % 2 == 0 ? Color(hex: colors.1) : Color(hex: colors.2))
            if let a = crashAge {
                if a < 0.3 {
                    if Int(a * 14) % 2 == 0 { color = Color(hex: 0xC8402E) }
                } else {
                    let grey = a - 0.3 > Double(i) * 0.55 / Double(max(1, snake.count))
                    color = grey ? Color(hex: i % 2 == 0 ? 0x7C7E78 : 0x9A9C96) : Color(hex: 0xC8402E)
                }
            }
            ctx.fill(Path(roundedRect: body, cornerRadius: cell * 0.28), with: .color(color))
            ctx.stroke(Path(roundedRect: body, cornerRadius: cell * 0.28), with: .color(UI.ink.opacity(0.55)), lineWidth: 1)
            if i == 0 {
                let c = CGPoint(x: r.midX, y: r.midY)
                let fx = CGFloat(dir.x), fy = CGFloat(dir.y)
                let side = CGPoint(x: -fy, y: fx)
                for s in [-1.0, 1.0] as [CGFloat] {
                    let e = CGPoint(x: c.x + fx * cell * 0.12 + side.x * s * cell * 0.22, y: c.y + fy * cell * 0.12 + side.y * s * cell * 0.22)
                    let er = cell * 0.17
                    ctx.fill(Path(ellipseIn: CGRect(x: e.x - er, y: e.y - er, width: er * 2, height: er * 2)), with: .color(.white))
                    if crashAge != nil {
                        // Knocked out: little crosses for eyes.
                        var x = Path()
                        let k = er * 0.7
                        x.move(to: CGPoint(x: e.x - k, y: e.y - k)); x.addLine(to: CGPoint(x: e.x + k, y: e.y + k))
                        x.move(to: CGPoint(x: e.x + k, y: e.y - k)); x.addLine(to: CGPoint(x: e.x - k, y: e.y + k))
                        ctx.stroke(x, with: .color(UI.ink), lineWidth: 1.5)
                        continue
                    }
                    let pr = cell * 0.08
                    ctx.fill(Path(ellipseIn: CGRect(x: e.x + fx * pr - pr, y: e.y + fy * pr - pr, width: pr * 2, height: pr * 2)), with: .color(UI.ink))
                }
                if Int(now * 4) % 3 == 0 && crashAt == nil {
                    var tongue = Path()
                    let tip = CGPoint(x: c.x + fx * cell * 0.8, y: c.y + fy * cell * 0.8)
                    tongue.move(to: CGPoint(x: c.x + fx * cell * 0.5, y: c.y + fy * cell * 0.5))
                    tongue.addLine(to: tip)
                    ctx.stroke(tongue, with: .color(Color(hex: 0xC8402E)), lineWidth: 2)
                }
            }
        }
    }
}

struct SnakeView: View {
    @ObservedObject var win: WindowModel
    @EnvironmentObject var prefs: Prefs
    @StateObject private var game = SnakeGame()
    @State private var swipeFrom: CGPoint?
    @State private var swipeFrom2: CGPoint?

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                TimelineView(.animation(paused: win.minimized || !win.isActive || game.phase != .playing || game.paused)) { tl in
                    Canvas { ctx, size in
                        game.step(tl.date.timeIntervalSinceReferenceDate)
                        game.draw(&ctx, size)
                    }
                }
                // Swipe anywhere on the board; long swipes can turn more than once. In a battle the
                // top half belongs to player 2 and the bottom half to player 1, so both can swipe at once.
                VStack(spacing: 0) {
                    if game.players == 2 { swipeArea($swipeFrom2, player: 1) }
                    swipeArea($swipeFrom, player: 0)
                }
                // One player: a tap on the score strip pauses. (In a battle the strip is player 2's
                // side of the board, so the pause key sits by the instructions instead.)
                if game.players == 1 && game.phase == .playing && !game.paused {
                    VStack(spacing: 0) {
                        Color.black.opacity(0.001).frame(height: SnakeGame.hudH)
                            .contentShape(Rectangle())
                            .onTapGesture { game.togglePause() }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel(T("Pause"))
                        Spacer(minLength: 0)
                    }
                }
                overlay
            }
            .bevel(.sunken, fill: Color(hex: 0xF4F2EA))
            if game.players == 2 && game.phase == .playing {
                HStack(spacing: 6) {
                    Text(T("PLAYER 1: swipe on the bottom half.\nPLAYER 2: swipe on the top half."))
                        .font(.halcyon()).foregroundStyle(UI.ink).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    pauseKey
                }
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity).frame(height: 112).bevel(.thinSunken)
            } else {
                pad
            }
        }
        .padding(6)
        .onChange(of: win.isActive) { if !win.isActive { game.holdForWindow() } else { game.lastTick = nil } }
        .onChange(of: win.minimized) { if win.minimized { game.holdForWindow() } else { game.lastTick = nil } }
    }

    static let pauseSprite = ["kk.kk", "kk.kk", "kk.kk", "kk.kk", "kk.kk", "kk.kk", "kk.kk"]
    static let playSprite = ["k....", "kkk..", "kkkk.", "kkkkk", "kkkk.", "kkk..", "k...."]

    /// The middle key of the pad: pause, or carry on.
    private var pauseKey: some View {
        Button { game.togglePause() } label: {
            Sprite(rows: game.paused ? Self.playSprite : Self.pauseSprite, pixel: UI.px * 1.5).frame(width: 52, height: 34)
        }
        .buttonStyle(.retro)
        .disabled(game.phase != .playing)
        .accessibilityLabel(game.paused ? T("Resume") : T("Pause"))
    }

    private func swipeArea(_ from: Binding<CGPoint?>, player: Int) -> some View {
        Color.black.opacity(0.001)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { g in
                    let start = from.wrappedValue ?? g.startLocation
                    let dx = g.location.x - start.x, dy = g.location.y - start.y
                    if max(abs(dx), abs(dy)) > 18 {
                        if abs(dx) > abs(dy) { game.turn(dx > 0 ? 1 : -1, 0, player: player) } else { game.turn(0, dy > 0 ? 1 : -1, player: player) }
                        from.wrappedValue = g.location
                    } else if from.wrappedValue == nil {
                        from.wrappedValue = g.startLocation
                    }
                }
                .onEnded { _ in from.wrappedValue = nil })
    }

    private var pad: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow { Color.clear.frame(width: 1, height: 1); arrow(0, -1); Color.clear.frame(width: 1, height: 1) }
            GridRow { arrow(-1, 0); pauseKey; arrow(1, 0) }
            GridRow { Color.clear.frame(width: 1, height: 1); arrow(0, 1); Color.clear.frame(width: 1, height: 1) }
        }
        .frame(height: 112)
    }

    private func arrow(_ dx: Int, _ dy: Int) -> some View {
        Button { game.turn(dx, dy) } label: {
            Sprite(rows: QuestView.arrowSprite(dx, dy), pixel: UI.px * 1.5).frame(width: 56, height: 34)
        }
        .buttonStyle(.retro)
        .accessibilityLabel(QuestView.arrowName(dx, dy))
    }

    @ViewBuilder
    private var overlay: some View {
        switch game.phase {
        case .title:
            card {
                Sprite(rows: PixelArt.snake, pixel: 3)
                Text(T("BYTE SNAKE")).font(.halcyon(2, bold: true))
                Text(T("Swipe or use the arrows to steer. Eat apples to grow longer, but don't bite yourself!\n\nGolden floppies are worth 50 for a few seconds. Catch a Y2K bug for 30."))
                    .font(.halcyon()).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Text(rules).font(.halcyon()).foregroundStyle(UI.teal).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                modes
                picker
                Button(T("Start")) { game.start() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
        case .playing where game.paused:
            card {
                Text(T("PAUSED")).font(.halcyon(2, bold: true))
                if game.players == 1 {
                    Text(T("Score {0}", game.score)).font(.halcyon(1.2, bold: true))
                }
                Button(T("Resume")) { game.togglePause() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
        case .over where game.players == 2:
            card {
                Text(game.champion == 1 ? T("PLAYER 2 WINS!") : T("PLAYER 1 WINS!")).font(.halcyon(1.8, bold: true))
                    .foregroundStyle(Color(hex: game.champion == 1 ? 0xC8602E : 0x0E7C86))
                Text("\(game.wins[0]) \u{2013} \(game.wins[1])").font(.halcyon(1.5, bold: true))
                modes
                picker
                Button(T("Play Again")) { game.start() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
        case .over:
            card {
                Text(T("Game Over")).font(.halcyon(2, bold: true)).foregroundStyle(Color(hex: 0xC8402E))
                Text(T("Score {0}", game.score)).font(.halcyon(1.5, bold: true))
                Text(T("Length {0}", game.snake.count)).font(.halcyon())
                if game.bestCombo >= 2 {
                    Text(T("Best combo \u{00d7}{0}", game.bestCombo)).font(.halcyon()).foregroundStyle(Color(hex: 0xC8602E))
                }
                if game.newBest { Text(T("New best!")).font(.halcyon(bold: true)).foregroundStyle(UI.teal) }
                modes
                picker
                Button(T("Play Again")) { game.start() }.buttonStyle(.retro(bold: true, minWidth: 90))
            }
        case .playing:
            if !win.isActive && !win.minimized {
                Text(T("PAUSED")).font(.halcyon(1.5, bold: true)).foregroundStyle(UI.ink).padding(10).bevel(.raised)
            }
        }
    }

    /// One player, or a battle with a friend on the same iPhone.
    private var modes: some View {
        HStack(spacing: 2) {
            Button { game.choose(players: 1); Sound.shared.play(.click) } label: { Text(T("1 Player")).padding(.horizontal, 8) }
                .buttonStyle(PressStyle(on: game.players == 1))
            Button { game.choose(players: 2); Sound.shared.play(.click) } label: { Text(T("2 Players")).padding(.horizontal, 8) }
                .buttonStyle(PressStyle(on: game.players == 2))
        }
    }

    private var rules: String {
        if game.players == 2 { return T("Battle: the first snake to crash loses the round. First to 3 rounds wins!") }
        let level: String
        switch game.difficulty {
        case .easy: level = T("Easy: slow, and you can pass through the walls.")
        case .medium: level = T("Medium: the walls are solid.")
        case .hard: level = T("Hard: fast, and bad sectors appear as you grow.")
        }
        return level + "\n" + T("Apples in quick succession build a combo.")
    }

    private var picker: some View {
        DifficultyPicker(value: game.difficulty) { d in
            prefs.setDifficulty(d, "snake")
            game.difficulty = d
        }
    }

    private func card<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(spacing: 9, content: c)
            .foregroundStyle(UI.ink)
            .padding(14)
            .frame(maxWidth: 280)
            .bevel(.raised)
            .compositingGroup()
            .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
    }
}
