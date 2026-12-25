import SwiftUI

/// DEFRAG: every file on the disk has been scattered. Move the pieces so each
/// file sits in one connected block again, in as few moves as you can.
final class DefragGame: ObservableObject {
    static let cols = 8, rows = 9
    /// Hints per puzzle on the normal levels (the Daily Defrag has none).
    static let hintsPerPuzzle = 3

    enum Cell: Equatable { case empty, bad, file(Int) }

    /// One block of a file on the board. `tag` stays with the block as it moves, so the
    /// board can slide it from cell to cell instead of making it jump.
    struct Block: Identifiable {
        let tag: Int
        let at: Int
        let file: Int
        var id: Int { tag }
    }

    static let files: [(name: String, color: Color)] = [
        ("KERNEL.SYS", Color(hex: 0x2E5BB8)), ("GAME.EXE", Color(hex: 0xC8402E)), ("PHOTO.PIC", Color(hex: 0x3E9A48)),
        ("SONG.MID", Color(hex: 0xE8822C)), ("DIARY.TXT", Color(hex: 0x7A4AA8)), ("MAIL.BOX", Color(hex: 0x0E9AA4)),
    ]

    @Published var cells: [Cell] = []
    /// A block's tag for each cell (0 where there is no block), moved along with `cells`.
    @Published private(set) var tags: [Int] = []
    @Published var selected: Int?
    @Published var moves = 0
    @Published var par = 0
    @Published var level = 1
    @Published var difficulty = Difficulty.medium
    @Published var solved = false
    /// The Daily Defrag number while playing today's puzzle; nil for the normal levels.
    @Published var daily: Int?
    /// The move the Hint button suggested, until a block moves.
    @Published private(set) var hint: (from: Int, to: Int)?
    @Published private(set) var hintsLeft = DefragGame.hintsPerPuzzle
    /// True while a hint is being worked out off the main thread.
    @Published private(set) var thinking = false
    /// After a solve: where each block (by tag) settles in the defrag sweep, packed file by file
    /// from the top-left like a real defragmenter. Only for show: `cells` keeps the player's layout.
    @Published private(set) var packed: [Int: Int]?
    /// True while the solve sweep runs; the result box waits for it.
    @Published private(set) var sweeping = false
    /// The file that was just put back together, and a counter that ticks each time, to flash it.
    @Published private(set) var joinedFile: Int?
    @Published private(set) var joinedTick = 0
    /// Best stars ever earned on this level at this difficulty, and whether this solve beat them.
    @Published private(set) var bestStars = 0
    @Published private(set) var newBest = false
    private var history: [(Int, Int)] = []
    private var initial: [Cell] = []
    private var initialTags: [Int] = []
    /// Tags keep counting up across puzzles, so a new puzzle's blocks never slide in from the old one.
    private var nextTag = 1
    private var sweepRun = 0
    /// A puzzle pays its bits once: Start Over replays the same puzzle for fun, not for bits.
    private var paid = false
    var fileCount = 2
    var onSolved: (() -> Void)?

    init(level: Int, difficulty: Difficulty) {
        self.difficulty = difficulty
        start(level: level)
    }

    /// Daily Defrag #1 was 27 October 2026.
    static func number(onDay day: Int) -> Int { max(1, day - Daily.day(2026, 10, 27) + 1) }
    static var todaysNumber: Int { number(onDay: Daily.dayNumber()) }

    /// Today's puzzle: the date is the seed, so everyone in the world gets the same one.
    func startDaily() {
        let n = Self.todaysNumber
        daily = n
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: n) &* 7919 &+ 1996)
        // Somewhere between a medium level 4 and level 7, picked by the date too.
        let lv = Int.random(in: 4...7, using: &rng)
        fileCount = min(2 + (lv - 1) / 2, Self.files.count)
        var size = min(3 + (lv + 1) / 2, 8)
        let bad = min(lv / 2, 8)
        let scramble = min(2 + lv, 16)
        var tries = 0
        while true {
            if let g = Self.generate(files: fileCount, size: size, bad: bad, scramble: scramble, rng: &rng) {
                cells = g
                break
            }
            tries += 1
            if tries % 200 == 0 && size > 3 { size -= 1 }
        }
        newPuzzle(par: scramble)
    }

    /// Easy: fewer, smaller files and no bad sectors at first. Hard: more files, bigger ones,
    /// more bad sectors and a longer scramble.
    func start(level: Int) {
        daily = nil
        self.level = level
        let s = difficulty.step
        fileCount = min(max(2, 2 + (level - 1) / 2 + s), Self.files.count)
        var size = min(max(3, 3 + (level + 1) / 2 + s), 8)
        let bad = min(max(0, level / 2 + difficulty.pick(-1, 0, 2)), 8)
        let scramble = min(max(2, 2 + level + s * 2), 16)
        var tries = 0
        var rng = SystemRandomNumberGenerator()
        while true {
            if let g = Self.generate(files: fileCount, size: size, bad: bad, scramble: scramble, rng: &rng) {
                cells = g
                break
            }
            tries += 1
            if tries % 200 == 0 && size > 3 { size -= 1 }   // a crowded disk: make files a little smaller
        }
        newPuzzle(par: scramble)
    }

    /// Fresh tags, hints and best stars for the puzzle just laid out in `cells`.
    private func newPuzzle(par: Int) {
        tags = cells.map { c in
            guard case .file = c else { return 0 }
            defer { nextTag += 1 }
            return nextTag
        }
        initial = cells
        initialTags = tags
        self.par = par
        paid = false
        hintsLeft = Self.hintsPerPuzzle
        bestStars = daily == nil ? Self.bestStars(difficulty, level) : 0
        reset()
    }

    /// Start Over: the same puzzle from the top. The blocks slide back to where they began.
    func restart() { cells = initial; tags = initialTags; reset() }

    private func reset() {
        moves = 0
        history = []
        selected = nil
        solved = false
        hint = nil
        packed = nil
        sweeping = false
        joinedFile = nil
        newBest = false
        sweepRun += 1
    }

    /// Every block on the board, in cell order.
    var blocks: [Block] {
        cells.indices.compactMap { i in
            guard case .file(let f) = cells[i] else { return nil }
            return Block(tag: tags[i], at: i, file: f)
        }
    }

    func tap(_ i: Int) {
        guard !solved else { return }
        switch cells[i] {
        case .file:
            selected = selected == i ? nil : i
            Sound.shared.play(.click, volume: 0.6)
            if selected != nil { Haptics.pickUp() }
        case .bad:
            Sound.shared.play(.error, volume: 0.6)
            Events.ouch()
        case .empty:
            guard let s = selected else { return }
            move(s, to: i)
        }
    }

    /// Picks up a block without the tap's on/off toggle (the start of a drag).
    func pick(_ i: Int) {
        guard !solved, case .file = cells[i], selected != i else { return }
        selected = i
        Sound.shared.play(.click, volume: 0.6)
        Haptics.pickUp()
    }

    /// Moves the block at `from` into the empty cell `to`: one move.
    func move(_ from: Int, to: Int) {
        guard !solved, case .file(let f) = cells[from], cells[to] == .empty else { return }
        let before = pieces(f)
        cells[to] = cells[from]
        cells[from] = .empty
        tags[to] = tags[from]
        tags[from] = 0
        history.append((from, to))
        moves += 1
        selected = nil
        hint = nil
        Haptics.drop()
        if Self.isSolved(cells, files: fileCount) {
            Sound.shared.play(.seek)
            finishPuzzle()
        } else if before > 1 && pieces(f) == 1 {
            // A file is whole again: a bright ding and a flash on its blocks.
            Sound.shared.play(.ding, volume: 0.7)
            joinedFile = f
            joinedTick += 1
        } else {
            Sound.shared.play(.seek)
        }
    }

    private func finishPuzzle() {
        solved = true
        if daily == nil {
            let stars = self.stars
            if stars > bestStars {
                newBest = bestStars > 0
                bestStars = stars
                UserDefaults.standard.set(stars, forKey: Self.starsKey(difficulty, level))
            }
            // Solving a level opens the next one, even if the window is closed before Next Level.
            let p = Prefs.shared
            if p.record("defrag", difficulty) < level + 1 { p.setRecord("defrag", difficulty, level + 1) }
        }
        onSolved?()
        Events.win("defrag")
        if !paid {
            paid = true
            Events.finish("defrag", score: moves, won: true, difficulty: difficulty)
        }
        // The defrag sweep: a read head runs down the disk and every block settles in behind it.
        packed = Self.packing(cells, tags, files: fileCount)
        sweeping = true
        let run = sweepRun
        for t in [0.4, 0.62] {
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in
                if self?.sweepRun == run { Sound.shared.play(.seek, volume: 0.45) }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            if self?.sweepRun == run { Sound.shared.play(.solved) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) { [weak self] in
            guard let self, self.sweepRun == run else { return }
            self.sweeping = false
        }
    }

    /// Takes back the last move. On the levels the move counter goes back too; the Daily Defrag
    /// keeps its old rule, where taking a move back costs a move like any other.
    func undo() {
        guard !solved, let (a, b) = history.popLast() else { return }
        cells[a] = cells[b]
        cells[b] = .empty
        tags[a] = tags[b]
        tags[b] = 0
        moves = daily == nil ? max(0, moves - 1) : moves + 1
        selected = nil
        hint = nil
        joinedFile = nil
        Sound.shared.play(.seek)
    }

    var canUndo: Bool { !solved && !history.isEmpty }

    /// Works out a helpful move (off the main thread: it looks two moves ahead when one isn't
    /// enough), then picks up that block and marks where it should go. Uses up one hint.
    func askHint() {
        guard daily == nil, !solved, !thinking else { return }
        if let h = hint { selected = h.from; return }   // already showing: point at it again
        guard hintsLeft > 0 else { return }
        thinking = true
        let board = cells, files = fileCount
        DispatchQueue.global(qos: .userInitiated).async {
            let h = Self.helpfulMove(board, files: files)
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.thinking = false
                // The board changed while thinking (or the puzzle did): that hint is stale.
                guard let h, self.cells == board, !self.solved else { return }
                self.hint = h
                self.selected = h.from
                self.hintsLeft -= 1
                Sound.shared.play(.chime, volume: 0.5)
                Haptics.pickUp()
            }
        }
    }

    var stars: Int { moves <= par ? 3 : moves <= par + 3 ? 2 : 1 }

    /// Pieces of each file, as connected groups.
    func pieces(_ f: Int) -> Int { Self.groups(cells, f).count }

    var fragmentedPercent: Int {
        var loose = 0, total = 0
        for f in 0..<fileCount {
            let g = Self.groups(cells, f)
            let n = g.reduce(0) { $0 + $1.count }
            total += n
            loose += n - (g.map(\.count).max() ?? 0)
        }
        return total == 0 ? 0 : loose * 100 / total
    }

    /// Empty cells where the picked-up block would touch another piece of its own file.
    func goodSpots(for i: Int) -> Set<Int> {
        guard case .file(let f) = cells[i] else { return [] }
        return Set(cells.indices.filter { e in
            cells[e] == .empty && Self.neighbours(e).contains { $0 != i && cells[$0] == .file(f) }
        })
    }

    // MARK: stars

    static func starsKey(_ d: Difficulty, _ level: Int) -> String { "defrag.stars.\(d.key).\(level)" }
    static func bestStars(_ d: Difficulty, _ level: Int) -> Int { UserDefaults.standard.integer(forKey: starsKey(d, level)) }

    // MARK: puzzle maths

    static func neighbours(_ i: Int) -> [Int] {
        let x = i % cols, y = i / cols
        var out: [Int] = []
        if x > 0 { out.append(i - 1) }
        if x < cols - 1 { out.append(i + 1) }
        if y > 0 { out.append(i - cols) }
        if y < rows - 1 { out.append(i + cols) }
        return out
    }

    static func groups(_ cells: [Cell], _ f: Int) -> [[Int]] {
        var seen = Set<Int>(), out: [[Int]] = []
        for i in cells.indices where cells[i] == .file(f) && !seen.contains(i) {
            var group: [Int] = [], stack = [i]
            seen.insert(i)
            while let c = stack.popLast() {
                group.append(c)
                for nb in neighbours(c) where cells[nb] == .file(f) && !seen.contains(nb) {
                    seen.insert(nb)
                    stack.append(nb)
                }
            }
            out.append(group)
        }
        return out
    }

    static func isSolved(_ cells: [Cell], files: Int) -> Bool {
        (0..<files).allSatisfy { groups(cells, $0).count <= 1 }
    }

    /// Lay out solved files first, then scatter pieces, so every puzzle can be solved within par.
    static func generate<R: RandomNumberGenerator>(files: Int, size: Int, bad: Int, scramble: Int, rng: inout R) -> [Cell]? {
        var c = [Cell](repeating: .empty, count: cols * rows)
        for _ in 0..<bad {
            if let i = c.indices.filter({ c[$0] == .empty }).randomElement(using: &rng) { c[i] = .bad }
        }
        for f in 0..<files {
            guard var seed = c.indices.filter({ c[$0] == .empty }).randomElement(using: &rng) else { return nil }
            var region = [seed]
            c[seed] = .file(f)
            while region.count < size {
                let frontier = region.flatMap(neighbours).filter { c[$0] == .empty }
                guard let next = frontier.randomElement(using: &rng) else { return nil }
                c[next] = .file(f)
                region.append(next)
                seed = next
            }
        }
        for _ in 0..<scramble {
            let blocks = c.indices.filter { if case .file = c[$0] { return true } else { return false } }
            guard let from = blocks.randomElement(using: &rng), case .file(let f) = c[from] else { return nil }
            let spots = c.indices.filter { i in c[i] == .empty && !neighbours(i).contains { c[$0] == .file(f) && $0 != from } }
            guard let to = spots.randomElement(using: &rng) else { return nil }
            c[to] = c[from]
            c[from] = .empty
        }
        return isSolved(c, files: files) ? nil : c
    }

    /// Where every block (by tag) goes in a fully defragmented disk: file 0 first, then file 1 and
    /// so on, filling the cells in reading order and stepping over bad sectors.
    static func packing(_ cells: [Cell], _ tags: [Int], files: Int) -> [Int: Int] {
        let free = cells.indices.filter { cells[$0] != .bad }
        var out: [Int: Int] = [:], k = 0
        for f in 0..<files {
            for i in cells.indices where cells[i] == .file(f) && k < free.count {
                out[tags[i]] = free[k]
                k += 1
            }
        }
        return out
    }

    // MARK: hints

    /// How far one file is from done: blocks outside its biggest piece count most, extra pieces a bit.
    /// Written with a flat array instead of `groups` because the hint search calls it many thousand times.
    static func fileCost(_ c: [Cell], _ f: Int) -> Int {
        var seen = [Bool](repeating: false, count: c.count)
        var total = 0, biggest = 0, pieces = 0
        var stack: [Int] = []
        for i in c.indices where !seen[i] && c[i] == .file(f) {
            seen[i] = true
            stack.append(i)
            var size = 0
            while let k = stack.popLast() {
                size += 1
                let x = k % cols
                for nb in [x > 0 ? k - 1 : -1, x < cols - 1 ? k + 1 : -1, k - cols, k + cols]
                where nb >= 0 && nb < c.count && !seen[nb] && c[nb] == .file(f) {
                    seen[nb] = true
                    stack.append(nb)
                }
            }
            total += size
            biggest = max(biggest, size)
            pieces += 1
        }
        return (total - biggest) * 4 + max(0, pieces - 1) * 3
    }

    /// The single move that leaves the disk least fragmented, and how fragmented that is.
    private static func bestSingle(_ c: [Cell], _ costs: [Int], skip: Int = -1) -> (move: (Int, Int)?, cost: Int) {
        let total = costs.reduce(0, +)
        let empties = c.indices.filter { c[$0] == .empty }
        var best: (Int, Int)?, bestCost = Int.max
        var work = c
        for i in c.indices where i != skip {
            guard case .file(let f) = c[i] else { continue }
            work[i] = .empty
            for e in empties {
                work[e] = .file(f)
                let k = total - costs[f] + fileCost(work, f)
                if k < bestCost { bestCost = k; best = (i, e) }
                work[e] = .empty
            }
            work[i] = .file(f)
        }
        return (best, bestCost)
    }

    /// A helpful next move: the best single move if one makes progress, otherwise the first half of
    /// the best two-move plan (usually moving a block out of the way). Solves every generated puzzle,
    /// most within par.
    static func helpfulMove(_ cells: [Cell], files: Int) -> (from: Int, to: Int)? {
        let costs = (0..<files).map { fileCost(cells, $0) }
        let now = costs.reduce(0, +)
        let single = bestSingle(cells, costs)
        if single.cost < now, let m = single.move { return (m.0, m.1) }
        var best: (Int, Int)?, bestCost = Int.max
        let empties = cells.indices.filter { cells[$0] == .empty }
        var c1 = cells
        for i in cells.indices {
            guard case .file(let f) = cells[i] else { continue }
            for e in empties {
                c1[i] = .empty
                c1[e] = .file(f)
                var k1 = costs
                k1[f] = fileCost(c1, f)
                if k1.reduce(0, +) <= now {
                    let k = bestSingle(c1, k1, skip: e).cost
                    if k < bestCost { bestCost = k; best = (i, e) }
                }
                c1[e] = .empty
                c1[i] = .file(f)
            }
        }
        if let m = best ?? single.move { return (m.0, m.1) }
        return nil
    }
}

struct DefragView: View {
    let win: WindowModel
    @EnvironmentObject var prefs: Prefs
    @StateObject private var game: DefragGame = {
        let d = Prefs.shared.startingDifficulty("defrag")
        return DefragGame(level: max(1, Prefs.shared.record("defrag", d)), difficulty: d)
    }()
    /// A block being dragged: the cell it came from and where the finger is now.
    @State private var drag: (from: Int, at: CGPoint)?
    /// The block that was just dropped by drag lands without sliding (it is already under the finger).
    @State private var dropped: Int?
    /// 0...1 down the disk while the solve sweep runs.
    @State private var sweepAt: CGFloat = 0

    var body: some View {
        VStack(spacing: 6) {
            header
            GeometryReader { geo in
                let cell = floor(min(geo.size.width / CGFloat(DefragGame.cols), geo.size.height / CGFloat(DefragGame.rows)) * 3) / 3
                board(cell: cell)
                    .padding(UI.px * 2)
                    .bevel(.sunken, fill: Color(hex: 0xE6E6DE))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay { if game.solved && !game.sweeping { solvedBox } }
                    .animation(.easeOut(duration: 0.2), value: game.solved && !game.sweeping)
            }
            legend
            footer
        }
        .padding(6)
        // Past midnight, a daily puzzle left open becomes today's.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            if game.daily != nil && game.daily != DefragGame.todaysNumber { game.startDaily() }
        }
        .onChange(of: game.sweeping) { _, on in
            sweepAt = 0
            if on { withAnimation(.linear(duration: 0.85).delay(0.1)) { sweepAt = 1 } }
        }
        .onAppear {
            game.onSolved = { recordDaily() }
            if Prefs.arg("open") == "defrag" && Prefs.flag("daily") { game.startDaily() }
            #if DEBUG
            // -defragWin YES: pretend today's puzzle was just solved, to check the result box.
            if Prefs.flag("defragWin") { game.moves = game.par + 2; game.solved = true; recordDaily() }
            // -defragAuto YES: the hint engine plays the levels by itself, one move a second.
            if Prefs.flag("defragAuto") { autoplay() }
            #endif
        }
    }

    #if DEBUG
    private func autoplay() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak game] in
            guard let game else { return }   // the window was closed
            if game.solved {
                if !game.sweeping && game.daily == nil { game.start(level: game.level + 1) }
            } else if let m = DefragGame.helpfulMove(game.cells, files: game.fileCount) {
                game.move(m.from, to: m.to)
            }
            autoplay()
        }
    }
    #endif

    // MARK: the disk

    private func board(cell: CGFloat) -> some View {
        let w = cell * CGFloat(DefragGame.cols), h = cell * CGFloat(DefragGame.rows)
        let held = drag?.from ?? game.selected
        let spots = held.map { game.goodSpots(for: $0) } ?? []
        let hovered = drag.map { index(at: $0.at, cell: cell) }
        return ZStack(alignment: .topLeading) {
            ForEach(game.cells.indices, id: \.self) { i in
                DefragCell(cell: game.cells[i],
                           tint: spots.contains(i) ? held.flatMap(fileAt) : nil,
                           target: game.hint?.to == i || (hovered == i && game.cells[i] == .empty))
                    .frame(width: cell, height: cell)
                    .offset(x: CGFloat(i % DefragGame.cols) * cell, y: CGFloat(i / DefragGame.cols) * cell)
            }
            ForEach(game.blocks) { b in
                let pos = game.packed?[b.tag] ?? b.at
                let dragging = drag?.from == b.at
                DefragBlock(file: b.file, selected: game.selected == b.at && !dragging,
                            flash: b.file == game.joinedFile ? game.joinedTick : 0)
                    .frame(width: cell, height: cell)
                    .scaleEffect(dragging ? 1.15 : 1)
                    .shadow(color: .black.opacity(dragging ? 0.35 : 0), radius: 0, x: UI.px * 2, y: UI.px * 2)
                    .offset(dragging
                            ? CGSize(width: drag!.at.x - cell / 2, height: drag!.at.y - cell / 2)
                            : CGSize(width: CGFloat(pos % DefragGame.cols) * cell, height: CGFloat(pos / DefragGame.cols) * cell))
                    .zIndex(dragging ? 2 : 1)
                    .animation(b.tag == dropped ? nil : slide(to: pos), value: pos)
            }
            if game.sweeping {
                // The read head of the sweep.
                VStack(spacing: 0) {
                    UI.tealLight.opacity(0.35).frame(height: cell * 0.6)
                    UI.teal.frame(height: UI.px * 1.5)
                }
                .frame(width: w)
                .offset(y: sweepAt * h - cell * 0.6)
                .frame(width: w, height: h, alignment: .topLeading)
                .clipped()
                .allowsHitTesting(false)
                .zIndex(3)
            }
        }
        .frame(width: w, height: h, alignment: .topLeading)
        .contentShape(Rectangle())
        .gesture(boardGesture(cell: cell))
    }

    /// How a block moves to `pos`: a quick slide for a move or undo, and in the solve sweep a
    /// slower one that waits for the read head to reach its row.
    private func slide(to pos: Int) -> Animation {
        guard game.packed != nil else { return .easeInOut(duration: 0.18) }
        let row = Double(pos / DefragGame.cols) / Double(DefragGame.rows)
        let col = Double(pos % DefragGame.cols) / Double(DefragGame.cols)
        return .easeInOut(duration: 0.3).delay(0.1 + row * 0.7 + col * 0.06)
    }

    private func fileAt(_ i: Int) -> Int? {
        if case .file(let f) = game.cells[i] { return f } else { return nil }
    }

    private func index(at p: CGPoint, cell: CGFloat) -> Int {
        let x = min(max(Int(p.x / cell), 0), DefragGame.cols - 1)
        let y = min(max(Int(p.y / cell), 0), DefragGame.rows - 1)
        return y * DefragGame.cols + x
    }

    /// Tap a block then an empty cell, or drag a block straight onto one.
    private func boardGesture(cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                guard !game.solved else { return }
                if var d = drag {
                    d.at = v.location
                    drag = d
                    return
                }
                let from = index(at: v.startLocation, cell: cell)
                let moved = hypot(v.translation.width, v.translation.height)
                guard moved > cell * 0.3, fileAt(from) != nil else { return }
                game.pick(from)
                dropped = nil
                drag = (from, v.location)
            }
            .onEnded { v in
                guard let d = drag else {
                    game.tap(index(at: v.location, cell: cell))
                    return
                }
                let to = index(at: v.location, cell: cell)
                if to != d.from && game.cells[to] == .empty {
                    dropped = game.tags[d.from]
                    drag = nil
                    game.move(d.from, to: to)
                    // Once it has landed, the block slides again like any other.
                    DispatchQueue.main.async { dropped = nil }
                } else {
                    if game.cells[to] == .bad { Sound.shared.play(.error, volume: 0.6); Events.ouch() }
                    // Dropped back where it was, or on something solid: it slides home and stays picked up.
                    withAnimation(.easeOut(duration: 0.15)) { drag = nil }
                }
            }
    }

    // MARK: header, legend, footer

    private var header: some View {
        VStack(spacing: 5) {
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    Button { if game.daily != nil { game.start(level: max(1, prefs.record("defrag", game.difficulty))); Sound.shared.play(.click) } } label: {
                        Text(T("Levels")).padding(.horizontal, 7)
                    }
                    .buttonStyle(PressStyle(on: game.daily == nil))
                    Button { if game.daily != DefragGame.todaysNumber { game.startDaily(); Sound.shared.play(.click) } } label: {
                        Text(T("Daily")).padding(.horizontal, 7)
                    }
                    .buttonStyle(PressStyle(on: game.daily != nil))
                }
                .fixedSize()
                Spacer(minLength: 4)
                if game.daily == nil {
                    DifficultyPicker(value: game.difficulty) { d in
                        prefs.setDifficulty(d, "defrag")
                        game.difficulty = d
                        game.start(level: max(1, prefs.record("defrag", d)))
                    }
                }
            }
            HStack(spacing: 4) {
                if let n = game.daily {
                    Text(T("Daily Defrag #{0}", n)).font(.halcyon(bold: true))
                    Spacer(minLength: 4)
                    Text(T("Streak: {0}", dailyStreak)).font(.halcyon())
                } else {
                    let unlocked = max(1, prefs.record("defrag", game.difficulty))
                    levelArrow(-1, enabled: game.level > 1)
                    Text(T("Level {0}", game.level)).font(.halcyon(bold: true)).fixedSize()
                    levelArrow(1, enabled: game.level < unlocked)
                    StarRow(stars: game.bestStars, size: 1).padding(.leading, 2)
                    Spacer(minLength: 4)
                    Button(T("New")) { game.start(level: game.level); Sound.shared.play(.click) }
                        .buttonStyle(.retro)
                }
            }
            .frame(minHeight: 26)
            .foregroundStyle(UI.ink)
            HStack(spacing: 6) {
            GeometryReader { g in
                let blocks = max(1, Int(g.size.width / 9))
                let bw = (g.size.width + UI.px) / CGFloat(blocks) - UI.px
                let on = Int((Double(100 - game.fragmentedPercent) / 100 * Double(blocks)).rounded())
                HStack(spacing: UI.px) {
                    ForEach(0..<blocks, id: \.self) { i in (i < on ? UI.teal : Color.clear).frame(width: bw) }
                }
            }
            .frame(height: 12)
            .padding(UI.px * 2)
            .bevel(.sunken, fill: UI.paper)
            .animation(.easeOut(duration: 0.25), value: game.fragmentedPercent)
                Text(T("{0}% fragmented", game.fragmentedPercent)).font(.halcyon()).foregroundStyle(UI.ink).fixedSize()
            }
        }
    }

    /// The ◀ / ▶ buttons beside the level number: back to any level, forward to the ones solved.
    private func levelArrow(_ step: Int, enabled: Bool) -> some View {
        Button {
            game.start(level: game.level + step)
            Sound.shared.play(.click)
        } label: {
            Sprite(rows: step < 0 ? Self.leftArrow : Self.rightArrow, pixel: UI.px)
                .opacity(enabled ? 1 : 0.35)
                .frame(width: 14)
        }
        .buttonStyle(.retro)
        .disabled(!enabled)
        .accessibilityLabel(step < 0 ? T("Previous level") : T("Next level"))
    }

    static let leftArrow = ["...k", "..kk", ".kkk", "kkkk", ".kkk", "..kk", "...k"]
    static let rightArrow = ["k...", "kk..", "kkk.", "kkkk", "kkk.", "kk..", "k..."]

    private var legend: some View {
        let cols = [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)]
        return LazyVGrid(columns: cols, spacing: 3) {
            ForEach(0..<game.fileCount, id: \.self) { f in
                let p = game.pieces(f)
                HStack(spacing: 5) {
                    DefragGame.files[f].color.frame(width: 12, height: 12).overlay(BevelBorder(style: .thinRaised))
                    Text(DefragGame.files[f].name).font(.halcyon())
                    Text(p <= 1 ? T("OK") : T("{0} pieces", p)).font(.halcyon(bold: p <= 1)).foregroundStyle(p <= 1 ? Color(hex: 0x2E7A38) : UI.shadow)
                }
                .foregroundStyle(UI.ink)
            }
        }
        .padding(6)
        .bevel(.thinSunken)
    }

    private var footer: some View {
        let movesText = Text(T("Moves {0}  Par {1}", game.moves, game.par)).font(.halcyon())
            .foregroundStyle(game.moves > game.par ? Color(hex: 0xA8321E) : UI.ink)
        let buttons = HStack(spacing: 6) {
            Button(T("Undo")) { game.undo() }.disabled(!game.canUndo)
            if game.daily == nil {
                Button(T("Hint ({0})", game.hintsLeft)) { game.askHint() }
                    .disabled(game.solved || game.thinking || (game.hintsLeft == 0 && game.hint == nil))
            }
            Button(T("Start Over")) { game.restart(); Sound.shared.play(.click) }
        }
        .buttonStyle(.retro)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                movesText.fixedSize()
                Spacer(minLength: 0)
                buttons.fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                movesText
                buttons
            }
        }
    }

    private var solvedBox: some View {
        VStack(spacing: 8) {
            Text(T("Defragmentation complete!")).font(.halcyon(bold: true))
            StarRow(stars: game.stars, size: 2)
            Text(Self.movesText(game.moves, game.par)).font(.halcyon())
            if let n = game.daily {
                if let first = dailyMoves(n), first != game.moves {
                    Text(T("Today's score: {0} moves", first)).font(.halcyon()).foregroundStyle(UI.shadow)
                }
                Text(T("A new puzzle comes tomorrow.")).font(.halcyon()).foregroundStyle(UI.shadow)
                HStack(spacing: 6) {
                    Button(T("Share")) { Share.present([shareText(n)]) }
                        .buttonStyle(.retro(bold: true, minWidth: 70))
                    Button(T("Levels")) { game.start(level: max(1, prefs.record("defrag", game.difficulty))) }
                        .buttonStyle(.retro(minWidth: 70))
                }
            } else {
                if game.newBest {
                    Text(T("New best!")).font(.halcyon(bold: true)).foregroundStyle(UI.teal)
                } else if game.stars < 3 {
                    Text(T("3 stars at {0} moves or fewer.", game.par)).font(.halcyon()).foregroundStyle(UI.shadow)
                }
                HStack(spacing: 6) {
                    Button(T("Start Over")) { game.restart(); Sound.shared.play(.click) }
                        .buttonStyle(.retro)
                    Button(T("Next Level \u{2192}")) {
                        let next = game.level + 1
                        prefs.setRecord("defrag", game.difficulty, max(prefs.record("defrag", game.difficulty), next))
                        game.start(level: next)
                        Sound.shared.play(.click)
                    }
                    .buttonStyle(.retro(bold: true))
                }
            }
        }
        .foregroundStyle(UI.ink)
        .padding(14)
        .bevel(.raised)
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
        .transition(.scale.combined(with: .opacity))
    }

    static func movesText(_ moves: Int, _ par: Int) -> String {
        moves == 1 ? T("1 move (par {0})", par) : T("{0} moves (par {1})", moves, par)
    }

    // MARK: Daily Defrag results

    /// Days in a row with the daily puzzle solved (still counts until a day is missed).
    private var dailyStreak: Int {
        let last = prefs.records["defrag.daily.last"] ?? 0
        return last >= DefragGame.todaysNumber - 1 ? prefs.records["defrag.daily.streak"] ?? 0 : 0
    }

    /// The first finish of puzzle #n counts, like a score you can only post once.
    private func dailyMoves(_ n: Int) -> Int? {
        prefs.records["defrag.daily.last"] == n ? prefs.records["defrag.daily.moves"] : nil
    }

    private func recordDaily() {
        guard let n = game.daily, prefs.records["defrag.daily.last"] != n else { return }
        let last = prefs.records["defrag.daily.last"] ?? 0
        let streak = last == n - 1 ? (prefs.records["defrag.daily.streak"] ?? 0) + 1 : 1
        prefs.records["defrag.daily.last"] = n
        prefs.records["defrag.daily.moves"] = game.moves
        prefs.records["defrag.daily.par"] = game.par
        prefs.records["defrag.daily.streak"] = streak
        prefs.records["defrag.daily.best"] = max(streak, prefs.records["defrag.daily.best"] ?? 0)
        let solved = (prefs.records["defrag.daily.count"] ?? 0) + 1
        prefs.records["defrag.daily.count"] = solved
        if solved >= 7 { Awards.earn("daily-7") }
        Wallet.shared.earn(20, for: T("Daily Defrag"))
    }

    /// Spoiler-free result for group chats: one square per move, green up to par, orange after.
    private func shareText(_ n: Int) -> String {
        let moves = dailyMoves(n) ?? game.moves
        let par = prefs.records["defrag.daily.last"] == n ? prefs.records["defrag.daily.par"] ?? game.par : game.par
        let stars = moves <= par ? 3 : moves <= par + 3 ? 2 : 1
        let squares = String(repeating: "\u{1F7E9}", count: min(moves, par)) + String(repeating: "\u{1F7E7}", count: min(12, max(0, moves - par)))
        var lines = ["Halcyon \(Edition.current.number) \u{00b7} " + T("Daily Defrag #{0}", n),
                     String(repeating: "\u{2605}", count: stars) + String(repeating: "\u{2606}", count: 3 - stars) + "  " + Self.movesText(moves, par),
                     squares]
        if dailyStreak > 1 { lines.append(T("Streak: {0}", dailyStreak)) }
        return lines.joined(separator: "\n")
    }
}

/// Three stars, the earned ones lit.
struct StarRow: View {
    let stars: Int
    var size: CGFloat = 1

    var body: some View {
        HStack(spacing: 4 * size / 2) {
            ForEach(0..<3, id: \.self) { i in
                Text(T("\u{2605}")).font(.halcyon(size)).foregroundStyle(i < stars ? UI.orange : UI.shadow)
            }
        }
        .fixedSize()
    }
}

/// One cell of the disk under the blocks: free space, or a bad sector. While a block is held,
/// the free cells where it would join its file glow faintly in that file's colour; the hint's
/// (or the drag's) target cell gets an outline.
struct DefragCell: View {
    let cell: DefragGame.Cell
    var tint: Int?
    var target = false

    var body: some View {
        ZStack {
            if cell == .bad {
                Rectangle().fill(UI.ink)
                    .overlay(Text(T("\u{00d7}")).font(.halcyon(1.5, bold: true)).foregroundStyle(Color(hex: 0xC8402E)))
            } else {
                Rectangle().fill(Color(hex: 0xE6E6DE)).overlay(Rectangle().stroke(Color(hex: 0xD2D2CA), lineWidth: UI.px / 2))
                if let f = tint { Rectangle().fill(DefragGame.files[f].color.opacity(0.28)) }
                if target && cell == .empty {
                    Rectangle().strokeBorder(UI.orange, style: StrokeStyle(lineWidth: UI.px * 1.5, dash: [UI.px * 2, UI.px]))
                }
            }
        }
        .padding(UI.px / 2)
    }
}

/// A block of a file. It blinks while picked up and flashes white when its file is whole again.
struct DefragBlock: View {
    let file: Int
    let selected: Bool
    /// Changes (to a non-zero value) each time this block's file is put back together.
    let flash: Int
    @State private var blink = false
    @State private var glow = 0.0

    var body: some View {
        Rectangle().fill(DefragGame.files[file].color)
            .overlay(BevelBorder(style: .raised).opacity(0.85))
            .overlay { if selected { Rectangle().fill(.white.opacity(blink ? 0.55 : 0.1)) } }
            .overlay(Rectangle().fill(.white.opacity(glow)))
            .padding(UI.px / 2)
            .allowsHitTesting(false)
            .onAppear { if selected { startBlink() } }
            .onChange(of: selected) {
                blink = false
                if selected { startBlink() }
            }
            .onChange(of: flash) { _, tick in
                guard tick > 0 else { return }
                glow = 0.75
                withAnimation(.easeOut(duration: 0.45)) { glow = 0 }
            }
    }

    private func startBlink() {
        withAnimation(.easeInOut(duration: 0.35).repeatForever()) { blink = true }
    }
}
