import Foundation

/// Rules of Quest Maker levels. Foundation only, so Tools/test-quest.sh can
/// compile it on the Mac and prove the sample levels can be won.

enum QTile: UInt8, CaseIterable {
    case floor, wall, bush, water, coin, key, door, spike, box, slimeH, slimeV, start, goal

    var name: String {
        switch self {
        case .floor: "Floor"
        case .wall: "Wall"
        case .bush: "Bush"
        case .water: "Water"
        case .coin: "Coin"
        case .key: "Key"
        case .door: "Door"
        case .spike: "Spikes"
        case .box: "Crate"
        case .slimeH: "Slime \u{2190}\u{2192}"
        case .slimeV: "Slime \u{2191}\u{2193}"
        case .start: "Hero"
        case .goal: "Flag"
        }
    }

    /// Character used to write levels as text.
    var char: Character { Array(".#*~ckD^Bsv@G")[Int(rawValue)] }

    init?(char: Character) {
        guard let i = Array(".#*~ckD^Bsv@G").firstIndex(of: char) else { return nil }
        self.init(rawValue: UInt8(i))
    }
}

struct QuestLevel: Equatable {
    static let w = 12, h = 12
    var tiles: [UInt8]

    init() {
        tiles = [UInt8](repeating: QTile.floor.rawValue, count: Self.w * Self.h)
        for x in 0..<Self.w { tiles[x] = QTile.wall.rawValue; tiles[(Self.h - 1) * Self.w + x] = QTile.wall.rawValue }
        for y in 0..<Self.h { tiles[y * Self.w] = QTile.wall.rawValue; tiles[y * Self.w + Self.w - 1] = QTile.wall.rawValue }
    }

    init(tiles: [UInt8]) {
        self.tiles = tiles.count == Self.w * Self.h ? tiles : QuestLevel().tiles
    }

    init(rows: [String]) {
        var t: [UInt8] = []
        for r in rows {
            let chars = Array(r)
            for x in 0..<Self.w { t.append((x < chars.count ? QTile(char: chars[x]) : nil)?.rawValue ?? 0) }
        }
        self.init(tiles: t)
    }

    subscript(x: Int, y: Int) -> QTile {
        get { QTile(rawValue: tiles[y * Self.w + x]) ?? .floor }
        set { tiles[y * Self.w + x] = newValue.rawValue }
    }

    var rows: [String] {
        (0..<Self.h).map { y in String((0..<Self.w).map { self[$0, y].char }) }
    }

    var hasStart: Bool { tiles.contains(QTile.start.rawValue) }

    /// Levels that arrive in Halcyon Mail. WREN.LVL's coins spell the third number of Wren's code (2).
    static let mail: [(name: String, level: QuestLevel)] = [
        ("WREN.LVL", QuestLevel(rows: [
            "############",
            "#@.........#",
            "#.#######.k#",
            "#.ccccc##..#",
            "######c##..#",
            "##ccccc##..#",
            "##c######..#",
            "##ccccc....#",
            "#######.####",
            "#...s...#G.#",
            "#.......D..#",
            "############",
        ])),
        ("VAULT.LVL", QuestLevel(rows: [
            "############",
            "#@..#..c...#",
            "#.#.#.###..#",
            "#.#...#k#..#",
            "#.###.#.#.##",
            "#c..#...#..#",
            "###.#B~~~..#",
            "#...#..v...#",
            "#.#####.####",
            "#..c....D..#",
            "#.......#.G#",
            "############",
        ])),
    ]

    static let samples: [(name: String, level: QuestLevel)] = [
        ("FIRST.LVL", QuestLevel(rows: [
            "############",
            "#@..c......#",
            "#.####.###.#",
            "#.#..c...#.#",
            "#.#.####.#.#",
            "#c..#..#...#",
            "###.#G.#.###",
            "#...#..#...#",
            "#.###..###.#",
            "#....cc....#",
            "#..*....*..#",
            "############",
        ])),
        ("KEYS.LVL", QuestLevel(rows: [
            "############",
            "#@.c.#.....#",
            "#....D..c..#",
            "#.k..#.....#",
            "######.#####",
            "#....~.....#",
            "#.c..~.B...#",
            "#....~...c.#",
            "###.########",
            "#c..^..^...#",
            "#.........G#",
            "############",
        ])),
        ("SLIMES.LVL", QuestLevel(rows: [
            "############",
            "#@...#....c#",
            "#.##.#.##..#",
            "#.#c...s#..#",
            "#.#.....#..#",
            "#...#v#....#",
            "###.#.#.####",
            "#c..s......#",
            "#.####.###.#",
            "#......#..G#",
            "#.c..^.....#",
            "############",
        ])),
    ]
}

extension QuestLevel {
    /// Built-in levels for the Samples menu, two per difficulty (0 easy, 1 medium, 2 hard).
    /// The first three are also put on drive C: as .LVL files.
    static let library: [(name: String, difficulty: Int, level: QuestLevel)] = [
        (samples[0].name, 0, samples[0].level),
        ("GARDEN.LVL", 0, QuestLevel(rows: [
            "############",
            "#@..*...c..#",
            "#.*.*.**.*.#",
            "#.*...*..*.#",
            "#.*****.**.#",
            "#c....*....#",
            "#****.*.**.#",
            "#.......*c.#",
            "#.*.*****..#",
            "#.*......**#",
            "#c*..k..D.G#",
            "############",
        ])),
        (samples[1].name, 1, samples[1].level),
        ("BRIDGES.LVL", 1, QuestLevel(rows: [
            "############",
            "#@...#..c..#",
            "#.B..#.....#",
            "#....D..B..#",
            "#~~~~#~~~~~#",
            "#....#.....#",
            "#.ck.#...c.#",
            "#....#.....#",
            "###.###.####",
            "#c.........#",
            "#....G.....#",
            "############",
        ])),
        (samples[2].name, 2, samples[2].level),
        ("CASTLE.LVL", 2, QuestLevel(rows: [
            "############",
            "#@..^..c..^#",
            "#.##.##.##.#",
            "#.#s...c.#.#",
            "#.#.####.#.#",
            "#...#kc#...#",
            "###.#..#.###",
            "#c..D..#..c#",
            "#.###v##.#.#",
            "#...^......#",
            "#.c..B~~.G.#",
            "############",
        ])),
    ]
}

/// What happened on one move, for sounds and messages.
struct QEvents: OptionSet {
    let rawValue: Int
    static let moved = QEvents(rawValue: 1 << 0)
    static let bump = QEvents(rawValue: 1 << 1)
    static let coin = QEvents(rawValue: 1 << 2)
    static let key = QEvents(rawValue: 1 << 3)
    static let door = QEvents(rawValue: 1 << 4)
    static let push = QEvents(rawValue: 1 << 5)
    static let splash = QEvents(rawValue: 1 << 6)
    static let died = QEvents(rawValue: 1 << 7)
    static let won = QEvents(rawValue: 1 << 8)
    static let locked = QEvents(rawValue: 1 << 9)
}

struct QSlime: Hashable {
    var x: Int, y: Int, dx: Int, dy: Int
}

/// A level being played. Turn based: you step, then every slime steps.
struct QuestPlay: Hashable {
    private(set) var map: [UInt8]
    private(set) var px = 1, py = 1
    private(set) var keys = 0
    private(set) var coinsLeft = 0
    private(set) var slimes: [QSlime] = []
    private(set) var dead = false
    private(set) var won = false
    private(set) var moves = 0

    init(_ level: QuestLevel) {
        map = level.tiles
        for i in map.indices {
            let x = i % QuestLevel.w, y = i / QuestLevel.w
            switch QTile(rawValue: map[i]) {
            case .start: px = x; py = y; map[i] = QTile.floor.rawValue
            case .slimeH: slimes.append(QSlime(x: x, y: y, dx: 1, dy: 0)); map[i] = QTile.floor.rawValue
            case .slimeV: slimes.append(QSlime(x: x, y: y, dx: 0, dy: 1)); map[i] = QTile.floor.rawValue
            case .coin: coinsLeft += 1
            default: break
            }
        }
    }

    func tile(_ x: Int, _ y: Int) -> QTile {
        guard x >= 0, y >= 0, x < QuestLevel.w, y < QuestLevel.h else { return .wall }
        return QTile(rawValue: map[y * QuestLevel.w + x]) ?? .floor
    }

    private mutating func set(_ x: Int, _ y: Int, _ t: QTile) { map[y * QuestLevel.w + x] = t.rawValue }

    private func slimeAt(_ x: Int, _ y: Int) -> Bool { slimes.contains { $0.x == x && $0.y == y } }

    @discardableResult
    mutating func move(_ dx: Int, _ dy: Int) -> QEvents {
        guard !dead, !won else { return [] }
        var ev: QEvents = []
        let nx = px + dx, ny = py + dy
        switch tile(nx, ny) {
        case .wall, .bush, .water:
            return .bump
        case .door:
            guard keys > 0 else { return .bump }
            keys -= 1
            set(nx, ny, .floor)
            ev.insert(.door)
        case .box:
            let bx = nx + dx, by = ny + dy
            guard !slimeAt(bx, by) else { return .bump }
            switch tile(bx, by) {
            case .floor: set(bx, by, .box)
            case .water: set(bx, by, .floor); ev.insert(.splash)
            default: return .bump
            }
            set(nx, ny, .floor)
            ev.insert(.push)
        default:
            break
        }
        let ox = px, oy = py
        px = nx; py = ny
        moves += 1
        ev.insert(.moved)

        switch tile(px, py) {
        case .coin: set(px, py, .floor); coinsLeft -= 1; ev.insert(.coin)
        case .key: set(px, py, .floor); keys += 1; ev.insert(.key)
        case .spike: dead = true; return ev.union(.died)
        case .goal:
            if coinsLeft == 0 { won = true; return ev.union(.won) }
            ev.insert(.locked)
        default: break
        }
        if slimeAt(px, py) { dead = true; return ev.union(.died) }

        for i in slimes.indices {
            var s = slimes[i]
            let was = (s.x, s.y)
            for attempt in 0..<2 {
                let tx = s.x + s.dx, ty = s.y + s.dy
                let free: Bool
                switch tile(tx, ty) {
                case .floor, .coin, .key, .goal: free = !slimes.enumerated().contains { $0.offset != i && $0.element.x == tx && $0.element.y == ty }
                default: free = false
                }
                if free { s.x = tx; s.y = ty; break }
                s.dx = -s.dx; s.dy = -s.dy
                if attempt == 1 { break }
            }
            slimes[i] = s
            let hit = (s.x == px && s.y == py) || (was.0 == px && was.1 == py && s.x == ox && s.y == oy)
            if hit { dead = true; ev.insert(.died) }
        }
        return ev
    }

    /// Breadth-first search for the fewest moves that win, or nil.
    static func solve(_ level: QuestLevel, limit: Int = 400_000) -> Int? {
        let first = QuestPlay(level)
        var seen: Set<QuestPlay> = [first.key]
        var frontier = [first]
        while !frontier.isEmpty && seen.count < limit {
            var next: [QuestPlay] = []
            for s in frontier {
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                    var t = s
                    let ev = t.move(dx, dy)
                    if t.won { return t.moves }
                    guard ev.contains(.moved), !t.dead else { continue }
                    if seen.insert(t.key).inserted { next.append(t) }
                }
            }
            frontier = next
        }
        return nil
    }

    /// The state without the move counter, so revisits are recognised.
    private var key: QuestPlay { var k = self; k.moves = 0; return k }
}
