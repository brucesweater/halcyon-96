import SwiftUI

/// Hand-drawn 16×16 icons. One character per pixel; see `PixelArt.palette`.
/// Tools/icon-sheet.py renders every sprite in this file to a contact sheet.
enum PixelArt {
    static let palette: [Character: Color] = [
        "k": Color(hex: 0x141414), "w": Color(hex: 0xFFFFFF), "g": Color(hex: 0xC6C6BE),
        "d": Color(hex: 0x6E706C), "t": Color(hex: 0x0E7C86), "T": Color(hex: 0x4FC3C9),
        "o": Color(hex: 0xE8822C), "O": Color(hex: 0xF6B26B), "y": Color(hex: 0xF2CF4A),
        "Y": Color(hex: 0xFFF2A8), "r": Color(hex: 0xC8402E), "b": Color(hex: 0x2E5BB8),
        "B": Color(hex: 0x9CC2F2), "n": Color(hex: 0x8A5A2B), "G": Color(hex: 0x3E9A48),
        "L": Color(hex: 0xA6DC70), "p": Color(hex: 0x7A4AA8), "P": Color(hex: 0xF2A6BE),
        "s": Color(hex: 0x9A9C96),
    ]

    // MARK: sprites

    static let kingfisher = [
        "................",
        "......tttt......",
        ".....tTTTTt.....",
        "....tTTTTTTt....",
        "...tTTkwTTTtt...",
        "kkkkkwwwTTTTtt..",
        "...ooowwttTTTtt.",
        "....oooottttTTt.",
        "....oooooottttTt",
        ".....oooooottttt",
        "......ooooottttT",
        ".......oooottt.t",
        "........kk.kt...",
        "..nnnnnnnnnnnnn.",
        "......nnn....nn.",
        "................",
    ]

    static let notepad = [
        "................",
        "...k..k..k..k...",
        "..kwkkwkkwkkwk..",
        "..kYYYYYYYYYYk..",
        "..kYrYYYYYYYYk..",
        "..kYrBBBBBBBYk..",
        "..kYrYYYYYYYYk..",
        "..kYrBBBBBBYYk..",
        "..kYrYYYYYYYYk..",
        "..kYrBBBBBBBYk..",
        "..kYrYYYYYYYYk..",
        "..kYrBBBBYYYYk..",
        "..kYrYYYYYYYYkd.",
        "..kkkkkkkkkkkkd.",
        "...ddddddddddd..",
        "................",
    ]

    static let paint = [
        "................",
        ".kkkkkkkkkkkk...",
        ".kwwwwwwwwwwk...",
        ".kwBBBBBBByyk...",
        ".kwBBBBBByyyk...",
        ".kwBBBBBBBBBk...",
        ".kwBBLLBBBBBk.kk",
        ".kwBLLLLBBBBkknk",
        ".kwLLLLLLLBkknk.",
        ".kwGGGGGGGkknk..",
        ".kwGGGGGGkknk...",
        ".kkkkkkkkkrrk...",
        ".........krrk...",
        "........krrk....",
        "........kkk.....",
        "................",
    ]

    static let calculator = [
        "................",
        "..kkkkkkkkkkkk..",
        "..kggggggggggkd.",
        "..kgkkkkkkkkgkd.",
        "..kgkLLLLLkLgkd.",
        "..kgkkkkkkkkgkd.",
        "..kggggggggggkd.",
        "..kgwwgwwgoogkd.",
        "..kgddgddgddgkd.",
        "..kggggggggggkd.",
        "..kgwwgwwgoogkd.",
        "..kgddgddgddgkd.",
        "..kggggggggggkd.",
        "..kgwwgwwgrrgkd.",
        "..kkkkkkkkkkkkd.",
        "...ddddddddddd..",
    ]

    static let defrag = [
        "................",
        ".kkkkkkkkkkkkk..",
        ".kbbkbbkrrkggkd.",
        ".kbbkbbkrrkggkd.",
        ".kkkkkkkkkkkkkd.",
        ".kbbkyykggkrrkd.",
        ".kbbkyykggkrrkd.",
        ".kkkkkkkkkkkkkd.",
        ".kyykyykGGkbbkd.",
        ".kyykyykGGkbbkd.",
        ".kkkkkkkkkkkkkd.",
        ".kGGkrrkyykGGkd.",
        ".kGGkrrkyykGGkd.",
        ".kkkkkkkkkkkkkd.",
        "..ddddddddddddd.",
        "................",
    ]

    static let bug = [
        "................",
        "....k......k....",
        ".....k....k.....",
        "......kkkk......",
        ".....kwkkwk.....",
        "...kkkkkkkkkk...",
        "..k.krrrkrrk.k..",
        "....krkrkrkrk...",
        "..kkkrrrkrrrkk..",
        "....krrkkkrrk...",
        "..k.krrrkrkrk.k.",
        "...k.krrkrrk.k..",
        "......kkkkk.....",
        "................",
        "................",
        "................",
    ]

    static let modem = [
        "................",
        "....kkkkkkkk....",
        "...kddddddddk...",
        "..kdkkkkkkkkdk..",
        "..kkk......kkk..",
        "..kk........kk..",
        "................",
        ".kkkkkkkkkkkkkk.",
        ".kggggggggggggkd",
        ".kgLgLgogrgggskd",
        ".kggggggggggggkd",
        ".kssssssssssssd.",
        ".kkkkkkkkkkkkkkd",
        "..kk.......kk...",
        "................",
        "................",
    ]

    static let computer = [
        "................",
        "..kkkkkkkkkkkk..",
        "..kggggggggggkd.",
        "..kgkkkkkkkkgkd.",
        "..kgkttttTTkgkd.",
        "..kgktttttTkgkd.",
        "..kgkttttttkgkd.",
        "..kgkkkkkkkkgkd.",
        "..kggggggggogkd.",
        "..kkkkkkkkkkkkd.",
        ".....kddddk.....",
        ".kkkkkkkkkkkkkk.",
        ".kggggggggggggkd",
        ".kgkkkkkggggLgkd",
        ".kkkkkkkkkkkkkkd",
        "................",
    ]

    static let trash = [
        "................",
        "......kkkk......",
        "..kkkkkddkkkkk..",
        "..kggggggggggk..",
        "..kkkkkkkkkkkk..",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "....kkkkkkkk....",
        "................",
        "................",
    ]

    static let trashFull = [
        "....kkk.........",
        "...kwwwk..kkk...",
        "..kwwkwwkkYYYk..",
        "..kkkkkkkkkkkkk.",
        "..kggggggggggk..",
        "..kkkkkkkkkkkk..",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "...kgwgdgwgdk...",
        "....kkkkkkkk....",
        "................",
        "................",
    ]

    static let control = [
        "................",
        ".kkkkkkkkkkkkkk.",
        ".kggggggggggggkd",
        ".kgddddkkdddddkd",
        ".kgddddoOddddgkd",
        ".kgggggkkggggggd",
        ".kgddddddkkdddkd",
        ".kgdddddddoOddkd",
        ".kgggggggggkkggd",
        ".kgddkkddddddgkd",
        ".kgddoOdddddddkd",
        ".kgggkkggggggggd",
        ".kggggggggggggkd",
        ".kkkkkkkkkkkkkkd",
        "..dddddddddddddd",
        "................",
    ]

    static let about = [
        "................",
        ".....kkkkkk.....",
        "...kkbbbbbbkk...",
        "..kbbbbbbbbbbk..",
        "..kbbbbwwbbbbk..",
        ".kbbbbbwwbbbbbk.",
        ".kbbbbbbbbbbbbk.",
        ".kbbbbwwwbbbbbk.",
        ".kbbbbbwwbbbbbk.",
        ".kbbbbbwwbbbbbk.",
        "..kbbbbwwbbbbk..",
        "..kbbbwwwwbbbk..",
        "...kkbbbbbbkk...",
        ".....kkkkkk.....",
        "................",
        "................",
    ]

    static let textFile = [
        "................",
        "..kkkkkkkkk.....",
        "..kwwwwwwwkk....",
        "..kwkkkkwwkwk...",
        "..kwwwwwwwkkkk..",
        "..kwkkkkkkkwwk..",
        "..kwwwwwwwwwwk..",
        "..kwkkkkkkkwwk..",
        "..kwwwwwwwwwwk..",
        "..kwkkkkkkwwwk..",
        "..kwwwwwwwwwwk..",
        "..kwkkkkkkkkwk..",
        "..kwwwwwwwwwwk..",
        "..kkkkkkkkkkkk..",
        "................",
        "................",
    ]

    static let pictureFile = [
        "................",
        "..kkkkkkkkk.....",
        "..kwwwwwwwkk....",
        "..kwBBBByykwk...",
        "..kwBBBBBykkkk..",
        "..kwBBBBBBBBwk..",
        "..kwBBLBBBBBwk..",
        "..kwBLLLBBBBwk..",
        "..kwLLLLLBLBwk..",
        "..kwGGGGLLLLwk..",
        "..kwGGGGGGGGwk..",
        "..kwwwwwwwwwwk..",
        "..kwwwwwwwwwwk..",
        "..kkkkkkkkkkkk..",
        "................",
        "................",
    ]

    static let speaker = [
        "................",
        "................",
        "......k.........",
        ".....kk...k.....",
        "....kgk....k....",
        ".kkkggk..k..k...",
        ".kgggdk...k.k...",
        ".kgggdk...k.k...",
        ".kkkddk..k..k...",
        "....kdk....k....",
        ".....kk...k.....",
        "......k.........",
        "................",
        "................",
        "................",
        "................",
    ]

    static let speakerOff = [
        "................",
        "................",
        "......k.........",
        ".....kk.........",
        "....kgk.........",
        ".kkkggk.r...r...",
        ".kgggdk..r.r....",
        ".kgggdk...r.....",
        ".kkkddk..r.r....",
        "....kdk.r...r...",
        ".....kk.........",
        "......k.........",
        "................",
        "................",
        "................",
        "................",
    ]

    static let warning = [
        "................",
        ".......kk.......",
        "......kyyk......",
        "......kyyk......",
        ".....kyyyyk.....",
        ".....kykkyk.....",
        "....kyykkyyk....",
        "....kyykkyyk....",
        "...kyyykkyyyk...",
        "...kyyykkyyyk...",
        "..kyyyyyyyyyyk..",
        "..kyyyykkyyyyk..",
        ".kyyyyykkyyyyyk.",
        ".kkkkkkkkkkkkkk.",
        "................",
        "................",
    ]

    static let shutdown = [
        "................",
        ".......kk.......",
        "...kk..kk..kk...",
        "..kk...kk...kk..",
        ".kk....kk....kk.",
        ".kk....kk....kk.",
        "kk.....kk.....kk",
        "kk............kk",
        "kk............kk",
        ".kk..........kk.",
        ".kk..........kk.",
        "..kk........kk..",
        "...kkk....kkk...",
        ".....kkkkkk.....",
        "................",
        "................",
    ]

    static let joystick = [
        "................",
        "......kkkk......",
        ".....kOrrrk.....",
        ".....krrrrk.....",
        "......kkkk......",
        ".......kk.......",
        ".......kk.......",
        ".......kk.......",
        "..kkkkkkkkkkkk..",
        ".kggggggggggggk.",
        ".kgrrggggggyygkd",
        ".kgrrggggggyygkd",
        ".kggggggggggggkd",
        ".kkkkkkkkkkkkkkd",
        "..dddddddddddddd",
        "................",
    ]

    static let notes = [
        "................",
        ".....kkkkkkkkk..",
        ".....kkkkkkkkk..",
        ".....k.......k..",
        ".....k.......k..",
        ".....k.......k..",
        ".....k.......k..",
        ".....k.......k..",
        "...kkk.....kkk..",
        "..kTTtk...kTTtk.",
        ".ktTttk..ktTttk.",
        ".kttttk..kttttk.",
        "..kkkk....kkkk..",
        "................",
        "..oooooooooooo..",
        "................",
    ]

    static let iconStudio = [
        "kkkkkkkkkk......",
        "krrkyykGGk......",
        "krrkyykGGk......",
        "kkkkkkkkkk......",
        "kbbkwwkook......",
        "kbbkwwkook...kk.",
        "kkkkkkkkkk..kOOk",
        "kppkTTkddk.kyyk.",
        "kppkTTkddkkyyk..",
        "kkkkkkkkkkyyk...",
        "........kyyk....",
        ".......kyyk.....",
        "......kwyk......",
        "......kwk.......",
        "......kk........",
        "................",
    ]

    static let levelFile = [
        "................",
        "..kkkkkkkkk.....",
        "..kwwwwwwwkk....",
        "..kwssssswkwk...",
        "..kwswwwswkkkk..",
        "..kwswywswwwwk..",
        "..kwswwwsssswk..",
        "..kwsswwwwwswk..",
        "..kwwswrwwwswk..",
        "..kwwswwwwwswk..",
        "..kwwsssssssswk.",
        "..kwwwwwwwwwwk..",
        "..kwwwwwwwwwwk..",
        "..kkkkkkkkkkkk..",
        "................",
        "................",
    ]

    static let tuneFile = [
        "................",
        "..kkkkkkkkk.....",
        "..kwwwwwwwkk....",
        "..kwwwwkkkkwk...",
        "..kwwwwkwwkkkk..",
        "..kwwwwkwwwkwk..",
        "..kwwwwkwwwwwk..",
        "..kwwwwkwwwwwk..",
        "..kwwtkkwwwwwk..",
        "..kwtTtkwwwwwk..",
        "..kwwttwwwwwwk..",
        "..kwwwwwwwwwwk..",
        "..kwwwwwwwwwwk..",
        "..kkkkkkkkkkkk..",
        "................",
        "................",
    ]

    static let moon = [
        "................",
        ".....kkkkk......",
        "...kkYYYYkk.....",
        "..kYYYYkk.......",
        ".kYYYYk.........",
        ".kYYYk..........",
        "kYYYYk......w...",
        "kYYYk...........",
        "kYYYYk..........",
        "kYYYYk.....w....",
        ".kYYYYk.........",
        ".kYYYYYkk....w..",
        "..kYYYYYYkkk....",
        "...kkYYYYYYk....",
        ".....kkkkkk.....",
        "................",
    ]

    static let pet = [
        "................",
        "...kk......kk...",
        "..kTPk....kPTk..",
        "..kTPk....kPTk..",
        "..kTTkkkkkkTTk..",
        ".kTTTTTTTTTTTTk.",
        "kTTTTTTTTTTTTTTk",
        "kTTTkkTTTTkkTTTk",
        "kTTTkwTTTTkwTTTk",
        "kTPPTTTTTTTTPPTk",
        "kTTTTTkTTkTTTTTk",
        ".kTTTTTkkTTTTTk.",
        ".ktTTTTTTTTTTtk.",
        "..kttTTTTTTttk..",
        "...kkttttttkk...",
        ".....kkkkkk.....",
    ]

    static let sectors = [
        "kkkkkkkkkk......",
        "kggkggkrrk......",
        "kggkggkrrk......",
        "kkkkkkkkkk......",
        "kggkk..kkkkk....",
        "kggk.kkBBBBBkk..",
        "kkkk.kBBwBBBBk..",
        "kggkkBBwBBBBBBk.",
        "kggkkBBBBBBBBBk.",
        "kkkkkBBBBBBBBBk.",
        "......kBBBBBBk..",
        "......kkBBBBkk..",
        "........kkkkknn.",
        ".............nnn",
        "..............nn",
        "................",
    ]

    static let snake = [
        "................",
        "........kkkkk...",
        ".......kGGGGGk..",
        "......kGwkGwkGk.",
        "......kGGGGGGGkr",
        ".......kkGGGkkr.",
        ".........kGk....",
        "..kkkkkkkkGk....",
        ".kGGGGGGGGGk....",
        ".kGkkkkkkkk.....",
        ".kGk......kkk...",
        ".kGGkkkkkkrrrk..",
        "..kGGGGGGkrwrrk.",
        "...kkkkkkkrrrrk.",
        "..........kkkk..",
        "................",
    ]

    // MARK: Halcyon Mail and friends

    static let mail = [
        "................",
        "................",
        "kkkkkkkkkkkkkkkk",
        "kkwwwwwwwwwwwwkk",
        "kwkwwwwwwwwwwkwk",
        "kwwkwwwwwwwwkwwk",
        "kwwwkwwwwwwkwwwk",
        "kwwwwkwwwwkwwwwk",
        "kwwwwwkookwwwwwk",
        "kwwwwwwoowwwwwwk",
        "kwwwwwwwwwwwwwwk",
        "kwwwwwwwwwwwwwwk",
        "kwwwwwwwwwwwwwwk",
        "kkkkkkkkkkkkkkkk",
        ".ddddddddddddddd",
        "................",
    ]
    static let envelope = mail
    static let envelopeOpen = [
        "................",
        "..kkkkkkkkkkkk..",
        "..kwwwwwwwwwwk..",
        "..kwkkkkkkkkwk..",
        "..kwwwwwwwwwwk..",
        "kkkwkkkkkkwwwkkk",
        "kkwwwwwwwwwwwwkk",
        "kwkwwwwwwwwwwkwk",
        "kwwkwwwwwwwwkwwk",
        "kwwwkkwwwwkkwwwk",
        "kwwkwwkkkkwwkwwk",
        "kwkwwwwwwwwwwkwk",
        "kkwwwwwwwwwwwwkk",
        "kkkkkkkkkkkkkkkk",
        ".ddddddddddddddd",
        "................",
    ]
    static let lock = [
        "................",
        ".....kkkkkk.....",
        "....kddddddk....",
        "...kdk....kdk...",
        "...kdk....kdk...",
        "...kdk....kdk...",
        "..kkkkkkkkkkkk..",
        "..kyyyyyyyyyyk..",
        "..kyYYYYYYYYyk..",
        "..kyyyykkyyyyk..",
        "..kyyyykkyyyyk..",
        "..kyyyyykyyyyk..",
        "..kyyyyyyyyyyk..",
        "..kkkkkkkkkkkk..",
        "................",
        "................",
    ]
    static let paperclip = ["..ddd...", ".d...d..", ".d.d.d..", ".d.d.d..", ".d.d.d..", ".d.d.d..", ".d.d.d..", ".d...d..", "..ddd..."]
    static let uptime = [
        "................",
        ".....kkkkkk.....",
        "...kkwwwwwwkk...",
        "..kwwwwkwwwwwk..",
        ".kwwwwwkwwwwwwk.",
        ".kwwwwwkwwwwwwk.",
        "kwwwwwwkwwwwwwwk",
        "kwwwwwwkkkkwwwwk",
        "kwwwwwwwwwwwwwwk",
        "kwwwwwwwwwwwwwwk",
        ".kwwwwwwwwwwwwk.",
        ".kwwwwwwwwwwwwk.",
        "..kwwwwwwwwwwk..",
        "...kkwwwwwwkk...",
        ".....kkkkkk.....",
        "................",
    ]
    static let floppyDisk = [
        "................",
        ".kkkkkkkkkkkkk..",
        ".kbbkggggggkbbk.",
        ".kbbkggggkgkbbk.",
        ".kbbkggggkgkbbk.",
        ".kbbkggggggkbbk.",
        ".kbbbkkkkkkbbbk.",
        ".kbbbbbbbbbbbbk.",
        ".kbbwwwwwwwwbbk.",
        ".kbbwkkkkkkwbbk.",
        ".kbbwwwwwwwwbbk.",
        ".kbbwkkkkwwwbbk.",
        ".kbbwwwwwwwwbbk.",
        ".kbbwwwwwwwwbbk.",
        ".kkkkkkkkkkkkkk.",
        "................",
    ]
    static let prompt = [
        "................",
        "kkkkkkkkkkkkkkkk",
        "kddddddddddddddk",
        "kdkkkkkkkkkkkkdk",
        "kdkGkkkkkkkkkkdk",
        "kdkkGkkkkkkkkkdk",
        "kdkkkGkkkkkkkkdk",
        "kdkkGkkGGGGkkkdk",
        "kdkGkkkkkkkkkkdk",
        "kdkkkkkkkkkkkkdk",
        "kdkkkkkkkkkkkkdk",
        "kddddddddddddddk",
        "kkkkkkkkkkkkkkkk",
        ".....kddddk.....",
        "...kkkkkkkkkk...",
        "................",
    ]
    /// The egg waiting on a brand-new desktop.
    static let egg = PetArt.egg.map { String($0.map { $0 == "S" ? "t" : $0 }) }
}

/// Draws a character-grid sprite with crisp square pixels.
struct Sprite: View {
    let rows: [String]
    var pixel: CGFloat = 2

    var body: some View {
        let h = rows.count
        let w = rows.map(\.count).max() ?? 0
        Canvas { ctx, _ in
            for (y, row) in rows.enumerated() {
                for (x, ch) in row.enumerated() {
                    guard let c = PixelArt.palette[ch] else { continue }
                    ctx.fill(Path(CGRect(x: CGFloat(x) * pixel, y: CGFloat(y) * pixel,
                                         width: pixel + 0.01, height: pixel + 0.01)), with: .color(c))
                }
            }
        }
        .frame(width: CGFloat(w) * pixel, height: CGFloat(h) * pixel)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}
