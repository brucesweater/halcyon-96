import SwiftUI

/// Seasons on the desktop: bats at Halloween, snow all December, fireworks at New Year,
/// lanterns for Lunar New Year and a party on your birthday (Control Panel > Seasons).
enum Holiday: String, CaseIterable {
    case birthday, newYear, halloween, winter, lunarNewYear

    private static var cache: (key: String, value: Holiday?)?

    static func today(_ date: Date = Daily.now()) -> Holiday? {
        let p = Prefs.shared
        guard p.seasonal else { return nil }
        let key = "\(Daily.dayNumber(date))-\(p.birthday)"
        if let c = cache, c.key == key { return c.value }
        let cal = Daily.calendar
        let y = cal.component(.year, from: date), m = cal.component(.month, from: date), d = cal.component(.day, from: date)
        // A 29 February birthday is celebrated on the 28th in years without one.
        let leap = y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)
        let birthday = p.birthday == "02-29" && !leap ? "02-28" : p.birthday
        var h: Holiday?
        if !birthday.isEmpty && birthday == String(format: "%02d-%02d", m, d) { h = .birthday }
        else if (m == 12 && d == 31) || (m == 1 && d <= 2) { h = .newYear }
        else if m == 10 && d >= 24 { h = .halloween }
        else if m == 12 { h = .winter }
        else {
            // From the first day of the lunar year to the Lantern Festival on the 15th.
            let c = Calendar(identifier: .chinese).dateComponents([.month, .day], from: date)
            if c.month == 1 && (c.day ?? 99) <= 15 && c.isLeapMonth != true { h = .lunarNewYear }
        }
        cache = (key, h)
        return h
    }

    /// The year a holiday's letter belongs to. New Year's Eve counts toward the coming year,
    /// so 31 Dec and 1–2 Jan share one letter.
    static func seasonYear(_ h: Holiday, _ date: Date = Daily.now()) -> Int {
        let c = Daily.calendar.dateComponents([.year, .month], from: date)
        let year = c.year ?? 2026
        return h == .newYear && c.month == 12 ? year + 1 : year
    }

    /// The hat the pet puts on for the day, if any.
    var hat: Int? {
        switch self {
        case .birthday, .newYear: PetArt.Hat.party
        case .halloween: PetArt.Hat.pumpkin
        case .winter: PetArt.Hat.beanie
        case .lunarNewYear: PetArt.Hat.bow
        }
    }

    /// The pet dressed for today's holiday. A hat that came as a gift always shows; the six
    /// built-in ones make way for the holiday hat unless Pet > Holiday Hats is turned off.
    static func dress(_ d: PetDesign) -> PetDesign {
        guard Prefs.shared.holidayHats, d.hat % PetArt.hats.count < PetArt.Hat.builtIn, let hat = today()?.hat else { return d }
        var d = d
        d.hat = hat
        return d
    }
}

/// Drawn between the wallpaper and the windows; never catches a touch.
struct SeasonOverlay: View {
    let holiday: Holiday
    let size: CGSize
    @ObservedObject private var idle = IdleWatch.shared
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        // Twelve frames a second is plenty for pixel snow and bats. Behind a game or a maximized
        // window, or in Low Power Mode, they drift once a second; with Reduce Motion they stay put.
        TimelineView(PacedSchedule(paused: idle.showing || still) { Pace.covered || Pace.calm ? 1 : 1.0 / 12 }) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                switch holiday {
                case .winter: snow(ctx, size, t)
                case .birthday: confetti(ctx, size, t)
                case .halloween: bats(ctx, size, t)
                case .newYear: fireworks(ctx, size, t)
                case .lunarNewYear: lanterns(ctx, size, t)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    /// The same pseudo-random number for the same inputs.
    private func hash(_ i: Int, _ k: Int) -> Double {
        var x = UInt64(truncatingIfNeeded: i &* 73_856_093 ^ k &* 19_349_663)
        x = (x ^ (x >> 13)) &* 0x5bd1e995
        return Double((x ^ (x >> 15)) % 10_000) / 10_000
    }

    private func snow(_ ctx: GraphicsContext, _ s: CGSize, _ t: Double) {
        for i in 0..<60 {
            let speed = 18 + hash(i, 1) * 30
            let y = (t * speed + hash(i, 2) * s.height).truncatingRemainder(dividingBy: s.height + 10) - 5
            let x = (hash(i, 3) * s.width + sin(t * 0.8 + Double(i)) * 10).truncatingRemainder(dividingBy: s.width)
            let p = UI.px * (hash(i, 4) > 0.7 ? 2 : 1.5)
            ctx.fill(Path(CGRect(x: UI.snap(x), y: UI.snap(y), width: p, height: p)), with: .color(.white.opacity(0.85)))
        }
    }

    private func confetti(_ ctx: GraphicsContext, _ s: CGSize, _ t: Double) {
        let colors = [0xC8402E, 0xF2CF4A, 0x3E9A48, 0x2E5BB8, 0xF2A6BE, 0xE8822C]
        for i in 0..<50 {
            let speed = 40 + hash(i, 1) * 50
            let y = (t * speed + hash(i, 2) * s.height).truncatingRemainder(dividingBy: s.height + 10) - 5
            let x = (hash(i, 3) * s.width + sin(t * 2 + Double(i)) * 14).truncatingRemainder(dividingBy: s.width)
            let flip = Int(t * 6 + Double(i)) % 2 == 0
            ctx.fill(Path(CGRect(x: UI.snap(x), y: UI.snap(y), width: UI.px * (flip ? 3 : 1), height: UI.px * 2)),
                     with: .color(Color(hex: UInt32(colors[i % colors.count]))))
        }
    }

    private static let bat = [["k.......k", "kk.....kk", "kkkk.kkkk", ".kkkkkkk.", "...kwk..."],
                              ["...k.k...", "..kkkkk..", ".kkkkkkk.", "kk.kwk.kk", "k.......k"]]

    private func bats(_ ctx: GraphicsContext, _ s: CGSize, _ t: Double) {
        for i in 0..<3 {
            let period = 9 + Double(i) * 4
            let k = (t / period + hash(i, 1)).truncatingRemainder(dividingBy: 1)
            let x = -40 + k * (s.width + 80)
            let y = s.height * (0.15 + 0.2 * Double(i)) + sin(t * 2 + Double(i)) * 18
            drawSprite(Self.bat[Int(t * 6 + Double(i)) % 2], ctx, CGPoint(x: x, y: y), UI.px * 1.5)
        }
    }

    private func fireworks(_ ctx: GraphicsContext, _ s: CGSize, _ t: Double) {
        let colors = [0xF2CF4A, 0xF2A6BE, 0x4FC3C9, 0xA6DC70, 0xE8822C]
        for lane in 0..<3 {
            let period = 2.2 + Double(lane) * 0.5
            let n = Int(t / period)
            let age = t - Double(n) * period
            guard age < 1.4 else { continue }
            let cx = s.width * (0.15 + 0.7 * hash(n, lane * 7 + 1))
            let cy = s.height * (0.12 + 0.35 * hash(n, lane * 7 + 2))
            let c = Color(hex: UInt32(colors[(n + lane) % colors.count]))
            for a in 0..<14 {
                let ang = Double(a) / 14 * 2 * .pi
                let r = age * 70
                let p = CGPoint(x: cx + cos(ang) * r, y: cy + sin(ang) * r + age * age * 18)
                ctx.fill(Path(CGRect(x: UI.snap(p.x), y: UI.snap(p.y), width: UI.px * 2, height: UI.px * 2)),
                         with: .color(c.opacity(max(0, 1 - age / 1.4))))
            }
        }
    }

    private static let lantern = ["..yyy..", ".rrrrr.", "rrorrorr", "rrorrorr", "rrorrorr", ".rrrrr.", "..yyy..", "..y.y..", "..y.y.."]

    private func lanterns(_ ctx: GraphicsContext, _ s: CGSize, _ t: Double) {
        for (i, fx) in [0.12, 0.88].enumerated() {
            let x = s.width * fx, top: CGFloat = 50
            let swing = sin(t * 1.2 + Double(i)) * 0.08
            var c = ctx
            c.translateBy(x: x, y: top)
            c.rotate(by: .radians(swing))
            c.fill(Path(CGRect(x: -0.5, y: 0, width: 1.5, height: 34)), with: .color(Color(hex: 0xF2CF4A)))
            drawSprite(Self.lantern, c, CGPoint(x: 0, y: 34 + 9 * UI.px * 1.5), UI.px * 2)
        }
    }
}
