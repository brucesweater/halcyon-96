import Foundation

/// The pictures, songs and levels that arrive as mail attachments, drawn in code.
/// Pictures use the 16 Paint colours: 0 white, 1 black, 2 light gray, 3 dark gray, 4 red,
/// 5 orange, 6 yellow, 7 brown, 8 green, 9 light green, 10 teal, 11 light teal, 12 blue,
/// 13 light blue, 14 purple, 15 pink.
struct Pic {
    static let n = PicPalette.size
    var p: [UInt8]

    init(_ fill: UInt8) { p = [UInt8](repeating: fill, count: Self.n * Self.n) }

    mutating func set(_ x: Int, _ y: Int, _ c: UInt8) {
        guard x >= 0, y >= 0, x < Self.n, y < Self.n else { return }
        p[y * Self.n + x] = c
    }

    mutating func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt8) {
        for yy in y..<(y + h) { for xx in x..<(x + w) { set(xx, yy, c) } }
    }

    mutating func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: UInt8) {
        for y in 0..<Self.n {
            for x in 0..<Self.n {
                let dx = (Double(x) + 0.5 - cx) / rx, dy = (Double(y) + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1 { set(x, y, c) }
            }
        }
    }

    /// An ellipse with a 1-pixel black outline.
    mutating func blob(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: UInt8) {
        ellipse(cx, cy, rx + 1, ry + 1, 1)
        ellipse(cx, cy, rx, ry, c)
    }

    /// Stamps a PixelArt sprite (its letters map to Paint colours).
    mutating func sprite(_ rows: [String], _ x0: Int, _ y0: Int, scale: Int = 1) {
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() {
                guard let c = PicPalette.fromSprite[ch] else { continue }
                rect(x0 + x * scale, y0 + y * scale, scale, scale, c)
            }
        }
    }

    /// A small twinkly star: a dot with four arms.
    mutating func star(_ x: Int, _ y: Int, _ c: UInt8, arms: UInt8? = nil) {
        set(x, y, c)
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { set(x + dx, y + dy, arms ?? c) }
    }

    /// Horizontal bands from top to bottom: (colour, height).
    mutating func bands(_ list: [(UInt8, Int)]) {
        var y = 0
        for (c, h) in list { rect(0, y, Self.n, h, c); y += h }
    }

    /// Scattered dots that come out the same every time.
    mutating func sprinkle(_ count: Int, _ colors: [UInt8], seed: UInt64, in area: (x: Int, y: Int, w: Int, h: Int) = (0, 0, 48, 48)) {
        var rng = SeededRNG(seed: seed)
        for _ in 0..<count {
            set(area.x + Int.random(in: 0..<area.w, using: &rng), area.y + Int.random(in: 0..<area.h, using: &rng),
                colors[Int.random(in: 0..<colors.count, using: &rng)])
        }
    }
}

enum LetterArt {
    // MARK: pictures

    static func sunset() -> [UInt8] {
        var q = Pic(12)
        q.bands([(14, 8), (15, 7), (5, 7), (6, 6)])
        q.ellipse(24, 28, 10, 10, 6)
        q.ellipse(24, 28, 7, 7, 0)
        q.rect(0, 28, 48, 20, 12)
        for (i, w) in [16, 12, 9, 6, 4].enumerated() { q.rect(24 - w / 2, 30 + i * 3, w, 1, i % 2 == 0 ? 6 : 5) }
        for y in stride(from: 31, to: 48, by: 4) { q.rect((y * 7) % 30, y, 6, 1, 13) }
        for (x, y) in [(8, 6), (14, 9), (36, 5)] { q.set(x - 1, y - 1, 1); q.set(x, y, 1); q.set(x + 1, y - 1, 1) }
        return q.p
    }

    /// Wren's hamster. His left ear is a bit big.
    static func floppy() -> [UInt8] {
        var q = Pic(13)
        q.rect(0, 36, 48, 12, 7)
        q.sprinkle(40, [6, 5], seed: 4, in: (0, 37, 48, 11))
        q.rect(34, 6, 10, 8, 0); q.rect(35, 7, 8, 6, 11); q.rect(38, 6, 1, 8, 0); q.rect(34, 9, 10, 1, 0)
        q.blob(15, 19, 4.5, 4.5, 5); q.ellipse(15, 19, 2.2, 2.2, 15)
        q.blob(33, 20, 3, 3, 5); q.ellipse(33, 20, 1.4, 1.4, 15)
        q.blob(24, 30, 13, 10, 5)
        q.ellipse(24, 34, 8, 5, 0)
        q.rect(18, 26, 2, 2, 1); q.set(18, 26, 0)
        q.rect(29, 26, 2, 2, 1); q.set(29, 26, 0)
        q.rect(23, 29, 3, 1, 15); q.set(24, 30, 1)
        q.rect(14, 30, 2, 1, 15); q.rect(33, 30, 2, 1, 15)
        for (x, y) in [(10, 28), (9, 30), (38, 28), (39, 30)] { q.set(x, y, 3) }
        q.rect(17, 39, 3, 2, 15); q.rect(28, 39, 3, 2, 15)
        return q.p
    }

    /// Wren's night sky. The yellow stars draw the first number of the code: 4.
    static func sky() -> [UInt8] {
        var q = Pic(1)
        q.bands([(1, 14), (14, 0), (12, 34)])
        q.rect(0, 14, 48, 10, 14)
        q.sprinkle(28, [0, 2, 13], seed: 99, in: (0, 0, 48, 34))
        q.ellipse(40, 8, 4, 4, 0); q.ellipse(41.5, 7, 3.2, 3.2, 1)
        let four = [(0, 0), (0, 1), (0, 2), (1, 2), (2, 2), (3, 2), (2, 0), (2, 1), (2, 3), (2, 4)]
        for (cx, cy) in four { q.star(10 + cx * 5, 6 + cy * 5, 0, arms: 6) }
        q.rect(0, 36, 48, 12, 1)
        q.rect(4, 32, 14, 6, 1); q.rect(26, 30, 16, 8, 1)
        for i in 0..<8 { q.rect(3 + i, 31 - i / 2, 16 - i * 2, 1, 1) }
        q.rect(9, 40, 4, 4, 6); q.rect(31, 39, 3, 3, 6); q.rect(36, 39, 3, 3, 3)
        return q.p
    }

    /// Repeats seamlessly as a wallpaper.
    static func waves() -> [UInt8] {
        var q = Pic(13)
        for row in 0..<4 {
            let base = row * 12 + 6
            for x in 0..<48 {
                let y = base + Int((3 * sin(Double(x) / 48 * 4 * .pi)).rounded())
                q.set(x, y, 0); q.set(x, y + 1, 12); q.set(x, y + 2, 12); q.set(x, y + 3, 11)
            }
        }
        return q.p
    }

    /// Tiles in Halcyon colours; repeats as a wallpaper.
    static func tiles() -> [UInt8] {
        var q = Pic(2)
        for y in 0..<48 {
            for x in 0..<48 {
                let a = (x + y) % 24, b = (x - y + 48) % 24
                if a == 0 || b == 0 { q.set(x, y, 3) } else if (x / 12 + y / 12) % 2 == 0 && a < 12 && b < 12 { q.set(x, y, 10) }
            }
        }
        for (x, y) in [(12, 12), (36, 36), (12, 36), (36, 12)] { q.rect(x - 1, y - 1, 2, 2, 5) }
        return q.p
    }

    static func stars() -> [UInt8] {
        var q = Pic(1)
        q.sprinkle(36, [0, 2, 13, 6], seed: 2000)
        q.blob(32, 30, 6, 6, 14); q.rect(24, 30, 17, 1, 15); q.ellipse(30, 28, 2, 1.5, 15)
        q.star(10, 12, 0, arms: 13); q.star(40, 8, 6, arms: 6); q.star(8, 38, 0, arms: 2)
        return q.p
    }

    /// The kingfisher Wren drew for the Halcyon start button, painted big.
    static func wrenBird() -> [UInt8] {
        var q = Pic(13)
        q.ellipse(38, 9, 5, 5, 6)
        q.rect(0, 34, 48, 14, 12)
        for y in stride(from: 36, to: 48, by: 3) { q.rect((y * 5) % 28, y, 9, 1, 11) }
        for i in 0..<30 { q.rect(i + 2, 30 - i / 3, 3, 2, 7) }
        q.sprite(PixelArt.kingfisher, 12, 4, scale: 2)
        return q.p
    }

    static func spooky() -> [UInt8] {
        var q = Pic(14)
        q.rect(0, 36, 48, 12, 1)
        q.ellipse(34, 12, 7, 7, 6)
        q.set(31, 10, 5); q.set(36, 14, 5); q.set(37, 9, 5)
        q.blob(16, 38, 9, 7, 5)
        q.rect(15, 29, 2, 3, 8)
        q.rect(11, 35, 3, 2, 1); q.rect(19, 35, 3, 2, 1); q.rect(12, 40, 9, 1, 1)
        for (x, y) in [(28, 22), (38, 26)] { q.rect(x - 3, y, 7, 1, 1); q.set(x - 4, y - 1, 1); q.set(x + 4, y - 1, 1); q.set(x, y + 1, 1) }
        q.sprinkle(10, [0], seed: 31, in: (0, 0, 48, 20))
        return q.p
    }

    static func snowman() -> [UInt8] {
        var q = Pic(12)
        q.rect(0, 36, 48, 12, 0)
        q.sprinkle(40, [0, 13], seed: 1225, in: (0, 0, 48, 36))
        q.blob(24, 36, 9, 8, 0)
        q.blob(24, 22, 6.5, 6, 0)
        q.rect(18, 13, 12, 2, 1); q.rect(20, 7, 8, 6, 1); q.rect(20, 11, 8, 1, 4)
        q.rect(21, 20, 2, 2, 1); q.rect(26, 20, 2, 2, 1)
        q.rect(24, 23, 4, 1, 5)
        q.rect(17, 27, 14, 2, 4); q.rect(28, 29, 2, 4, 4)
        for y in [33, 37, 41] { q.rect(23, y, 2, 2, 1) }
        return q.p
    }

    static func lanterns() -> [UInt8] {
        var q = Pic(1)
        q.sprinkle(14, [6, 5], seed: 88, in: (0, 0, 48, 48))
        for (x, top) in [(12, 4), (34, 10)] {
            q.rect(x, 0, 1, top + 2, 6)
            q.rect(x - 3, top + 2, 7, 2, 6)
            q.blob(Double(x) + 0.5, Double(top + 12), 8, 8, 4)
            for k in [-4, 0, 4] { q.rect(x + k, top + 6, 1, 12, 5) }
            q.rect(x - 3, top + 20, 7, 2, 6)
            for k in 0..<5 { q.rect(x - 2 + k, top + 22, 1, 5 + k % 2, 6) }
        }
        return q.p
    }

    static func fireworks() -> [UInt8] {
        var q = Pic(1)
        for (cx, cy, c) in [(14, 14, UInt8(6)), (34, 10, 15), (28, 30, 11)] {
            for a in 0..<12 {
                let ang = Double(a) / 12 * 2 * .pi
                for r in stride(from: 3.0, through: 9.0, by: 2.0) {
                    q.set(cx + Int((cos(ang) * r).rounded()), cy + Int((sin(ang) * r).rounded()), r > 7 ? 0 : c)
                }
            }
            q.set(cx, cy, 0)
        }
        q.rect(0, 42, 48, 6, 3)
        for x in stride(from: 2, to: 48, by: 7) { q.rect(x, 38 + x % 3, 4, 6, 3); q.set(x + 1, 40 + x % 3, 6) }
        return q.p
    }

    static func cake() -> [UInt8] {
        var q = Pic(15)
        q.sprinkle(30, [6, 4, 12, 8, 0], seed: 1, in: (0, 0, 48, 20))
        q.rect(0, 40, 48, 8, 7)
        q.rect(8, 26, 32, 14, 0); q.rect(8, 26, 32, 3, 15); q.rect(8, 33, 32, 2, 4)
        q.rect(7, 25, 34, 1, 1); q.rect(7, 25, 1, 15, 1); q.rect(40, 25, 1, 15, 1)
        for x in [14, 20, 26, 32] { q.rect(x, 18, 2, 7, x % 12 == 2 ? 13 : 9); q.set(x, 16, 6); q.set(x + 1, 16, 5); q.set(x, 17, 6) }
        return q.p
    }

    /// A different repeating wallpaper for every postcard day.
    static func pattern(_ seed: Int) -> [UInt8] {
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: seed) &* 2_654_435_761)
        let schemes: [[UInt8]] = [[13, 12, 0], [2, 10, 5], [15, 14, 0], [9, 8, 6], [11, 10, 1], [6, 5, 4], [3, 2, 11], [0, 13, 12], [1, 14, 15]]
        let c = schemes[Int.random(in: 0..<schemes.count, using: &rng)]
        let motif = Int.random(in: 0..<5, using: &rng)
        let size = [8, 12, 16, 24][Int.random(in: 0..<4, using: &rng)]   // divides 48, so it tiles
        var q = Pic(c[0])
        for y in 0..<48 {
            for x in 0..<48 {
                let u = x % size, v = y % size, h = size / 2
                switch motif {
                case 0: if u < h { q.set(x, y, c[1]) }; if u == h { q.set(x, y, c[2]) }
                case 1: if (x / size + y / size) % 2 == 0 { q.set(x, y, v < 2 ? c[2] : c[1]) }
                case 2:
                    let d = (u - h) * (u - h) + (v - h) * (v - h)
                    if d < size * size / 9 { q.set(x, y, c[1]) }
                    if d < size * size / 40 { q.set(x, y, c[2]) }
                case 3:
                    if abs(u - h) + abs(v - h) < h { q.set(x, y, c[1]) }
                    if abs(u - h) + abs(v - h) == h - 1 { q.set(x, y, c[2]) }
                default:
                    if (u + v) % size < 3 { q.set(x, y, c[1]) } else if (u + v) % size == 3 { q.set(x, y, c[2]) }
                }
            }
        }
        return q.p
    }

    // MARK: tunes

    private static func tune(bpm: Int, voice: Int, notes: [(Int, Int)], bd: [Int] = [], sn: [Int] = [], hh: [Int] = []) -> Tune {
        var t = Tune()
        t.bpm = bpm
        t.voice = voice
        for (step, row) in notes { t[row, step] = true }
        for s in bd { t[8, s] = true }
        for s in sn { t[9, s] = true }
        for s in hh { t[10, s] = true }
        return t
    }

    static func morning() -> Tune {
        tune(bpm: 96, voice: 0, notes: [(0, 7), (2, 5), (4, 4), (6, 2), (8, 3), (10, 1), (12, 0), (14, 2)],
             bd: [0, 8], hh: [4, 12])
    }

    /// Wren's song. The big drum plays exactly 7 times: the second number of the code.
    static func rain() -> Tune {
        tune(bpm: 88, voice: 2, notes: [(0, 2), (2, 3), (4, 4), (6, 3), (8, 5), (10, 4), (12, 6), (14, 7)],
             bd: [0, 3, 6, 8, 10, 12, 14], sn: [4, 12], hh: [1, 3, 5, 7, 9, 11, 13, 15])
    }

    static func disco() -> Tune {
        tune(bpm: 124, voice: 1, notes: [(0, 4), (1, 4), (3, 2), (4, 4), (6, 1), (7, 2), (8, 4), (10, 5), (11, 4), (12, 2), (14, 0), (15, 1)],
             bd: [0, 4, 8, 12], sn: [4, 12], hh: [2, 6, 10, 14])
    }

    static func newYear() -> Tune {
        tune(bpm: 120, voice: 1, notes: [(0, 7), (1, 7), (2, 7), (3, 4), (6, 5), (7, 4), (8, 2), (12, 0)],
             bd: [0, 3, 6, 8, 12], sn: [4, 12], hh: [0, 2, 4, 6, 8, 10, 12, 14])
    }

    static func birthday() -> Tune {
        tune(bpm: 108, voice: 0, notes: [(0, 4), (1, 4), (2, 3), (4, 4), (6, 2), (8, 3), (10, 4), (11, 4), (12, 3), (14, 1)],
             bd: [0, 8], sn: [4, 12], hh: [2, 6, 10, 14])
    }

    // MARK: Quest Maker levels (in QuestModel.swift, so Tools/test-quest.sh can solve them)

    static var wrenLevel: QuestLevel { QuestLevel.mail[0].level }
    static var vaultLevel: QuestLevel { QuestLevel.mail[1].level }
}
