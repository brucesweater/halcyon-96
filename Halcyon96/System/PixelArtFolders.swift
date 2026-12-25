import SwiftUI

// Desktop folders and the Halcyon Weekly medal, on the same 16×16 grid as PixelArt.
extension PixelArt {
    static let folder = [
        "................",
        "................",
        ".kkkkk..........",
        "kOOOOOk.........",
        "kOOOOOOkkkkkkkk.",
        "kOOOOOOOOOOOOOOk",
        "kOOOOOOOOOOOOOOk",
        "kkkkkkkkkkkkkkkk",
        "kYYYYYYYYYYYYYYk",
        "kyyyyyyyyyyyyyyk",
        "kyyyyyyyyyyyyyyk",
        "kyyyyyyyyyyyyyyk",
        "kyyyyyyyyyyyyyyk",
        "kyyyyyyyyyyyyyyk",
        "kkkkkkkkkkkkkkkk",
        "................",
    ]

    /// The Games folder wears a game pad.
    static let folderGames = [
        "................",
        "................",
        ".kkkkk..........",
        "kOOOOOk.........",
        "kOOOOOOkkkkkkkk.",
        "kOOOOOOOOOOOOOOk",
        "kOOOOOOOOOOOOOOk",
        "kkkkkkkkkkkkkkkk",
        "kYYYYYYYYYYYYYYk",
        "kyyyddddddddyyyk",
        "kyyddkddddrddyyk",
        "kyydkkkddrdrdyyk",
        "kyyddkddddrddyyk",
        "kyydddyyyydddyyk",
        "kkkkkkkkkkkkkkkk",
        "................",
    ]

    /// The Create folder wears a paint palette.
    static let folderCreate = [
        "................",
        "................",
        ".kkkkk..........",
        "kOOOOOk.........",
        "kOOOOOOkkkkkkkk.",
        "kOOOOOOOOOOOOOOk",
        "kOOOOOOOOOOOOOOk",
        "kkkkkkkkkkkkkkkk",
        "kYYYYYYYYYYYYYYk",
        "kyyyynnnnnnyyyyk",
        "kyyynrwwbwwnyyyk",
        "kyyynwGwwpwnyyyk",
        "kyyynwwwwnyyyyyk",
        "kyyyynnnnyyyyyyk",
        "kkkkkkkkkkkkkkkk",
        "................",
    ]

    private static let medalGold = [
        "................",
        "..rrrr....bbbb..",
        "...rrrr..bbbb...",
        "....rrrrbbbb....",
        ".....rrrbbb.....",
        "......rrbb......",
        ".....kkkkkk.....",
        "....kyyyyyyk....",
        "...kyYYyyyyyk...",
        "...kyYyyyyyyk...",
        "...kyyyyyyyyk...",
        "...kyyyyyyyOk...",
        "...kyyyyyyOOk...",
        "....kyyyyOOk....",
        ".....kkkkkk.....",
        "................",
    ]

    /// A Halcyon Weekly medal: 0 bronze, 1 silver, 2 gold.
    static func medal(_ tier: Int) -> [String] {
        let swap: [Character: Character] = tier == 0 ? ["y": "o", "Y": "O", "O": "n"] : tier == 1 ? ["y": "g", "Y": "w", "O": "s"] : [:]
        return medalGold.map { String($0.map { swap[$0] ?? $0 }) }
    }
}

/// The little arrow on a menu row that opens another menu, in the row's text colour.
struct MenuArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let u = UI.px
        for (i, w) in [1, 2, 3, 4, 3, 2, 1].enumerated() {
            p.addRect(CGRect(x: rect.minX, y: rect.minY + CGFloat(i) * u, width: CGFloat(w) * u, height: u))
        }
        return p
    }
}
