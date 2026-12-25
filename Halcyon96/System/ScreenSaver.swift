import SwiftUI
import UIKit

/// Starts the screen saver after a quiet spell; any touch or keystroke resets it.
final class IdleWatch: ObservableObject {
    static let shared = IdleWatch()
    @Published var showing = false
    @Published var preview: String?
    private var last = Date()
    private var timer: Timer?

    static var savers: [(id: String, label: String)] {
        [("pond", T("Kingfisher Pond")), ("pictures", T("My Pictures")), ("clock", T("Night Clock"))]
            + Catalog.items.filter { $0.kind == .saver && Wallet.shared.has($0.id) }.map { ($0.id, $0.name.text) }
            + [("none", T("None"))]
    }
    static let delays = [30, 60, 180, 300]

    private init() {
        // Typing, the keyboard, and coming back to the app all count as activity.
        for n in [UITextView.textDidChangeNotification, UITextField.textDidChangeNotification, UIResponder.keyboardWillShowNotification,
                  UIApplication.willEnterForegroundNotification] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in self?.touch() }
        }
    }

    func touch() { last = Date() }

    func arm() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            guard let self, !self.showing else { return }
            let p = Prefs.shared
            if p.saver != "none", Date().timeIntervalSince(self.last) >= Double(p.saverDelay) {
                self.preview = nil
                self.showing = true
            }
        }
    }

    func disarm() { timer?.invalidate(); timer = nil; showing = false }

    func wake() { showing = false; preview = nil; touch() }

    func show(_ kind: String) { preview = kind; showing = true }
}

struct ScreenSaverView: View {
    let kind: String

    var body: some View {
        ZStack {
            switch kind {
            case "pictures": DriftingPictures()
            case "clock": NightClock()
            case "saver-stars": Starfield()
            case "saver-lava": LavaLamp()
            default: KingfisherPond()
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { IdleWatch.shared.wake() }
        .transition(.opacity)
    }
}

// MARK: - Kingfisher Pond

/// Dusk over a still pond. Kingfishers cross the sky and now and then dive for a fish.
final class PondScene: ObservableObject {
    struct Bird { var x: CGFloat, y: CGFloat, speed: CGFloat, phase: CGFloat, diveX: CGFloat?, diveT: Double?, scale: CGFloat, splashed = false }
    struct Ripple { var x: CGFloat, y: CGFloat, born: Double }
    struct Drop { var x, y, vx, vy: CGFloat; var life: CGFloat }

    var birds: [Bird] = []
    var ripples: [Ripple] = []
    var drops: [Drop] = []
    var last: Double?
    var size = CGSize.zero
    let stars: [(CGFloat, CGFloat, Double)] = (0..<40).map { _ in (.random(in: 0...1), .random(in: 0...0.5), .random(in: 0...6)) }

    func newBird(onScreen: Bool) -> Bird {
        let w = max(size.width, 1), h = max(size.height, 1)
        return Bird(x: onScreen ? .random(in: 0...w) : w + .random(in: 40...260), y: .random(in: h * 0.18...h * 0.45),
                    speed: .random(in: 45...85), phase: .random(in: 0...6),
                    diveX: Int.random(in: 0..<3) == 0 ? nil : .random(in: w * 0.15...w * 0.85), diveT: nil,
                    scale: .random(in: 2.2...3.4))
    }

    func step(_ t: Double, _ size: CGSize) {
        self.size = size
        if birds.isEmpty { birds = (0..<3).map { _ in newBird(onScreen: true) } }
        let dt = CGFloat(min(0.05, last.map { t - $0 } ?? 0))
        last = t
        let water = size.height * 0.62
        for i in birds.indices {
            var b = birds[i]
            b.x -= b.speed * dt
            if let dx = b.diveX, b.diveT == nil, b.x < dx { b.diveT = t }
            if let d0 = b.diveT, t - d0 > 1.6 { b.diveX = nil; b.diveT = nil; b.splashed = false }
            if b.x < -80 { b = newBird(onScreen: false) }
            if position(b, t).1, !b.splashed { b.splashed = true; splash(b.x, t) }
            birds[i] = b
        }
        for i in drops.indices { drops[i].x += drops[i].vx * dt; drops[i].y += drops[i].vy * dt; drops[i].vy += 300 * dt; drops[i].life -= dt }
        drops.removeAll { $0.life <= 0 || $0.y > water + 4 }
        ripples.removeAll { t - $0.born > 3 }
    }

    /// Where a bird is drawn: gentle bobbing, or the arc of a dive into the water.
    func position(_ b: Bird, _ t: Double) -> (CGPoint, Bool) {
        let water = size.height * 0.62
        var y = b.y + sin(b.phase + CGFloat(t) * 3) * 5
        var under = false
        if let d0 = b.diveT {
            let k = CGFloat((t - d0) / 1.6)        // 0…1
            let dip = sin(k * .pi)                 // 0 → 1 → 0
            y = y + (water + 10 - y) * dip
            under = y > water - 2
        }
        return (CGPoint(x: b.x, y: y), under)
    }

    func splash(_ x: CGFloat, _ t: Double) {
        let water = size.height * 0.62
        ripples.append(Ripple(x: x, y: water + 6, born: t))
        for _ in 0..<12 {
            drops.append(Drop(x: x, y: water, vx: .random(in: -60...60), vy: .random(in: -170 ... -70), life: 1))
        }
    }
}

struct KingfisherPond: View {
    @StateObject private var scene = PondScene()

    private static let sky: [UInt32] = [0x141838, 0x23255A, 0x3C2E6E, 0x6A3C7C, 0xA8507A, 0xDC7458, 0xF2A55E]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSinceReferenceDate
                scene.step(t, size)
                let p = UI.px * 2
                let water = (size.height * 0.62 / p).rounded() * p

                // Sky in chunky bands with a dithered seam between each.
                let band = water / CGFloat(Self.sky.count)
                for (i, c) in Self.sky.enumerated() {
                    let y0 = (CGFloat(i) * band / p).rounded() * p
                    ctx.fill(Path(CGRect(x: 0, y: y0, width: size.width, height: band + p)), with: .color(Color(hex: c)))
                    if i + 1 < Self.sky.count {
                        let seam = ((CGFloat(i + 1) * band) / p).rounded() * p - p
                        var x: CGFloat = 0
                        var dots = Path()
                        while x < size.width { dots.addRect(CGRect(x: x, y: seam, width: p, height: p)); x += 2 * p }
                        ctx.fill(dots, with: .color(Color(hex: Self.sky[i + 1])))
                    }
                }
                for (sx, sy, tw) in scene.stars {
                    let a = 0.5 + 0.5 * sin(t * 1.3 + tw)
                    ctx.fill(Path(CGRect(x: (sx * size.width / p).rounded() * p, y: (sy * water / p).rounded() * p, width: p, height: p)), with: .color(.white.opacity(a)))
                }
                // Setting sun, stepped like a sprite.
                let r: CGFloat = 46, cx = size.width * 0.68
                var yy: CGFloat = -r
                while yy < 0 {
                    let half = (sqrt(r * r - yy * yy) / p).rounded() * p
                    ctx.fill(Path(CGRect(x: cx - half, y: water + yy, width: half * 2, height: p)), with: .color(Color(hex: yy < -r * 0.5 ? 0xF6D36A : 0xF29A4A)))
                    yy += p
                }

                // Water with the sun's broken reflection.
                ctx.fill(Path(CGRect(x: 0, y: water, width: size.width, height: size.height - water)), with: .color(Color(hex: 0x10303F)))
                var row: CGFloat = water + p
                var k = 0
                while row < size.height {
                    let depth = (row - water) / (size.height - water)
                    let wob = sin(t * 1.7 + Double(k) * 0.9) * 10 * Double(1 + depth)
                    let len = (r * 2 * (1 - depth * 0.6) * CGFloat(0.5 + 0.5 * abs(sin(Double(k) * 1.3 + t)))) / p
                    let w = len.rounded() * p
                    ctx.fill(Path(CGRect(x: ((cx - w / 2 + CGFloat(wob)) / p).rounded() * p, y: row, width: w, height: p)),
                             with: .color(Color(hex: 0xF2A55E).opacity(Double(0.75 - depth * 0.6))))
                    row += p * 3; k += 1
                }

                for rp in scene.ripples {
                    let age = CGFloat(t - rp.born)
                    let w = 14 + age * 40
                    ctx.stroke(Path(ellipseIn: CGRect(x: rp.x - w / 2, y: rp.y - w / 8, width: w, height: w / 4)),
                               with: .color(.white.opacity(Double(max(0, 0.7 - age * 0.23)))), lineWidth: p * 0.75)
                }

                // Reeds in the foreground.
                for (i, x) in stride(from: 6.0, to: Double(size.width), by: 23).enumerated() where i % 5 < 2 {
                    let h = CGFloat(40 + (i * 37) % 50)
                    let sway = CGFloat(sin(t * 0.8 + Double(i))) * 3
                    let base = size.height - 2
                    ctx.fill(Path(CGRect(x: CGFloat(x) + sway, y: base - h, width: p, height: h)), with: .color(Color(hex: 0x0A1A20)))
                    ctx.fill(Path(CGRect(x: CGFloat(x) + sway - p / 2, y: base - h - 3 * p, width: p * 2, height: 4 * p)), with: .color(Color(hex: 0x3A2414)))
                }

                for b in scene.birds {
                    let (pos, under) = scene.position(b, t)
                    if under { continue }
                    let px = b.scale
                    var c = ctx
                    c.translateBy(x: pos.x - 8 * px, y: pos.y - 8 * px)
                    c.scaleBy(x: px, y: px)
                    for (color, path) in QuestArt.paths(PixelArt.kingfisher) where color != PixelArt.palette["n"] {
                        c.fill(path, with: .color(color))
                    }
                }
                for d in scene.drops {
                    ctx.fill(Path(CGRect(x: d.x, y: d.y, width: p, height: p)), with: .color(Color(hex: 0xBFE6E8).opacity(Double(d.life))))
                }
            }
        }
        .background(Color.black)
    }
}

// MARK: - My Pictures

final class DriftScene: ObservableObject {
    struct Tile { var x, y, vx, vy: CGFloat; let pixels: [UInt8] }
    var tiles: [Tile] = []
    var last: Double?

    func step(_ t: Double, _ size: CGSize, pictures: [[UInt8]]) {
        let side = CGFloat(PicPalette.size) * UI.px * 2
        if tiles.isEmpty {
            tiles = pictures.prefix(5).map {
                Tile(x: .random(in: 0...max(1, size.width - side)), y: .random(in: 0...max(1, size.height - side)),
                     vx: .random(in: 25...45) * (Bool.random() ? 1 : -1), vy: .random(in: 25...45) * (Bool.random() ? 1 : -1), pixels: $0)
            }
        }
        let dt = CGFloat(min(0.05, last.map { t - $0 } ?? 0))
        last = t
        for i in tiles.indices {
            tiles[i].x += tiles[i].vx * dt
            tiles[i].y += tiles[i].vy * dt
            if tiles[i].x < 0 || tiles[i].x > size.width - side { tiles[i].vx *= -1; tiles[i].x = min(max(0, tiles[i].x), size.width - side) }
            if tiles[i].y < 0 || tiles[i].y > size.height - side { tiles[i].vy *= -1; tiles[i].y = min(max(0, tiles[i].y), size.height - side) }
        }
    }
}

struct DriftingPictures: View {
    @StateObject private var scene = DriftScene()
    @ObservedObject private var disk = Disk.shared

    var body: some View {
        let pics = disk.live.filter { $0.kind == .picture }.map(\.pixels)
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            Canvas { ctx, size in
                scene.step(tl.date.timeIntervalSinceReferenceDate, size, pictures: pics.isEmpty ? [Disk.kingfisherPicture()] : pics)
                let p = UI.px * 2
                for tile in scene.tiles {
                    var c = ctx
                    c.translateBy(x: tile.x, y: tile.y)
                    let n = PicPalette.size
                    var paths = [Path](repeating: Path(), count: PicPalette.count)
                    for y in 0..<n { for x in 0..<n where tile.pixels.count == n * n {
                        paths[Int(tile.pixels[y * n + x]) % PicPalette.count].addRect(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p, height: p))
                    } }
                    c.fill(Path(CGRect(x: -p * 2, y: -p * 2, width: CGFloat(n) * p + p * 4, height: CGFloat(n) * p + p * 4)), with: .color(UI.face))
                    for (i, path) in paths.enumerated() { c.fill(path, with: .color(PicPalette.colors[i])) }
                }
            }
        }
        .background(Color(hex: 0x0B1030))
    }
}

// MARK: - Night Clock

final class ClockScene: ObservableObject {
    var x: CGFloat = 40, y: CGFloat = 120, vx: CGFloat = 38, vy: CGFloat = 30
    var color = 0
    var last: Double?
    static let colors: [UInt32] = [0xE8822C, 0x4FC3C9, 0xF2CF4A, 0xF2A6BE, 0xA6DC70, 0x9CC2F2]

    func step(_ t: Double, _ size: CGSize, box: CGSize) {
        let dt = CGFloat(min(0.05, last.map { t - $0 } ?? 0))
        last = t
        x += vx * dt; y += vy * dt
        if x < 0 || x > size.width - box.width { vx *= -1; x = min(max(0, x), size.width - box.width); color += 1 }
        if y < 0 || y > size.height - box.height { vy *= -1; y = min(max(0, y), size.height - box.height); color += 1 }
    }
}

struct NightClock: View {
    @StateObject private var scene = ClockScene()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            Canvas { ctx, size in
                let box = CGSize(width: 230, height: 90)
                scene.step(tl.date.timeIntervalSinceReferenceDate, size, box: box)
                let c = Color(hex: ClockScene.colors[scene.color % ClockScene.colors.count])
                let time = formatDate(tl.date, Prefs.shared.clock24 ? "Hmmss" : "hmmss")
                ctx.draw(Text(time).font(.halcyon(3.5, bold: true)).foregroundStyle(c),
                         at: CGPoint(x: scene.x + box.width / 2, y: scene.y + 34))
                ctx.draw(Text(formatDate(tl.date, "EEEEMMMd")).font(.halcyon(1.2)).foregroundStyle(c.opacity(0.7)),
                         at: CGPoint(x: scene.x + box.width / 2, y: scene.y + 76))
            }
        }
        .background(Color.black)
    }
}

// MARK: - Starfield (Halcyon Store)

/// Flying through space: stars stream out from the middle of the screen.
struct Starfield: View {
    private let stars: [(x: Double, y: Double, z: Double)] = (0..<220).map { _ in (.random(in: -1...1), .random(in: -1...1), .random(in: 0...1)) }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black))
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                for s in stars {
                    // Each star comes closer and wraps around to the back again.
                    let z = 1 - (s.z + t * 0.18).truncatingRemainder(dividingBy: 1)
                    let k = 0.12 / max(z, 0.02)
                    let x = c.x + CGFloat(s.x * k) * size.width / 2, y = c.y + CGFloat(s.y * k) * size.height / 2
                    guard x > -4, y > -4, x < size.width + 4, y < size.height + 4 else { continue }
                    let sz = UI.px * (z < 0.25 ? 2 : 1)
                    ctx.fill(Path(CGRect(x: UI.snap(x), y: UI.snap(y), width: sz, height: sz)), with: .color(.white.opacity(min(1, 1.3 - z))))
                }
            }
        }
    }
}

// MARK: - Lava Lamp (Halcyon Store)

/// Slow blobs of warm colour rising and sinking in a tall glass lamp.
struct LavaLamp: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x1A0E24)))
                let lamp = CGRect(x: size.width * 0.28, y: size.height * 0.12, width: size.width * 0.44, height: size.height * 0.66)
                ctx.fill(Path(roundedRect: lamp, cornerRadius: lamp.width * 0.4), with: .color(Color(hex: 0x3A1E5A)))
                var blobs = ctx
                blobs.clip(to: Path(roundedRect: lamp, cornerRadius: lamp.width * 0.4))
                for i in 0..<7 {
                    let ph = Double(i) * 1.7
                    let y = lamp.midY + sin(t * 0.13 + ph) * lamp.height * 0.4
                    let x = lamp.midX + sin(t * 0.21 + ph * 2) * lamp.width * 0.22
                    let r = lamp.width * (0.14 + 0.06 * sin(t * 0.3 + ph))
                    blobs.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 1.2, width: r * 2, height: r * 2.4)),
                               with: .color(Color(hex: [0xE8822C, 0xF2A6BE, 0xF2CF4A][i % 3]).opacity(0.85)))
                }
                ctx.fill(Path(CGRect(x: lamp.minX - 10, y: lamp.maxY - 6, width: lamp.width + 20, height: size.height * 0.12)), with: .color(Color(hex: 0x6E706C)))
                ctx.fill(Path(CGRect(x: lamp.minX + 6, y: lamp.minY - 18, width: lamp.width - 12, height: 24)), with: .color(Color(hex: 0x6E706C)))
            }
        }
    }
}
