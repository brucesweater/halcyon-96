import SwiftUI

/// How a Pixel Pet looks: one of six bodies, a colour, eyes, a hat, a pattern and blush.
struct PetDesign: Codable, Equatable {
    var body = 0
    var color = 0
    var eyes = 1
    var hat = 0
    var pattern = 0
    var blush = true
    var name = "Kiki"
}

extension PetDesign {
    /// Every part wrapped into range, so a design from a hand-edited or damaged file
    /// (or an older version) can never index past the art.
    var safe: PetDesign {
        var d = self
        d.body = PetArt.wrap(body, PetArt.bodies.count)
        d.color = PetArt.wrap(color, PetArt.colors.count)
        d.eyes = PetArt.wrap(eyes, PetArt.eyes.count)
        d.hat = PetArt.wrap(hat, PetArt.hats.count)
        d.pattern = PetArt.wrap(pattern, PetArt.patterns.count)
        d.name = String(name.prefix(12)).trimmingCharacters(in: .whitespaces)
        return d
    }
}

enum PetMood { case normal, blink, happy, eat, sleep, sad }

enum PetArt {
    struct Body {
        let name: String
        let rows: [String]
        let eyeY: Int, eyeL: Int, eyeR: Int, mouthY: Int, top: Int
        var beak = false
    }

    /// 16×16 bodies. k outline, B body colour, S shade, P pink, o orange.
    static let bodies: [Body] = [
        Body(name: "Blob", rows: [
            "................",
            "................",
            ".....kkkkkk.....",
            "...kkBBBBBBkk...",
            "..kBBBBBBBBBBk..",
            ".kBBBBBBBBBBBBk.",
            ".kBBBBBBBBBBBBk.",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kSBBBBBBBBBBBBSk",
            "kSSBBBBBBBBBBSSk",
            ".kSSSBBBBBBSSSk.",
            "..kkSSSSSSSSkk..",
            "....kkkkkkkk....",
        ], eyeY: 7, eyeL: 4, eyeR: 10, mouthY: 10, top: 2),
        Body(name: "Cat", rows: [
            "................",
            ".kk..........kk.",
            ".kBk........kBk.",
            ".kPBk......kBPk.",
            ".kPBBkkkkkkBBPk.",
            ".kBBBBBBBBBBBBk.",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            ".kBBBBBBBBBBBBk.",
            ".kSBBBBBBBBBBSk.",
            "..kSSBBBBBBSSk..",
            "...kkSSSSSSkk...",
            ".....kkkkkk.....",
        ], eyeY: 7, eyeL: 4, eyeR: 10, mouthY: 10, top: 1),
        Body(name: "Bunny", rows: [
            "...kk......kk...",
            "..kBPk....kPBk..",
            "..kBPk....kPBk..",
            "..kBPk....kPBk..",
            "..kBBkkkkkkBBk..",
            ".kBBBBBBBBBBBBk.",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            ".kBBBBBBBBBBBBk.",
            ".kSBBBBBBBBBBSk.",
            "..kSSBBBBBBSSk..",
            "...kkSSSSSSkk...",
            ".....kkkkkk.....",
        ], eyeY: 7, eyeL: 4, eyeR: 10, mouthY: 10, top: 4),
        Body(name: "Chick", rows: [
            ".......kk.......",
            "......kBBk......",
            ".....kkBBkk.....",
            "...kkBBBBBBkk...",
            "..kBBBBBBBBBBk..",
            ".kBBBBBBBBBBBBk.",
            ".kBBBBBBBBBBBBk.",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kSBBBBBBBBBBBBSk",
            "kSSBBBBBBBBBBSSk",
            "kSSBBBBBBBBBBSSk",
            ".kSBBBBBBBBBBSk.",
            "..kkBBBBBBBBkk..",
            "....kkkkkkkk....",
            ".....oo..oo.....",
        ], eyeY: 6, eyeL: 4, eyeR: 10, mouthY: 9, top: 2, beak: true),
        Body(name: "Dino", rows: [
            "......k..k......",
            ".....kSkkSk.....",
            "....kSSkkSSk....",
            "...kkBBBBBBkk...",
            "..kBBBBBBBBBBk..",
            ".kBBBBBBBBBBBBk.",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            ".kBBBBBBBBBBBBk.",
            "kBkBBBBBBBBBBkBk",
            ".k.kSSBBBBSSk.k.",
            "...kkSSSSSSkk...",
            "...kk.kkkk.kk...",
        ], eyeY: 6, eyeL: 4, eyeR: 10, mouthY: 9, top: 3),
        Body(name: "Ghost", rows: [
            "................",
            ".....kkkkkk.....",
            "...kkBBBBBBkk...",
            "..kBBBBBBBBBBk..",
            ".kBBBBBBBBBBBBk.",
            ".kBBBBBBBBBBBBk.",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kBBBBBBBBBBBBBBk",
            "kSBBSBBBBBBSBBSk",
            "kSSkSSBkkBSSkSSk",
            ".kk.kkk..kkk.kk.",
        ], eyeY: 6, eyeL: 4, eyeR: 10, mouthY: 9, top: 1),
    ]

    static let colors: [(name: String, body: UInt32, shade: UInt32)] = [
        ("Mint", 0x8FE3C0, 0x4FB08E), ("Pink", 0xF7A8C8, 0xD7709E), ("Sky", 0x9CC8F2, 0x5A8FD0),
        ("Lemon", 0xF6E27A, 0xD1B23E), ("Lilac", 0xC3A6F0, 0x8D6CC8), ("Peach", 0xF7BE8C, 0xD98C55),
        ("Snow", 0xFFFFFF, 0xC9CBC4), ("Teal", 0x4FC3C9, 0x0E7C86), ("Cocoa", 0xB07A52, 0x7A4E30), ("Night", 0x7C80A2, 0x50536E),
    ]

    static let eyes: [(name: String, rows: [String])] = [
        ("Dot", ["kk", "kk"]),
        ("Shiny", ["kw", "kk", "kk"]),
        ("Smile", [".k.", "k.k"]),
        ("Bean", ["k", "k"]),
    ]

    /// Hats sit on top of the head; `side` ones sit to the right like a hair clip.
    static let hats: [(name: String, rows: [String], side: Bool)] = [
        ("None", [], false),
        ("Bow", ["rr.rr", "rrkrr", "rr.rr"], true),
        ("Party Hat", ["..yy..", "..rr..", ".ryyr.", ".rrrr.", "ryyyyr"], false),
        ("Crown", ["y.yy.y", "yyyyyy", "yryyry"], false),
        ("Flower", [".P.", "PyP", ".P."], true),
        ("Sprout", ["GG..GG", ".GGGG.", "..nn.."], false),
        // Gifts from Halcyon Mail; they appear in the designer once received (Prefs.hats).
        ("Headphones", ["...kkkkkkkk...", "..kddddddddk..", ".kd........dk.", "krrk......krrk", "krrk......krrk"], false),
        ("Kingfisher", ["..tttk..", ".tTtwkoo", "ttttttk.", ".OOOOk.."], false),
        ("Pumpkin", ["....Gn....", "..oooooo..", ".ooOooOoo.", ".okoookoo.", "..oooooo.."], false),
        ("Beanie", ["....ww....", "...wwww...", "..rrrrrr..", ".rrrrrrrr.", ".wwwwwwww."], false),
        ("Grad Cap", ["kkkkkkkkkkkk", ".kkkkkkkkkky", "...kkkkkk..y", "...kkkkkk..y"], false),
        ("Floppy", [".bbbbbbbb.", ".bwwwwwwb.", ".bwwwwwwb.", ".bbbggbbb.", ".bbbggbbb."], false),
        ("Star", ["..y..", "yyyyy", ".yyy.", "y...y"], true),
        // From the Halcyon Store (and Echo, pet trips and mystery files).
        ("Top Hat", ["..kkkk..", "..kkkk..", "..kkkk..", "..krrk..", "kkkkkkkk"], false),
        ("Wizard Hat", ["....b...", "...bby..", "...bbb..", "..bybbb.", "..bbbbb.", "bbbbbybb"], false),
        ("Cowboy Hat", ["...nnnn...", "..nnnnnn..", "..nOOOOn..", "nnnnnnnnnn", ".nn....nn."], false),
        ("Halo", [".yyyyyy.", "y......y", ".yyyyyy.", "........"], false),
        ("Propeller", ["rrr.Gk.bbb", "....kk....", "..rrGGbb..", ".rrrGGbbb.", ".kkkkkkkk."], false),
        ("Antenna", ["..T...T..", "...k.k...", "....k....", "...ddd...", "..ddddd.."], false),
        ("Bucket Hat", ["..LLLLL..", ".LLGLGLL.", ".LLLLLLL.", "LLLLLLLLL"], false),
        ("Clover", [".GG.GG.", "GLGGLGG", ".GGGGG.", "GLGGLGG", ".GG.GG.", "...n..."], true),
    ]

    /// Hat numbers for the gifts above.
    enum Hat {
        static let party = 2, bow = 1
        static let headphones = 6, kingfisher = 7, pumpkin = 8, beanie = 9, gradCap = 10, floppy = 11, star = 12
        static let topHat = 13, wizard = 14, cowboy = 15, halo = 16, propeller = 17, antenna = 18, bucket = 19, clover = 20
        static let builtIn = 6
    }

    static let patterns = ["Plain", "Spots", "Stripes", "Belly"]

    private static var cache: [String: [[Character]]] = [:]

    /// i mod n, never negative (Swift's % keeps the sign).
    static func wrap(_ i: Int, _ n: Int) -> Int { ((i % n) + n) % n }

    /// The pet as a 16×20 character grid (4 rows of headroom for hats).
    static func grid(_ d: PetDesign, _ mood: PetMood) -> [[Character]] {
        let key = "\(d.body)-\(d.eyes)-\(d.hat)-\(d.pattern)-\(d.blush)-\(mood)"
        if let g = cache[key] { return g }
        let b = bodies[wrap(d.body, bodies.count)]
        var g = [[Character]](repeating: Array(repeating: ".", count: 16), count: 20)
        for (y, row) in b.rows.enumerated() { for (x, ch) in row.enumerated() { g[y + 4][x] = ch } }

        func put(_ rows: [String], _ x0: Int, _ y0: Int) {
            for (dy, row) in rows.enumerated() {
                for (dx, ch) in row.enumerated() where ch != "." {
                    let x = x0 + dx, y = y0 + dy
                    if x >= 0, y >= 0, x < 16, y < 20 { g[y][x] = ch }
                }
            }
        }

        switch wrap(d.pattern, patterns.count) {
        case 1:
            for (x, y) in [(2, 8), (3, 8), (2, 9), (12, 6), (13, 6), (12, 7), (6, 13), (7, 13), (11, 12), (3, 13)] where g[y + 4][x] == "B" { g[y + 4][x] = "S" }
        case 2:
            for y in 0..<16 where y % 3 == 0 { for x in 0..<16 where (x <= 3 || x >= 12) && g[y + 4][x] == "B" { g[y + 4][x] = "S" } }
            for y in b.top + 1...b.top + 2 { for x in [6, 9] where g[y + 4][x] == "B" { g[y + 4][x] = "S" } }
        case 3:
            for y in 0..<16 { for x in 0..<16 {
                let dx = (Double(x) - 7.5) / 4.6, dy = (Double(y) - 12.2) / 2.8
                if dx * dx + dy * dy < 1, g[y + 4][x] == "B" { g[y + 4][x] = "W" }
            } }
        default: break
        }

        let ey = b.eyeY + 4
        let eye: [String]
        switch mood {
        case .blink, .sleep: eye = ["", "kk"]
        case .happy, .eat: eye = [".k.", "k.k"]
        default: eye = eyes[wrap(d.eyes, eyes.count)].rows
        }
        let w = eye.map(\.count).max() ?? 2
        put(eye, b.eyeL, ey)
        put(eye, b.eyeR - (w - 2), ey)
        if mood == .sad { put(["B", "B"], b.eyeL, ey + 2) }

        let my = b.mouthY + 4
        if d.blush { put(["PP"], b.eyeL - 2, my - 1); put(["PP"], 15 - (b.eyeL - 1), my - 1) }
        let mouth: [String]
        if b.beak {
            mouth = mood == .eat ? ["oooo", "krrk", ".oo."] : ["oooo", ".oo."]
        } else {
            switch mood {
            case .eat: mouth = [".kk.", "krrk", ".kk."]
            case .happy: mouth = ["krrk", ".kk."]
            case .sad: mouth = [".kk.", "k..k"]
            case .sleep: mouth = ["", ".kk."]
            default: mouth = ["k..k", ".kk."]
            }
        }
        put(mouth, 6, my)

        let hat = hats[wrap(d.hat, hats.count)]
        if !hat.rows.isEmpty {
            let top = b.top + 4
            if hat.side {
                put(hat.rows, 10, top - 1)
            } else {
                let hw = hat.rows.map(\.count).max() ?? 0
                put(hat.rows, 8 - hw / 2, max(0, top - hat.rows.count + 1))
            }
        }
        cache[key] = g
        return g
    }

    static func color(_ ch: Character, _ d: PetDesign) -> Color? {
        let c = colors[wrap(d.color, colors.count)]
        switch ch {
        case "B": return Color(hex: c.body)
        case "S": return Color(hex: c.shade)
        case "W": return Color(hex: 0xFFF5E1)
        default: return PixelArt.palette[ch]
        }
    }

    /// Draws the pet into a Canvas context with its top-left at `origin`.
    static func draw(_ d: PetDesign, _ mood: PetMood, in ctx: GraphicsContext, at origin: CGPoint, pixel: CGFloat, flip: Bool = false) {
        let g = grid(d, mood)
        var paths: [Character: Path] = [:]
        for (y, row) in g.enumerated() {
            for (x, ch) in row.enumerated() where ch != "." {
                let px = flip ? 15 - x : x
                paths[ch, default: Path()].addRect(CGRect(x: origin.x + CGFloat(px) * pixel, y: origin.y + CGFloat(y) * pixel,
                                                          width: pixel + 0.01, height: pixel + 0.01))
            }
        }
        for (ch, p) in paths { if let c = color(ch, d) { ctx.fill(p, with: .color(c)) } }
    }

    // Little 8×8 things for the room.
    static let foods: [(name: String, sprite: [String], food: Double, fun: Double, energy: Double, clean: Double)] = [
        ("Apple", ["...nG...", "..kkG...", ".krrrrk.", "krrwrrrk", "krrrrrrk", "krrrrrrk", ".krrrrk.", "..kkkk.."], 18, 2, 0, 0),
        ("Fish", ["........", "...kkk..", "k.kBBBk.", "kkBBkBBk", "kkBBBBBk", "k.kBBBk.", "...kkk..", "........"], 30, 0, 0, 0),
        ("Rice Ball", ["...kk...", "..kwwk..", ".kwwwwk.", ".kwwwwk.", "kwwwwwwk", "kwkkkkwk", "kkkkkkkk", "........"], 25, 2, 0, 0),
        ("Cookie", ["..kkkk..", ".kOOOOk.", "kOnOOnOk", "kOOOOOOk", "kOnOOOnk", "kOOOnOOk", ".kOOOOk.", "..kkkk.."], 10, 8, 0, 0),
        ("Cake", ["...r....", "...k....", "..kkkk..", ".kPPPPk.", "kPPPPPPk", "kwwwwwwk", "kOOOOOOk", "kkkkkkkk"], 15, 15, 0, -8),
        ("Milk", ["..kkkk..", "..kwwk..", ".kwwwwk.", ".kBBBBk.", ".kwwwwk.", ".kwBBwk.", ".kwwwwk.", ".kkkkkk."], 10, 0, 10, 0),
    ]

    static let heart = [".kk.kk.", "krrkrrk", "krrrrrk", ".krrrk.", "..krk..", "...k..."]
    static let ball = ["..kkkk..", ".krrwwk.", "krrrwwwk", "kwwwrrrk", "kwwwrrrk", "krrrwwwk", ".kwwrrk.", "..kkkk.."]
    static let statIcons: [[String]] = [
        foods[0].sprite,
        ["........", ".kk.kk..", "kPPkPPk.", "kPPPPPk.", ".kPPPk..", "..kPk...", "...k....", "........"],
        ["....kk..", "...kyk..", "..kyk...", ".kyyyk..", "..kyk...", ".kyk....", ".kk.....", "........"],
        ["..kkk...", ".kBBBk..", "kBwBBBk.", "kBBBBBk.", "kBBBBBk.", ".kBBBk..", "..kkk.kk", "......kk"],
    ]
    static let egg = [
        "....kkkk....",
        "...kwwwwk...",
        "..kwwwwwwk..",
        "..kwSSwwwk..",
        ".kwwSSwwwwk.",
        ".kwwwwwSSwk.",
        "kwwwwwwSSwwk",
        "kwSSwwwwwwwk",
        "kwSSwwwwwwwk",
        "kwwwwwwSSwwk",
        ".kwwwwwSSwk.",
        ".kwwwwwwwwk.",
        "..kkwwwwkk..",
        "....kkkk....",
    ]
}

/// A pet drawn with crisp pixels.
struct PetSprite: View {
    let design: PetDesign
    var mood = PetMood.normal
    var pixel: CGFloat = 4
    var flip = false

    var body: some View {
        Canvas { ctx, _ in
            PetArt.draw(design, mood, in: ctx, at: .zero, pixel: pixel, flip: flip)
        }
        .frame(width: 16 * pixel, height: 20 * pixel)
    }
}
