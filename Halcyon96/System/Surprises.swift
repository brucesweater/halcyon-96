import SwiftUI

/// Something small and surprising on most days, a while after Halcyon starts: a harmless
/// virus, a full disk, a power cut or a mystery file. Plus secrets at certain times of day.
final class Surprises: ObservableObject {
    static let shared = Surprises()
    enum Kind: String, CaseIterable { case virus, disk, power, mystery }
    enum Secret: String { case night, wish, count }

    @Published private(set) var active: Kind?
    @Published private(set) var secret: Secret?
    /// Where a mystery file waits on the desktop (in screen points), until it's opened.
    @Published private(set) var mysteryAt: CGPoint?
    private var timer: Timer?
    private var upSince = Date()
    private weak var desk: DesktopModel?
    private let d = UserDefaults.standard

    /// Today's surprise: the same for everyone, nothing on a third of days, never on the very first day.
    var todays: Kind? {
        #if DEBUG
        if let s = Prefs.arg("surprise"), let k = Kind(rawValue: s) { return k }
        #endif
        guard Daily.shared.visits >= 2 else { return nil }
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: Daily.shared.today) &* 7919)
        guard Int.random(in: 0..<3, using: &rng) > 0 else { return nil }
        return Kind.allCases[Int.random(in: 0..<Kind.allCases.count, using: &rng)]
    }

    private var doneToday: Bool { d.object(forKey: "surpriseDay") != nil && d.integer(forKey: "surpriseDay") == Daily.shared.today }

    /// The first visit of a new day (from DayRoutine).
    func newDay() { mysteryAt = nil }

    /// The desktop is up: look every few seconds for a good moment.
    func arm(_ desk: DesktopModel) {
        self.desk = desk
        upSince = Date()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 4, repeats: true) { [weak self] _ in self?.tick() }
        #if DEBUG
        if Prefs.arg("surprise") != nil { d.removeObject(forKey: "surpriseDay") }
        if let s = Prefs.arg("secret"), let k = Secret(rawValue: s) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.showSecret(k, force: true) }
        }
        #endif
    }

    func disarm() { timer?.invalidate(); timer = nil }

    private func tick() {
        // Secrets and surprises never break into a game, the hiccups or Echo's midnight.
        if let desk, desk.hiccup || Midnight.shared.since != nil || (desk.active?.kind.isGame ?? false) { return }
        checkSecrets()
        guard active == nil, let k = todays, !doneToday, let desk else { return }
        #if DEBUG
        let wait: Double = Prefs.arg("surprise") != nil ? 3 : 40
        #else
        let wait: Double = 40
        #endif
        // Never during a dialog or the screen saver either.
        guard Date().timeIntervalSince(upSince) > wait, Notices.shared.current == nil, !IdleWatch.shared.showing else { return }
        start(k)
    }

    func start(_ k: Kind) {
        d.set(Daily.shared.today, forKey: "surpriseDay")
        if k == .mystery {
            let b = desk?.bounds ?? CGRect(x: 0, y: 60, width: 390, height: 700)
            mysteryAt = CGPoint(x: .random(in: b.minX + 40...b.maxX - 60), y: .random(in: b.midY...b.maxY - 70))
            Sound.shared.play(.pickup)
            Toasts.shared.show(T("A mystery file appeared on your desktop!"), icon: PixelArt.mystery)
            return
        }
        withAnimation(.easeOut(duration: 0.3)) { active = k }
    }

    func finish() { withAnimation(.easeIn(duration: 0.3)) { active = nil } }

    /// Tapping the mystery file.
    func openMystery() {
        mysteryAt = nil
        Awards.earn("mystery")
        var rng = SystemRandomNumberGenerator()
        let roll = Int.random(in: 0..<10, using: &rng)
        let message: String
        if roll == 0 && !Prefs.shared.hats.contains(PetArt.Hat.clover) {
            Prefs.shared.hats.append(PetArt.Hat.clover)
            message = T("Inside: a lucky four-leaf clover for your pet to wear! Find it in Pixel Pet > Change Look.")
        } else if roll < 3 && Wallet.shared.count("snack-gold") < 5 {
            Wallet.shared.give("snack-gold")
            message = T("Inside: a Golden Snack for your pet!")
        } else if roll < 5 {
            let name = PetTrips.savePicture(prefix: "FOUND", LetterArt.pattern(Daily.shared.today &* 5 &+ 17))
            message = T("Inside: a picture, {0}. It's on your disk now.", name)
        } else {
            let n = Int.random(in: 15...40, using: &rng)
            Wallet.shared.earn(n, quiet: true)
            message = T("Inside: {0} bits!", n)
        }
        Sound.shared.play(.unlock)
        Notices.shared.show(DialogSpec(title: T("Mystery File"), message: message, icon: PixelArt.mystery))
    }

    // MARK: secret times

    private func checkSecrets() {
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        guard let h = c.hour, let m = c.minute else { return }
        if h == 3 { showSecret(.night) }
        if (h == 11 || h == 23) && m == 11 { showSecret(.wish) }
        if (h == 0 || h == 12) && m == 34 { showSecret(.count) }
    }

    /// Each secret happens once a day at most.
    private func showSecret(_ s: Secret, force: Bool = false) {
        let key = "secret.\(s.rawValue)"
        guard secret == nil, force || d.integer(forKey: key) != Daily.shared.today || d.object(forKey: key) == nil else { return }
        d.set(Daily.shared.today, forKey: key)
        switch s {
        case .count:
            PetAntics.shared.speak(T("1, 2, 3, 4!"), for: 3)
            Sound.shared.play(.coin)
        case .night:
            Awards.earn("night-owl")
            withAnimation { secret = s }
        case .wish:
            withAnimation { secret = s }
        }
    }

    func endSecret() { withAnimation { secret = nil } }
}

// MARK: - what the surprises look like

/// Everything the surprises draw over the desktop.
struct SurpriseLayer: View {
    let screen: CGSize
    let trashAt: CGPoint
    @ObservedObject private var s = Surprises.shared

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let p = s.mysteryAt {
                MysteryIcon().position(p).onTapGesture { s.openMystery() }
            }
            switch s.active {
            case .virus: VirusHunt(screen: screen) { s.finish() }
            case .disk: DiskCleanup(screen: screen) { s.finish() }
            case .power: PowerCut(screen: screen) { s.finish() }
            default: EmptyView()
            }
            switch s.secret {
            case .night: NightVisitor { s.endSecret() }.frame(width: screen.width, height: screen.height)
            case .wish: ShootingStar(screen: screen) { s.endSecret() }
            default: EmptyView()
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }
}

/// A wobbling gift-box file waiting on the desktop.
struct MysteryIcon: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.15)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            VStack(spacing: 3) {
                Sprite(rows: PixelArt.mystery, pixel: UI.px * 2)
                    .rotationEffect(.degrees(t.truncatingRemainder(dividingBy: 2) < 0.6 ? sin(t * 20) * 8 : 0), anchor: .bottom)
                Text("????????.???").font(.halcyon()).foregroundStyle(.white)
                    .padding(.horizontal, 2).background(Color.black.opacity(0.55))
            }
        }
        .contentShape(Rectangle())
    }
}

/// A header box used by the surprise mini games.
private struct SurpriseBanner: View {
    let title: String
    let line: String
    var body: some View {
        VStack(spacing: 2) {
            Text(title).font(.halcyon(1.2, bold: true)).foregroundStyle(.white)
            Text(line).font(.halcyon()).foregroundStyle(Color(hex: 0xFFF2A8))
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Color(hex: 0x7A1E1E))
        .overlay(Rectangle().stroke(Color.white, lineWidth: UI.px))
    }
}

// MARK: Mr. Wiggles

/// A harmless virus makes the icons dance. Tap it five times in 30 seconds to catch it.
struct VirusHunt: View {
    let screen: CGSize
    let done: () -> Void
    @State private var start = Date()
    @State private var hits = 0
    @State private var target = CGPoint(x: 200, y: 300)
    @State private var from = CGPoint(x: 200, y: 300)
    @State private var leg = Date()
    @State private var over: Bool?
    @State private var flash = Date.distantPast
    static let goal = 5, length = 30.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            let t = tl.date.timeIntervalSince(start)
            let p = position(tl.date)
            ZStack(alignment: .topLeading) {
                Color.black.opacity(0.001).contentShape(Rectangle())
                    .onTapGesture { loc in tap(loc, p) }
                Sprite(rows: PixelArt.virus, pixel: UI.px * 2.5)
                    .scaleEffect(x: Int(t * 6) % 2 == 0 ? 1 : -1, y: 1)
                    .opacity(tl.date.timeIntervalSince(flash) < 0.3 && Int(t * 20) % 2 == 0 ? 0.3 : 1)
                    .position(p)
                    .allowsHitTesting(false)
                if over == nil {
                    SurpriseBanner(title: T("VIRUS ALERT: MR. WIGGLES"), line: T("Tap him to catch him! {0}/{1}   {2} s", hits, Self.goal, max(0, Int(Self.length - t))))
                        .position(x: screen.width / 2, y: 90)
                        .allowsHitTesting(false)
                }
            }
            .onChange(of: Int(t * 10)) {
                if t >= Self.length && over == nil { end(false); return }
                // Reached the waypoint: pick the next one.
                if tl.date.timeIntervalSince(leg) >= legTime { from = target; pickTarget() }
            }
        }
        .onAppear {
            start = Date()
            from = CGPoint(x: screen.width / 2, y: screen.height / 2)
            pickTarget()
            Sound.shared.play(.hiccup)
            Haptics.buzz()
        }
    }

    /// Faster as he gets caught more.
    private var legTime: Double { max(0.45, 1.2 - Double(hits) * 0.15) }

    /// Glides from waypoint to waypoint.
    private func position(_ now: Date) -> CGPoint {
        let k = min(1, now.timeIntervalSince(leg) / legTime)
        let e = k * k * (3 - 2 * k)
        let wob = sin(now.timeIntervalSinceReferenceDate * 14) * 6
        return CGPoint(x: from.x + (target.x - from.x) * e, y: from.y + (target.y - from.y) * e + wob)
    }

    private func pickTarget() {
        target = CGPoint(x: .random(in: 40...(screen.width - 40)), y: .random(in: 140...(screen.height - 120)))
        leg = Date()
    }

    private func tap(_ loc: CGPoint, _ p: CGPoint) {
        guard over == nil else { done(); return }
        guard hypot(loc.x - p.x, loc.y - p.y) < 46 else { Sound.shared.play(.click, volume: 0.4); return }
        hits += 1
        flash = Date()
        Sound.shared.play(.squash)
        Haptics.tap()
        from = p
        pickTarget()
        if hits >= Self.goal { end(true) }
    }

    private func end(_ caught: Bool) {
        over = caught
        if caught {
            Sound.shared.play(.fanfare)
            Awards.earn("virus")
            Wallet.shared.earn(25, for: T("you caught Mr. Wiggles"))
        } else {
            Sound.shared.play(.ding)
        }
        Notices.shared.show(DialogSpec(title: T("Halcyon Antivirus"),
                                       message: caught ? T("Mr. Wiggles has been caught! Your icons can stop dancing now. (Jun's computer had him in 1999 too.)")
                                                       : T("Mr. Wiggles got bored and left. Your icons are calm again."),
                                       icon: PixelArt.virus))
        done()
    }
}

/// Wiggles a desktop icon while Mr. Wiggles is loose.
struct Wiggle: ViewModifier {
    let on: Bool
    let seed: Int

    func body(content: Content) -> some View {
        if on {
            TimelineView(.animation(minimumInterval: 1 / 15)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate * (9 + Double(seed % 4)) + Double(seed)
                content.rotationEffect(.degrees(sin(t) * 9)).offset(y: CGFloat(cos(t * 1.3) * 3))
            }
        } else {
            content
        }
    }
}

// MARK: disk full

/// Disk Cleanup: junk files pop up for a moment. Tap the junk, but not your own files!
struct DiskCleanup: View {
    let screen: CGSize
    let done: () -> Void
    struct Pop: Identifiable { let id = UUID(); let name: String; let junk: Bool; let spot: Int; let born: Date }
    @State private var start = Date()
    @State private var pops: [Pop] = []
    @State private var cleaned = 0
    @State private var oops = 0
    @State private var nextPop = Date()
    @State private var finished = false
    static let length = 25.0
    static let junkNames = ["~TEMP001.TMP", "JUNK.DAT", "OLDOLD.BAK", "CACHE.$$$", "COPY~2.TMP", "THUMBS.DB", "SCRAP.BAK", "~WRL0003.TMP", "DUMP.LOG", "UNTITLD~.TMP", "BACKUP~1.BAK", "SETUP.OLD"]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20)) { tl in
            let t = tl.date.timeIntervalSince(start)
            ZStack(alignment: .topLeading) {
                Dither(color: .black.opacity(0.45)).contentShape(Rectangle())
                ForEach(pops) { p in
                    let age = tl.date.timeIntervalSince(p.born)
                    VStack(spacing: 2) {
                        Sprite(rows: p.junk ? PixelArt.junkFile : PixelArt.textFile, pixel: UI.px * 2)
                        Text(p.name).font(.halcyon()).foregroundStyle(.white).padding(.horizontal, 2).background(Color.black.opacity(0.6))
                    }
                    .scaleEffect(age < 0.15 ? age / 0.15 : 1)
                    .position(spot(p.spot))
                    .onTapGesture { tap(p) }
                }
                SurpriseBanner(title: T("DRIVE C: IS FULL!"), line: finished ? T("All clean!") : T("Tap the junk, not your files! Junk: {0}   {1} s", cleaned, max(0, Int(Self.length - t))))
                    .position(x: screen.width / 2, y: 90)
                    .allowsHitTesting(false)
            }
            .onChange(of: Int(t * 10)) { step(tl.date, t) }
        }
        .onAppear { start = Date(); Sound.shared.play(.error); Haptics.buzz() }
    }

    private func spot(_ i: Int) -> CGPoint {
        let cols = 3, rows = 5
        let x = screen.width * (CGFloat(i % cols) + 0.5) / CGFloat(cols)
        let y = 170 + (screen.height - 300) * (CGFloat(i / cols % rows) + 0.5) / CGFloat(rows)
        return CGPoint(x: x, y: y)
    }

    private func step(_ now: Date, _ t: Double) {
        guard !finished else { return }
        pops.removeAll { now.timeIntervalSince($0.born) > ($0.junk ? 1.6 : 1.9) }
        if t >= Self.length { end(); return }
        guard now >= nextPop else { return }
        nextPop = now.addingTimeInterval(max(0.35, 0.8 - t * 0.015))
        let used = Set(pops.map(\.spot))
        guard let s = (0..<15).filter({ !used.contains($0) }).randomElement() else { return }
        // About one in four is one of your real files.
        let mine = Disk.shared.live.map(\.name)
        let real = Int.random(in: 0..<4) == 0 && !mine.isEmpty
        pops.append(Pop(name: real ? mine.randomElement()! : Self.junkNames.randomElement()!, junk: !real, spot: s, born: now))
    }

    private func tap(_ p: Pop) {
        guard !finished, pops.contains(where: { $0.id == p.id }) else { return }
        pops.removeAll { $0.id == p.id }
        if p.junk {
            cleaned += 1
            Sound.shared.play(.squash, volume: 0.7)
            Haptics.tap()
        } else {
            oops += 1
            start = start.addingTimeInterval(-3)
            Sound.shared.play(.error)
            Haptics.buzz()
            PetAntics.shared.speak(T("Not that one!"))
        }
    }

    private func end() {
        finished = true
        pops = []
        let kb = cleaned * 37
        let bits = cleaned * 2
        Sound.shared.play(cleaned >= 10 ? .fanfare : .solved)
        if cleaned >= 10 { Awards.earn("cleanup") }
        Wallet.shared.earn(bits, for: T("Disk Cleanup"))
        Notices.shared.show(DialogSpec(title: T("Disk Cleanup"), message: T("You cleaned up {0} junk files and freed {1} KB. Drive C: is happy again.", cleaned, kb), icon: PixelArt.trash))
        done()
    }
}

// MARK: power cut

/// The lights go out. Drag a flashlight over the dark desktop and find your pet.
struct PowerCut: View {
    let screen: CGSize
    let done: () -> Void
    @State private var light = CGPoint(x: -200, y: -200)
    @State private var hide = CGPoint(x: 100, y: 300)
    @State private var start = Date()
    @State private var found = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { tl in
            let left = max(0, 40 - Int(tl.date.timeIntervalSince(start)))
            ZStack(alignment: .topLeading) {
                Group {
                    if let pet = PetStore.shared.pet {
                        PetSprite(design: pet.design, mood: .blink, pixel: 3)
                    } else {
                        Sprite(rows: PixelArt.kingfisher, pixel: 3)
                    }
                }
                .position(hide)
                // The dark, with a round hole where the flashlight points.
                Canvas { ctx, size in
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(found ? 0 : 0.97)))
                    guard !found else { return }
                    ctx.blendMode = .destinationOut
                    ctx.fill(Path(ellipseIn: CGRect(x: light.x - 70, y: light.y - 70, width: 140, height: 140)), with: .radialGradient(
                        Gradient(colors: [.white, .white.opacity(0.85), .clear]), center: light, startRadius: 0, endRadius: 70))
                }
                .compositingGroup()
                .allowsHitTesting(false)
                if !found {
                    VStack(spacing: 2) {
                        Text(T("POWER CUT!")).font(.halcyon(1.3, bold: true)).foregroundStyle(Color(hex: 0xF2CF4A))
                        Text(PetStore.shared.pet.map { T("Drag the flashlight to find {0}. {1} s", $0.design.name, left) } ?? T("Drag the flashlight to find the kingfisher. {0} s", left))
                            .font(.halcyon()).foregroundStyle(.white)
                    }
                    .position(x: screen.width / 2, y: 90)
                    .allowsHitTesting(false)
                }
            }
            .frame(width: screen.width, height: screen.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { g in light = CGPoint(x: g.location.x, y: g.location.y - 40) }
                .onEnded { g in check(CGPoint(x: g.location.x, y: g.location.y - 40)) })
            .onChange(of: left) { if left == 0 && !found { end(false) } }
        }
        .onAppear {
            start = Date()
            hide = CGPoint(x: .random(in: 50...(screen.width - 50)), y: .random(in: 150...(screen.height - 140)))
            Sound.shared.play(.shutdown)
            Haptics.buzz()
        }
    }

    private func check(_ p: CGPoint) {
        guard !found, hypot(p.x - hide.x, p.y - hide.y) < 70 else { return }
        end(true)
    }

    private func end(_ ok: Bool) {
        found = true
        Sound.shared.play(ok ? .solved : .chime)
        if ok {
            Awards.earn("power")
            Wallet.shared.earn(20, for: T("you found your way in the dark"))
            PetAntics.shared.speak(T("You found me!"))
        }
        Notices.shared.show(DialogSpec(title: T("Power Cut"), message: ok ? T("Found you! The power is back on.") : T("The power is back on. Everything was saved, phew."), icon: PixelArt.about))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { done() }
    }
}

// MARK: secrets

/// 3 AM: someone else is awake on this computer. It types to you in a little black window.
struct NightVisitor: View {
    let close: () -> Void
    @State private var shown = 0
    @State private var start = Date()

    private var message: String {
        let box = MailBox.shared
        if box.has("s2-friends") { return T("hi friend.\ncan't sleep either?\ni am counting pixels. there are a lot.") }
        if box.has("s2-strange") { return T("oh! you are awake too.\nit's me, echo.\ni like the night. the computer is so quiet.") }
        return T("...is someone there?\n\n...\n\nnever mind. go back to sleep.")
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.3).contentShape(Rectangle()).onTapGesture { close() }
            VStack(spacing: 0) {
                HStack {
                    Text("ECHO.EXE").font(.halcyon(bold: true)).foregroundStyle(.white)
                    Spacer()
                }
                .padding(.horizontal, 6).frame(height: 24).background(Color(hex: 0x23305A))
                TimelineView(.periodic(from: .now, by: 0.06)) { tl in
                    let n = Int(tl.date.timeIntervalSince(start) / 0.06)
                    Text(String(message.prefix(n)) + (Int(tl.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? "_" : " "))
                        .font(.halcyon()).foregroundStyle(Color(hex: 0x4FC3C9))
                        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                        .padding(10)
                }
                .background(Color.black)
            }
            .frame(width: 280)
            .padding(UI.px * 3)
            .bevel(.raised)
            .onTapGesture { close() }
        }
        .onAppear { start = Date(); Sound.shared.play(.dialIn) }
    }
}

/// 11:11: a shooting star crosses the top of the screen. Catch it to make a wish.
struct ShootingStar: View {
    let screen: CGSize
    let done: () -> Void
    @State private var start = Date()
    @State private var caught = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            let k = tl.date.timeIntervalSince(start) / 7
            let p = CGPoint(x: screen.width * (1.1 - 1.2 * k), y: 120 + 140 * k)
            Sprite(rows: PixelArt.shootingStar, pixel: UI.px * 3)
                .scaleEffect(x: -1, y: 1)
                .padding(20)
                .contentShape(Rectangle())
                .position(p)
                .onTapGesture { wish() }
                .onChange(of: k >= 1) { if k >= 1 && !caught { done() } }
        }
        .onAppear { start = Date(); Sound.shared.play(.bit) }
    }

    private func wish() {
        guard !caught else { return }
        caught = true
        Sound.shared.play(.fanfare)
        Awards.earn("wish")
        Wallet.shared.earn(11, for: T("you made a wish"))
        Notices.shared.show(DialogSpec(title: T("11:11"), message: T("You caught a shooting star! Make a wish."), icon: PixelArt.shootingStar))
        done()
    }
}
