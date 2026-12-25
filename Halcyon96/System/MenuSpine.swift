import SwiftUI
import UIKit

/// The side bar of the Halcyon menu: a night sky in 90s colour bands, a few twinkling stars,
/// the edition's name reading upward, and the kingfisher on its branch in front of the moon.
/// Everything sits on the UI.px grid so it stays as crisp as the rest of the screen.
struct MenuSpine: View {
    /// 27 screen pixels.
    static let width = UI.px * 27
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.7, paused: still)) { tl in
            let tick = still ? 0 : Int(tl.date.timeIntervalSinceReferenceDate / 0.7)
            Canvas { ctx, size in draw(&ctx, size, tick: tick) }
        }
        .frame(width: Self.width)
        .accessibilityHidden(true)
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize, tick: Int) {
        let p = UI.px
        let ed = Edition.current
        let cols = 27
        let rows = Int(size.height / p)
        func pixel(_ x: Int, _ y: Int, _ c: Color) {
            ctx.fill(Path(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p, height: p)), with: .color(c))
        }

        // Sky: stepped bands, like an old setup screen, from the night at the top to the
        // edition's colour at the bottom.
        let bands = 12
        let edges = (0...bands).map { rows * $0 / bands }
        for b in 0..<bands {
            let t = Double(b) / Double(bands - 1)
            let c = t < 0.72 ? Self.mix(ed.deep, ed.main, t / 0.72) : Self.mix(ed.main, ed.light, (t - 0.72) / 0.28 * 0.45)
            let bottom = b == bands - 1 ? size.height : CGFloat(edges[b + 1]) * p
            ctx.fill(Path(CGRect(x: 0, y: CGFloat(edges[b]) * p, width: size.width, height: bottom - CGFloat(edges[b]) * p)),
                     with: .color(c))
        }

        // The kingfisher on its branch, in front of the moon, at the foot of the bar.
        let bird = PixelArt.kingfisher
        let cell: CGFloat = 2
        let birdX = UI.snap((size.width - CGFloat(bird[0].count) * cell) / 2)
        let birdY = UI.snap(size.height - p * 2 - CGFloat(bird.count) * cell)
        for j in -7...7 {
            for i in -7...7 where i * i + j * j <= 52 {
                ctx.fill(Path(CGRect(x: birdX + CGFloat(8 + i) * cell, y: birdY + CGFloat(6 + j) * cell, width: cell, height: cell)),
                         with: .color(Color(hex: 0xFFF2A8).opacity(0.92)))
            }
        }
        for (y, row) in bird.enumerated() {
            for (x, ch) in row.enumerated() {
                guard let c = PixelArt.palette[ch] else { continue }
                ctx.fill(Path(CGRect(x: birdX + CGFloat(x) * cell, y: birdY + CGFloat(y) * cell, width: cell, height: cell)), with: .color(c))
            }
        }

        // "Halcyon 96" reading upward, with a hard 90s shadow.
        let font = Font.halcyon(1.75, bold: true)
        let word = ctx.resolve((Text("Halcyon ").foregroundStyle(Color.white) + Text(ed.number).foregroundStyle(ed.accent)).font(font))
        let shade = ctx.resolve(Text(ed.fullName).font(font).foregroundStyle(ed.deep))
        let length = word.measure(in: CGSize(width: 1000, height: 200))
        // Starts just above the moon (whose top is one bird pixel above the sprite).
        let start = birdY - cell - p * 4
        var up = ctx
        up.translateBy(x: UI.snap(size.width / 2), y: UI.snap(start))
        up.rotate(by: .degrees(-90))
        let s = p * 1.75, y0 = UI.snap(-length.height / 2)
        up.draw(shade, at: CGPoint(x: -s, y: y0 + s), anchor: .topLeading)
        up.draw(word, at: CGPoint(x: 0, y: y0), anchor: .topLeading)

        // Stars in the dark part of the sky above the name. Their places are fixed (counted from
        // the top), so they stay put whichever row height the menu picked.
        let starsEnd = Int((start - length.width) / p) - 10
        var seed: UInt32 = 0x9E37_79B9
        func next(_ n: Int) -> Int {
            seed = seed &* 1_664_525 &+ 1_013_904_223
            return Int(seed >> 16) % n
        }
        for i in 0..<40 {
            let x = 3 + next(cols - 6), y = 4 + i * 15 + next(9)
            guard y + 2 < starsEnd else { break }
            if i % 3 == 0 {
                // A bright star that twinkles: a cross, then a dot, then a dim dot.
                switch (tick + i) % 4 {
                case 0:
                    pixel(x, y, .white)
                    for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] { pixel(x + dx, y + dy, Color(hex: 0xFFF2A8).opacity(0.7)) }
                case 2: pixel(x, y, .white.opacity(0.35))
                default: pixel(x, y, .white.opacity(0.85))
                }
            } else {
                pixel(x, y, .white.opacity(i % 3 == 1 ? 0.6 : 0.4))
            }
        }
    }

    /// Straight sRGB mix of two colours (Color.mix needs iOS 18).
    private static func mix(_ a: Color, _ b: Color, _ t: Double) -> Color {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        UIColor(a).getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        UIColor(b).getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let t = CGFloat(min(max(t, 0), 1))
        return Color(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t)
    }
}
