import SwiftUI

extension PetDesign {
    static func random() -> PetDesign {
        PetDesign(body: .random(in: 0..<PetArt.bodies.count), color: .random(in: 0..<PetArt.colors.count),
                  eyes: .random(in: 0..<PetArt.eyes.count), hat: PetArt.availableHats.randomElement() ?? 0,
                  pattern: .random(in: 0..<PetArt.patterns.count), blush: Bool.random(),
                  name: ["Kiki", "Momo", "Bean", "Pip", "Mochi", "Tofu", "Lulu", "Byte", "Nori", "Sunny"].randomElement()!)
    }
}

extension PetArt {
    /// The hats the designer offers: the six built-in ones plus any that came in the mail.
    static var availableHats: [Int] { Array(0..<Hat.builtIn) + Prefs.shared.hats.filter { $0 < hats.count }.sorted() }
}

final class PetStore: ObservableObject {
    static let shared = PetStore()
    @Published private(set) var pet: Pet?
    /// Set when the pet just levelled up, so the room can celebrate.
    @Published var levelUp: Int?
    private var timer: Timer?

    private init() {
        PetVault.migrateFromAppSettings()
        pet = PetVault.load()
        if pet != nil { tick() }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in self?.tick() }
    }

    /// The Home Screen widget may have fed the pet while Halcyon was in the background.
    func reload() {
        pet = PetVault.load()
    }

    /// How fast needs drop (Pet > Care): half speed on Easy, 1.6× on Hard.
    static var pace: Double { Prefs.shared.difficulty("pet").pick(0.5, 1.0, 1.6) }

    private func save() {
        PetVault.save(pet, pace: Self.pace)
    }

    /// Care was changed: from now on the widget must age the pet at the new speed too.
    func paceChanged() { save() }

    /// Lets time pass: needs drift per hour, sleep restores energy.
    func tick(_ now: Date = Date()) {
        // The Home Screen widget may have fed or played with the pet since; its copy is newer.
        if let shared = PetVault.load(), shared.last > (pet?.last ?? .distantPast) { pet = shared }
        guard var p = pet else { return }
        Pet.age(&p, to: now, pace: Self.pace)
        pet = p
        save()
    }

    private func change(xp: Int = 0, _ f: (inout Pet) -> Void) {
        tick()
        guard var p = pet else { return }
        let before = p.level
        f(&p)
        p.xp += xp
        p.clampNeeds()
        pet = p
        if p.level > before { levelUp = p.level }
        if p.level >= 6 { Awards.earn("pet-grown") }
        save()
    }

    /// Feeding and playing follow the shared rules in Pet (the widget uses them too).
    private func care(_ f: (inout Pet) -> PetCare) -> PetCare {
        tick()
        guard var p = pet else { return .ok }
        let before = p.level
        let result = f(&p)
        guard result == .ok else { return result }
        pet = p
        if p.level > before { levelUp = p.level }
        if p.level >= 6 { Awards.earn("pet-grown") }
        save()
        return .ok
    }

    func hatch(_ d: PetDesign) {
        pet = Pet(design: d)
        save()
        Goals.done("pet")
    }

    func redesign(_ d: PetDesign) { change { $0.design = d } }
    func goodbye() {
        pet = nil
        save()
        PetAntics.shared.reset()
    }

    typealias Result = PetCare

    func feed(_ i: Int) -> Result { care { $0.feed(i) } }
    func play() -> Result { care { $0.play() } }

    func bath() -> Result {
        guard let p = pet else { return .ok }
        if p.asleep { return .asleep }
        change(xp: 4) { $0.clean = 100; $0.fun -= 3 }
        return .ok
    }

    func pat() { change(xp: 1) { $0.fun += 3 } }
    /// A Golden Snack from the Store: full tummy, extra experience.
    func golden() -> Bool {
        guard Wallet.shared.use("snack-gold") else { return false }
        change(xp: 20) { $0.food = 100; $0.fun += 10 }
        return true
    }
    /// Toys make play and baths a little better.
    func toyBonus(_ toy: String) { if Wallet.shared.has(toy) { change { $0.fun += 8 } } }
    /// A hat from the mail goes straight on.
    func wear(hat: Int) { change { $0.design.hat = hat } }
    /// A Halcyon Snack from the mail: always welcome, even when full.
    func treat() { change(xp: 4) { $0.food += 30; $0.fun += 8 } }
    func toggleSleep() { change { $0.asleep.toggle() } }
}

// MARK: - the Pixel Pet window

struct PixelPetView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var store = PetStore.shared
    @ObservedObject private var trips = PetTrips.shared
    @State private var designing: PetDesign?
    @State private var hatching: (design: PetDesign, start: Date)?
    @State private var dialog: DialogSpec?

    var body: some View {
        MenuHost(menus: menus) {
            Group {
                if let h = hatching {
                    HatchScene(design: h.design, start: h.start) {
                        store.hatch(h.design)
                        hatching = nil
                        askAboutReminders()
                    }
                } else if let d = designing ?? (store.pet == nil ? PetDesign.random() : nil) {
                    PetDesigner(design: d, isNew: store.pet == nil, done: { finished in
                        if store.pet == nil { hatching = (finished, Date()) } else { store.redesign(finished) }
                        designing = nil
                    }, cancel: store.pet == nil ? nil : { designing = nil })
                } else if store.pet != nil {
                    PetRoom(win: win)
                }
            }
            .padding(6)
        }
        .dialog($dialog)
        .onAppear { win.title = store.pet.map { "\($0.design.name) - \(T("Pixel Pet"))" } ?? T("Pixel Pet") }
        .onChange(of: store.pet?.design.name) { win.title = store.pet.map { "\($0.design.name) - \(T("Pixel Pet"))" } ?? T("Pixel Pet") }
    }

    /// Once, right after the first egg hatches: may the pet send one reminder a day?
    private func askAboutReminders() {
        guard !prefs.remindersAsked, let pet = store.pet else { return }
        prefs.remindersAsked = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            dialog = DialogSpec(title: T("Pixel Pet"), message: T("Can {0} send you one reminder a day, when it gets hungry or a letter arrives? Never at night.", pet.design.name),
                                icon: PixelArt.pet, buttons: [T("Yes, please"), T("No, thanks")]) { i, _ in
                if i == 0 { Reminders.ask { ok in prefs.reminders = ok } }
            }
        }
    }

    private var menus: [MenuSpec] {
        [
            MenuSpec(title: T("Pet"), items: [
                // While the pet is away on a visit, it can't be changed or traded for a new egg:
                // the visit (and its souvenir) belongs to the pet that left.
                MenuItem(title: T("Change Look\u{2026}"), enabled: store.pet != nil && hatching == nil && !trips.isAway) { designing = store.pet?.design },
                MenuItem(title: T("Walk on Desktop"), checked: prefs.petWalks) { prefs.petWalks.toggle() },
                MenuItem(title: T("Put on Home Screen\u{2026}")) {
                    dialog = DialogSpec(title: T("Pixel Pet"), message: WidgetTip.message(pet: store.pet?.design.name), icon: PixelArt.pet)
                },
                MenuItem(title: T("Holiday Hats"), checked: prefs.holidayHats) { prefs.holidayHats.toggle() },
                MenuItem(title: T("Share ID Card\u{2026}"), enabled: store.pet != nil) { if let p = store.pet { Share.petCard(p) } },
                MenuItem(title: T("Send on a Visit\u{2026}"), enabled: store.pet != nil && !trips.isAway) {
                    guard let p = store.pet else { return }
                    dialog = DialogSpec(title: T("Pixel Pet"), message: T("Send {0} to visit a friend? Pick a friend in the next screen. {0} will be away for half an hour and bring back a souvenir.", p.design.name),
                                        icon: PixelArt.suitcase, buttons: [T("Choose Friend"), T("Cancel")]) { i, _ in
                        if i == 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { trips.sendVisit(p) } }
                    }
                },
                MenuItem(title: T("Trip Diary"), enabled: store.pet.flatMap { PetTrips.diaryFile($0.design.name) } != nil) {
                    if let p = store.pet, let f = PetTrips.diaryFile(p.design.name) { desk.open(.notepad, file: f.id) }
                },
                .divider,
            ] + Difficulty.allCases.map { d in
                MenuItem(title: T("Care: {0}", d.name), checked: prefs.difficulty("pet") == d) {
                    store.tick()
                    prefs.setDifficulty(d, "pet")
                    store.paceChanged()
                }
            } + [
                .divider,
                MenuItem(title: T("New Egg\u{2026}"), enabled: store.pet != nil && hatching == nil && !trips.isAway) {
                    let name = store.pet?.design.name ?? ""
                    dialog = DialogSpec(title: T("Pixel Pet"), message: T("{0} will move to the Pet Farm, where it can run all day. Start a new egg?", name),
                                        icon: PixelArt.pet, buttons: [T("New Egg"), T("Cancel")]) { i, _ in
                        if i == 0 { store.goodbye(); designing = PetDesign.random() }
                    }
                },
            ]),
            MenuSpec(title: T("Help"), items: [
                MenuItem(title: T("How to Care")) {
                    dialog = DialogSpec(title: T("Pixel Pet"), message: T("Feed your pet, play with it, give it baths and let it sleep. Tap it to give it a pat.\n\nIts needs change slowly, even while Halcyon is closed. Good care earns levels, and your pet grows bigger at levels 3 and 6."), icon: PixelArt.pet)
                },
            ]),
        ]
    }
}

// MARK: - designer

struct PetDesigner: View {
    @State var design: PetDesign
    let isNew: Bool
    let done: (PetDesign) -> Void
    let cancel: (() -> Void)?
    @FocusState private var naming: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text(isNew ? T("Design your pet") : T("Change your pet's look")).font(.halcyon(1.25, bold: true)).foregroundStyle(UI.ink)
            ZStack {
                RoomBackdrop(night: false, dim: false)
                TimelineView(.periodic(from: .now, by: 0.5)) { tl in
                    let bob = Int(tl.date.timeIntervalSinceReferenceDate * 2) % 2
                    PetSprite(design: design, mood: bob == 0 ? .normal : .happy, pixel: 6)
                        .offset(y: CGFloat(bob) * -3)
                }
                .offset(y: 8)
            }
            .frame(height: 150)
            .clipped()
            .overlay(BevelBorder(style: .sunken))

            VStack(spacing: 5) {
                picker(T("Body"), T(PetArt.bodies[design.body].name)) { design.body = ($0 + design.body + PetArt.bodies.count) % PetArt.bodies.count }
                picker(T("Eyes"), T(PetArt.eyes[design.eyes].name)) { design.eyes = ($0 + design.eyes + PetArt.eyes.count) % PetArt.eyes.count }
                picker(T("Hat"), T(PetArt.hats[design.hat % PetArt.hats.count].name)) { step in
                    let list = PetArt.availableHats
                    let i = list.firstIndex(of: design.hat) ?? 0
                    design.hat = list[(i + step + list.count) % list.count]
                }
                picker(T("Markings"), T(PetArt.patterns[design.pattern])) { design.pattern = ($0 + design.pattern + PetArt.patterns.count) % PetArt.patterns.count }
                HStack(spacing: 4) {
                    Text(T("Color")).font(.halcyon()).foregroundStyle(UI.ink).frame(width: 64, alignment: .leading)
                    ForEach(PetArt.colors.indices, id: \.self) { i in
                        Color(hex: PetArt.colors[i].body)
                            .frame(width: 22, height: 20)
                            .overlay(BevelBorder(style: .sunken))
                            .overlay { if design.color == i { Rectangle().stroke(UI.ink, lineWidth: UI.px).padding(-UI.px) } }
                            .onTapGesture { design.color = i; Sound.shared.play(.click, volume: 0.5) }
                    }
                    Spacer(minLength: 0)
                }
                HStack {
                    Text(T("Name")).font(.halcyon()).foregroundStyle(UI.ink).frame(width: 64, alignment: .leading)
                    TextField("", text: $design.name)
                        .font(.halcyon())
                        .foregroundStyle(UI.ink)
                        .autocorrectionDisabled()
                        .focused($naming)
                        .submitLabel(.done)
                        .padding(.horizontal, 6)
                        .frame(height: 26)
                        .bevel(.sunken, fill: UI.paper)
                        .onChange(of: design.name) { if design.name.count > 12 { design.name = String(design.name.prefix(12)) } }
                    RetroCheckbox(label: T("Blush"), on: $design.blush)
                }
            }
            HStack(spacing: 6) {
                Button(T("Random")) { let n = design.name; design = .random(); if !isNew { design.name = n }; Sound.shared.play(.click) }
                if let c = cancel { Button(T("Cancel")) { c() } }
                Spacer()
                Button(isNew ? T("Hatch!") : T("Save")) {
                    naming = false
                    if design.name.trimmingCharacters(in: .whitespaces).isEmpty { design.name = "Kiki" }
                    done(design)
                }
                .buttonStyle(.retro(bold: true, minWidth: 80))
            }
            .buttonStyle(.retro)
            Spacer(minLength: 0)
        }
    }

    private func picker(_ label: String, _ value: String, step: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(label).font(.halcyon()).foregroundStyle(UI.ink).frame(width: 64, alignment: .leading)
            Button(T("\u{2190}")) { step(-1); Sound.shared.play(.click, volume: 0.5) }.buttonStyle(.retro)
            Text(value).font(.halcyon(bold: true)).foregroundStyle(UI.ink).frame(maxWidth: .infinity)
                .frame(height: 26).bevel(.sunken, fill: UI.paper)
            Button(T("\u{2192}")) { step(1); Sound.shared.play(.click, volume: 0.5) }.buttonStyle(.retro)
        }
    }
}

/// The egg wobbles, cracks, and out pops your pet.
struct HatchScene: View {
    let design: PetDesign
    let start: Date
    let done: () -> Void

    var body: some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSince(start)
            Canvas { ctx, size in
                let p: CGFloat = 7
                let c = PetArt.colors[design.color % PetArt.colors.count]
                let ex = size.width / 2 - 6 * p, ey = size.height / 2 - 7 * p
                if t < 2.6 {
                    let wob = t < 2.2 ? sin(t * (8 + t * 6)) * min(1, t) * 0.18 : 0
                    var e = ctx
                    e.translateBy(x: size.width / 2, y: ey + 14 * p)
                    e.rotate(by: .radians(wob))
                    e.translateBy(x: -size.width / 2, y: -(ey + 14 * p))
                    for (y, row) in PetArt.egg.enumerated() {
                        for (x, ch) in row.enumerated() where ch != "." {
                            let col: Color = ch == "S" ? Color(hex: c.body) : ch == "w" ? .white : UI.ink
                            e.fill(Path(CGRect(x: ex + CGFloat(x) * p, y: ey + CGFloat(y) * p, width: p, height: p)), with: .color(col))
                        }
                    }
                    if t > 1.2 {
                        var crack = Path()
                        crack.move(to: CGPoint(x: ex + 3 * p, y: ey + 6 * p))
                        for (i, x) in [4, 5, 6, 7, 8, 9].enumerated() {
                            crack.addLine(to: CGPoint(x: ex + CGFloat(x) * p, y: ey + CGFloat(i % 2 == 0 ? 7 : 6) * p))
                        }
                        e.stroke(crack, with: .color(UI.ink), lineWidth: p * 0.6)
                    }
                } else {
                    let k = min(1, (t - 2.6) / 0.35)
                    let px = 6 * (0.6 + 0.4 * k)
                    PetArt.draw(design, .happy, in: ctx, at: CGPoint(x: size.width / 2 - 8 * px, y: size.height / 2 - 10 * px - CGFloat(sin(k * .pi)) * 14), pixel: px)
                    for i in 0..<5 {
                        let a = Double(i) / 5 * 2 * .pi
                        let r = 40 + (t - 2.6) * 60
                        drawSprite(PetArt.heart, ctx, CGPoint(x: size.width / 2 + cos(a) * r, y: size.height / 2 - 20 + sin(a) * r * 0.6), 3, opacity: max(0, 1 - (t - 2.6) / 1.2))
                    }
                    ctx.draw(Text(T("Hi! I'm {0}!", design.name)).font(.halcyon(1.25, bold: true)).foregroundStyle(UI.ink),
                             at: CGPoint(x: size.width / 2, y: size.height - 40))
                }
            }
            .onChange(of: t > 4.2) { if t > 4.2 { done() } }
        }
        .background(RoomBackdrop(night: false, dim: false))
        .overlay(BevelBorder(style: .sunken))
        .onAppear {
            Sound.shared.play(.seek)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { Sound.shared.play(.push) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { Sound.shared.play(.solved) }
        }
    }
}

func drawSprite(_ rows: [String], _ ctx: GraphicsContext, _ center: CGPoint, _ p: CGFloat, opacity: Double = 1) {
    let w = CGFloat(rows.map(\.count).max() ?? 0) * p, h = CGFloat(rows.count) * p
    for (y, row) in rows.enumerated() {
        for (x, ch) in row.enumerated() {
            guard let c = PixelArt.palette[ch] else { continue }
            ctx.fill(Path(CGRect(x: center.x - w / 2 + CGFloat(x) * p, y: center.y - h / 2 + CGFloat(y) * p, width: p + 0.01, height: p + 0.01)),
                     with: .color(c.opacity(opacity)))
        }
    }
}

/// A cosy pixel room: striped wall, a window that shows the real time of day, a wooden floor.
struct RoomBackdrop: View {
    let night: Bool
    let dim: Bool

    var body: some View {
        Canvas { ctx, size in
            let floorY = (size.height * 0.68).rounded()
            ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: floorY)), with: .color(Color(hex: night ? 0x9FC2BE : 0xD7EEE9)))
            var x: CGFloat = 0
            while x < size.width {
                ctx.fill(Path(CGRect(x: x, y: 0, width: 8, height: floorY)), with: .color(Color(hex: night ? 0x93B6B2 : 0xC6E4DE)))
                x += 20
            }
            let win = CGRect(x: 18, y: 16, width: 64, height: 50)
            ctx.fill(Path(win.insetBy(dx: -4, dy: -4)), with: .color(UI.ink))
            ctx.fill(Path(win.insetBy(dx: -2, dy: -2)), with: .color(.white))
            ctx.fill(Path(win), with: .color(Color(hex: night ? 0x23255A : 0x9CC8F2)))
            if night {
                drawSprite(["..kk", ".kYk", "kYk.", "kYk.", ".kYk", "..kk"], ctx, CGPoint(x: win.minX + 18, y: win.minY + 16), 2.5)
                for (sx, sy) in [(44, 10), (54, 30), (30, 38), (58, 14)] { ctx.fill(Path(CGRect(x: win.minX + CGFloat(sx), y: win.minY + CGFloat(sy), width: 2.5, height: 2.5)), with: .color(.white)) }
            } else {
                drawSprite(["..www...", ".wwwwww.", "wwwwwwww"], ctx, CGPoint(x: win.minX + 34, y: win.minY + 18), 3)
            }
            ctx.fill(Path(CGRect(x: win.midX - 1, y: win.minY, width: 2, height: win.height)), with: .color(.white))
            ctx.fill(Path(CGRect(x: win.minX, y: win.midY - 1, width: win.width, height: 2)), with: .color(.white))

            ctx.fill(Path(CGRect(x: 0, y: floorY, width: size.width, height: size.height - floorY)), with: .color(Color(hex: 0xC89A6A)))
            var y = floorY + 12
            while y < size.height {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 2)), with: .color(Color(hex: 0xA87A4E)))
                y += 14
            }
            ctx.fill(Path(CGRect(x: 0, y: floorY, width: size.width, height: 3)), with: .color(Color(hex: 0x8A5A2B)))
            ctx.fill(Path(ellipseIn: CGRect(x: size.width / 2 - 70, y: floorY + 16, width: 140, height: 30)), with: .color(Color(hex: 0xF2A6BE).opacity(0.75)))
            if dim { ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x0B1030).opacity(0.5))) }
        }
    }
}

// MARK: - the room where you care for your pet

final class RoomModel: ObservableObject {
    /// `eat(-1)` is the Golden Snack, which isn't one of PetArt.foods.
    enum Action { case eat(Int), play, bath, pat, refuse, levelUp }
    @Published var action: (kind: Action, start: Date)?
    @Published var say: (text: String, until: Date)?
    @Published var tray = false

    func run(_ a: Action, _ say: String? = nil) {
        action = (a, Date())
        if let s = say { self.say = (s, Date().addingTimeInterval(2.2)) }
    }
}

struct PetRoom: View {
    @ObservedObject var win: WindowModel
    @ObservedObject private var store = PetStore.shared
    @ObservedObject private var trips = PetTrips.shared
    @ObservedObject private var wallet = Wallet.shared
    @StateObject private var room = RoomModel()

    var body: some View {
        if let pet = store.pet, let back = trips.awayUntil, back > Date() {
            // Off visiting a friend: an empty room and a note on the door.
            VStack(spacing: 10) {
                ZStack {
                    RoomBackdrop(night: false, dim: true)
                    VStack(spacing: 8) {
                        Sprite(rows: PixelArt.suitcase, pixel: 4)
                        Text(T("{0} is visiting a friend.", pet.design.name)).font(.halcyon(1.2, bold: true)).foregroundStyle(.white)
                        Text(T("Back at {0}, with a souvenir.", formatDate(back, "jmm"))).font(.halcyon()).foregroundStyle(.white)
                    }
                    .shadow(color: .black, radius: 0, x: 1, y: 1)
                }
                .frame(maxHeight: .infinity)
                .clipped()
                .overlay(BevelBorder(style: .sunken))
            }
        } else if let pet = store.pet {
            VStack(spacing: 6) {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: win.minimized)) { tl in
                    PetScene(pet: pet, room: room, now: tl.date)
                }
                .frame(minHeight: 220, maxHeight: .infinity)
                .clipped()
                .overlay(BevelBorder(style: .sunken))
                .contentShape(Rectangle())
                .onTapGesture { patted() }

                status(pet)
                if room.tray { foodTray } else { stats(pet) }
                buttons(pet)
            }
            .onChange(of: store.levelUp) {
                if let l = store.levelUp {
                    room.run(.levelUp, l == 3 || l == 6 ? T("Level {0}! I grew!", l) : T("Level {0}!", l))
                    Sound.shared.play(.fanfare)
                    store.levelUp = nil
                }
            }
        }
    }

    private func status(_ p: Pet) -> some View {
        HStack {
            Text(p.design.name).font(.halcyon(1.25, bold: true))
            Spacer()
            Text(T("Lv {0} \u{00b7} {1} \u{00b7} {2}", p.level, p.stage, dayCount(p.days))).font(.halcyon())
        }
        .foregroundStyle(UI.ink)
        .padding(.horizontal, 4)
    }

    private func stats(_ p: Pet) -> some View {
        let rows: [(String, Double)] = [(T("Food"), p.food), (T("Fun"), p.fun), (T("Energy"), p.energy), (T("Clean"), p.clean)]
        return Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 5) {
            ForEach(rows.indices, id: \.self) { i in
                GridRow {
                    Sprite(rows: PetArt.statIcons[i], pixel: 2)
                    Text(rows[i].0).font(.halcyon()).foregroundStyle(UI.ink)
                    HStack(spacing: 2) {
                        ForEach(0..<10, id: \.self) { k in
                            let on = Double(k) < (rows[i].1 / 10).rounded(.up)
                            Rectangle().fill(on ? (rows[i].1 < 30 ? Color(hex: 0xC8402E) : UI.teal) : Color.clear)
                                .frame(width: 14, height: 12)
                        }
                    }
                    .padding(2)
                    .bevel(.sunken, fill: UI.paper)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 112)
    }

    private var foodTray: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: wallet.count("snack-gold") > 0 ? 4 : 3), spacing: 6) {
            ForEach(PetArt.foods.indices, id: \.self) { i in
                Button { feed(i) } label: {
                    VStack(spacing: 3) {
                        Sprite(rows: PetArt.foods[i].sprite, pixel: 3)
                        Text(T(PetArt.foods[i].name)).font(.halcyon()).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.retro)
            }
            if wallet.count("snack-gold") > 0 {
                Button { goldenSnack() } label: {
                    VStack(spacing: 3) {
                        Sprite(rows: PixelArt.goldSnack, pixel: 3)
                        Text("\u{00d7}\(wallet.count("snack-gold"))").font(.halcyon(bold: true)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.retro)
            }
        }
        .frame(height: 112)
    }

    private func buttons(_ p: Pet) -> some View {
        HStack(spacing: 5) {
            Button(room.tray ? T("Close") : T("Feed")) { room.tray.toggle(); Sound.shared.play(.click) }
            Button(T("Play")) { play() }
            Button(T("Bath")) { bath() }
            Button(p.asleep ? T("Wake") : T("Sleep")) {
                store.toggleSleep()
                room.tray = false
                room.say = (p.asleep ? T("Good morning!") : T("Good night!"), Date().addingTimeInterval(1.8))
                Sound.shared.play(p.asleep ? .pickup : .minimize)
            }
        }
        .buttonStyle(.retro(minWidth: 70))
    }

    private func reply(_ r: PetStore.Result) -> Bool {
        switch r {
        case .ok: return true
        case .full: room.run(.refuse, T("I'm full!")); Sound.shared.play(.error, volume: 0.4)
        case .sleepy: room.run(.refuse, T("Too sleepy\u{2026}")); Sound.shared.play(.error, volume: 0.4)
        case .asleep: room.say = (T("Zzz\u{2026}"), Date().addingTimeInterval(1.5))
        }
        return false
    }

    private func feed(_ i: Int) {
        guard reply(store.feed(i)) else { return }
        room.run(.eat(i), [T("Yum!"), T("Tasty!"), T("Nom nom!")].randomElement()!)
        room.tray = false
        Sound.shared.play(.coin)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { Sound.shared.play(.step) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { Sound.shared.play(.step) }
    }

    private func play() {
        guard reply(store.play()) else { return }
        store.toyBonus("toy-ball")
        room.run(.play, wallet.has("toy-ball") ? T("My bouncy ball!") : T("Wheee!"))
        Sound.shared.play(.hit)
    }

    private func bath() {
        guard reply(store.bath()) else { return }
        store.toyBonus("toy-duck")
        room.run(.bath, wallet.has("toy-duck") ? T("Squeak squeak!") : T("So fresh!"))
        Sound.shared.play(.splash)
    }

    private func goldenSnack() {
        guard let p = store.pet else { return }
        if p.asleep { room.say = (T("Zzz\u{2026}"), Date().addingTimeInterval(1.5)); return }
        guard store.golden() else { return }
        room.run(.eat(-1), T("GOLDEN!"))
        room.tray = false
        Sound.shared.play(.fanfare)
    }

    private func patted() {
        guard let p = store.pet, !p.asleep else { return }
        if case .some(.pat) = room.action?.kind, Date().timeIntervalSince(room.action!.start) < 1 { return }
        store.pat()
        room.run(.pat)
        Sound.shared.play(.pickup, volume: 0.6)
    }
}

/// Draws one frame of the room, the pet and whatever it is doing.
struct PetScene: View {
    let pet: Pet
    @ObservedObject var room: RoomModel
    let now: Date

    var body: some View {
        let hour = Calendar.current.component(.hour, from: now)
        let night = hour < 6 || hour >= 19
        Canvas { ctx, size in
            let t = now.timeIntervalSinceReferenceDate
            let since = room.action.map { now.timeIntervalSince($0.start) } ?? 99
            let px = (6 * pet.pixelScale * 3).rounded() / 3
            let floorY = (size.height * 0.68).rounded()
            var cx = size.width / 2
            let feetY = floorY + 22
            var mood: PetMood = pet.asleep ? .sleep : (pet.need != nil ? .sad : .normal)
            if !pet.asleep, t.truncatingRemainder(dividingBy: 4) < 0.15 { mood = .blink }
            var bob = CGFloat(Int(t * 2) % 2) * px * 0.5

            // Toys from the Store live on the floor.
            let w = Wallet.shared
            if w.has("toy-yarn") { drawSprite(PixelArt.yarn, ctx, CGPoint(x: size.width * 0.14, y: feetY - 10), 3) }
            if w.has("toy-duck") { drawSprite(PixelArt.duck, ctx, CGPoint(x: size.width * 0.86, y: feetY - 10), 3) }
            if w.has("toy-ball") && !(room.action.map { if case .play = $0.kind { return since < 2.4 } else { return false } } ?? false) {
                drawSprite(PetArt.ball, ctx, CGPoint(x: size.width * 0.74, y: feetY - 2), 3)
            }

            // Dancing to whatever Tune Box is playing.
            var flipped = false
            if let b = TuneBeat.beat(now), !pet.asleep, room.action == nil || since > 2.5 {
                mood = .happy
                bob = abs(sin(b * .pi)) * 16
                flipped = Int(b) % 2 == 1
                for i in 0..<2 {
                    let k = (b / 2 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                    drawSprite(["..kk", "..kk", "..k.", "kkk.", "kkk."], ctx, CGPoint(x: cx + (i == 0 ? -40 : 44), y: feetY - 20 * px - k * 40), 3, opacity: 1 - k)
                }
            }

            if let a = room.action, !pet.asleep {
                switch a.kind {
                case .eat(let f):
                    if since < 1.6 {
                        mood = Int(since * 6) % 2 == 0 ? .eat : .happy
                        let left = max(0, 1 - floor(since / 0.5) / 3)
                        if left > 0 {
                            let food = f < 0 ? PixelArt.goldSnack : PetArt.foods[f].sprite
                            drawSprite(Array(food.map { String($0.prefix(Int((8 * left).rounded()))) }), ctx,
                                       CGPoint(x: cx + 9 * px, y: feetY - 5 * px), 3)
                        }
                    }
                case .play:
                    if since < 2.4 {
                        mood = .happy
                        let k = since / 2.4
                        let bx = size.width * 0.15 + size.width * 0.7 * (k < 0.5 ? k * 2 : 2 - k * 2)
                        let by = feetY - 8 - abs(sin(k * .pi * 4)) * 60
                        drawSprite(PetArt.ball, ctx, CGPoint(x: bx, y: by), 3)
                        bob = abs(sin(since * .pi * 2.5)) * 22
                        cx += sin(since * .pi) * 10
                    }
                case .bath:
                    if since < 2.2 {
                        mood = .happy
                        for i in 0..<9 {
                            let ph = Double(i) * 0.7
                            let r = 4 + Double(i % 3) * 3
                            let x = cx + cos(ph + since * 2) * Double(30 + i * 4)
                            let y = feetY - 20 - (since * 60 + Double(i) * 18).truncatingRemainder(dividingBy: 110)
                            ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(0.9)), lineWidth: 2)
                        }
                    }
                case .pat, .levelUp:
                    if since < 1.4 { mood = .happy; bob = abs(sin(since * .pi * 3)) * 10 }
                case .refuse:
                    if since < 0.8 { cx += sin(since * 40) * 4 }
                }
            }

            // Hearts float up after pats, play and level-ups.
            if let a = room.action, since < 1.4 {
                switch a.kind {
                case .pat, .play, .levelUp:
                    for i in 0..<3 {
                        let y = feetY - 20 * px - since * 50 - Double(i) * 10
                        drawSprite(PetArt.heart, ctx, CGPoint(x: cx + Double(i - 1) * 26, y: y), 3, opacity: max(0, 1 - since / 1.4))
                    }
                default: break
                }
            }

            ctx.fill(Path(ellipseIn: CGRect(x: cx - 6 * px, y: feetY - 2, width: 12 * px, height: 6)), with: .color(.black.opacity(0.15)))
            PetArt.draw(Holiday.dress(pet.design), mood, in: ctx, at: CGPoint(x: (cx - 8 * px).rounded(), y: (feetY - 20 * px - bob).rounded()), pixel: px, flip: flipped)

            if pet.clean < 30 && !pet.asleep {
                for side in [-1.0, 1.0] {
                    var p = Path()
                    let x0 = cx + side * 9 * px
                    for k in 0..<5 {
                        let pt = CGPoint(x: x0 + sin(t * 3 + Double(k)) * 3, y: feetY - 14 * px + Double(k) * 5)
                        if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                    }
                    ctx.stroke(p, with: .color(Color(hex: 0x6E706C)), lineWidth: 2)
                }
            }
            if pet.asleep {
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x0B1030).opacity(0.45)))
                for i in 0..<3 {
                    let k = (t * 0.5 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                    // Quarter steps: every distinct size is a new font, and fonts are cached for good.
                    ctx.draw(Text(T("z")).font(.halcyon(1 + (k * 4).rounded(.down) / 4, bold: true)).foregroundStyle(.white.opacity(1 - k)),
                             at: CGPoint(x: cx + 40 + k * 30, y: feetY - 20 * px - k * 40))
                }
            } else if room.action == nil || since > 2.5, let need = pet.need {
                // A thought bubble with what it would like.
                let bc = CGPoint(x: cx + 13 * px, y: feetY - 22 * px)
                ctx.fill(Path(ellipseIn: CGRect(x: bc.x - 18, y: bc.y - 16, width: 36, height: 32)), with: .color(.white))
                ctx.stroke(Path(ellipseIn: CGRect(x: bc.x - 18, y: bc.y - 16, width: 36, height: 32)), with: .color(UI.ink), lineWidth: 1.5)
                ctx.fill(Path(ellipseIn: CGRect(x: bc.x - 20, y: bc.y + 14, width: 7, height: 7)), with: .color(.white))
                drawSprite(PetArt.statIcons[need], ctx, bc, 2.5)
            }

            if let s = room.say, s.until > now {
                let text = ctx.resolve(Text(s.text).font(.halcyon(bold: true)).foregroundStyle(UI.ink))
                let ts = text.measure(in: CGSize(width: 200, height: 40))
                let box = CGRect(x: cx - ts.width / 2 - 8, y: feetY - 20 * px - bob - ts.height - 22, width: ts.width + 16, height: ts.height + 10)
                ctx.fill(Path(box), with: .color(.white))
                ctx.stroke(Path(box), with: .color(UI.ink), lineWidth: 1.5)
                ctx.draw(text, at: CGPoint(x: box.midX, y: box.midY))
            }
        }
        .background(RoomBackdrop(night: night, dim: false))
    }
}

// MARK: - the pet strolls along the top of the taskbar

final class WalkerModel: ObservableObject {
    var x: CGFloat = 80
    var dir: CGFloat = 1
    var restUntil = 0.0
    var nextRest = Date().timeIntervalSinceReferenceDate + 6
    var last: Double?
    var hearts = 0.0
    var lastPat = 0.0
    /// Height above the taskbar: more than 0 while jumping or napping on a window.
    var height: CGFloat = 0
    /// Next bit of mischief (a nap on a window, or hiding in the Trash).
    var nextAntic = Date().timeIntervalSinceReferenceDate + (Prefs.flag("antics") || Prefs.flag("sneak") ? 4 : Double.random(in: 35...70))
    var jump: (fromX: CGFloat, fromH: CGFloat, toX: CGFloat, toH: CGFloat, start: Double, dur: Double)?
    var perch: (win: UUID, frame: CGRect, dx: CGFloat, until: Double)?
    var sneaking = false
    /// In its room while the Pixel Pet window is open: it can't be on the taskbar too.
    var inRoom = false
    /// Seconds until the walker needs drawing again; step() sets it from what the pet is doing.
    var pace = 1.0 / 12

    var nextFrame: Double {
        // Hearts float up after a pat, whatever the pet is doing.
        let p = Date().timeIntervalSinceReferenceDate < hearts ? min(pace, 1.0 / 12) : pace
        return Pace.calm ? max(p, 0.2) : p
    }
}

struct PetWalker: View {
    let width: CGFloat
    /// Screen y of the taskbar's top edge, where the pet's feet normally are.
    let baseY: CGFloat
    @ObservedObject private var store = PetStore.shared
    @ObservedObject private var antics = PetAntics.shared
    @StateObject private var walk = WalkerModel()
    @ObservedObject private var idle = IdleWatch.shared
    @ObservedObject private var trips = PetTrips.shared
    @EnvironmentObject var desk: DesktopModel

    static let pixel: CGFloat = 2.5
    private static var danced = false

    var body: some View {
        if let pet = store.pet, !trips.isAway {
            // A sleeping pet only needs its "z" to bob; under the screen saver it can rest entirely.
            TimelineView(PacedSchedule(paused: idle.showing || antics.inTrash) { walk.nextFrame }) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                let (x, mood, hop) = step(t, pet)
                // In front of a window the pet lets taps through to it; napping on a title bar it can be patted.
                let size = CGSize(width: 16 * Self.pixel * 1.2, height: 20 * Self.pixel * 1.2)
                let inFront = walk.perch == nil && desk.windows.contains {
                    !$0.minimized && $0.frame.intersects(CGRect(x: x, y: baseY - walk.height - size.height, width: size.width, height: size.height))
                }
                if !antics.inTrash && !walk.inRoom {
                    ZStack(alignment: .bottom) {
                        PetSprite(design: Holiday.dress(pet.design), mood: mood, pixel: Self.pixel * pet.pixelScale, flip: walk.dir < 0)
                            .offset(y: -hop)
                        if t < walk.hearts {
                            Sprite(rows: PetArt.heart, pixel: 2).offset(y: -20 * Self.pixel - 6 - CGFloat(walk.hearts - t) * -14)
                        }
                        if pet.asleep || walk.perch != nil {
                            Text(T("z")).font(.halcyon(1.25, bold: true)).foregroundStyle(.white)
                                .shadow(color: .black, radius: 0, x: 1, y: 1)
                                .offset(x: 22, y: -16 * Self.pixel - CGFloat(Int(t) % 2) * 6)
                        }
                    }
                    .frame(width: 16 * Self.pixel * 1.2, height: 20 * Self.pixel * 1.2 + 20, alignment: .bottom)
                    // Near a screen edge the bubble hangs to one side, and below the pet when it naps
                    // so high up that there's no room above, so it always stays on screen.
                    .overlay(alignment: bubbleAlignment(x)) { bubble(tl.date, below: bubbleBelow) }
                    .contentShape(Rectangle())
                    .onTapGesture { tapped() }
                    .allowsHitTesting(!inFront)
                    .offset(x: x, y: -walk.height)
                }
            }
        }
    }

    /// The bubble goes under the pet when its head is too close to the top of the desktop.
    private var bubbleBelow: Bool { baseY - walk.height - 20 * Self.pixel * 1.2 - 20 - 30 < desk.bounds.minY }

    private func bubbleAlignment(_ x: CGFloat) -> Alignment {
        let h: HorizontalAlignment = x > width - 130 ? .trailing : x < 70 ? .leading : .center
        return Alignment(horizontal: h, vertical: bubbleBelow ? .bottom : .top)
    }

    @ViewBuilder
    private func bubble(_ now: Date, below: Bool) -> some View {
        if let s = antics.say, s.until > now {
            Text(s.text)
                .font(.halcyon(bold: true))
                .foregroundStyle(UI.ink)
                .fixedSize()
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background { Color.white }
                .overlay(Rectangle().stroke(UI.ink, lineWidth: UI.px))
                .offset(y: below ? 28 : -26)
        }
    }

    private func tapped() {
        let now = Date().timeIntervalSinceReferenceDate
        walk.hearts = now + 1.2
        // Like patting it in its room: once a second counts.
        if now - walk.lastPat > 1 { walk.lastPat = now; store.pat() }
        Sound.shared.play(.pickup, volume: 0.6)
        Haptics.tap()
        if walk.perch != nil { jumpDown(now) }
        desk.open(.pet)
    }

    private var maxX: CGFloat { width - 16 * Self.pixel * 1.2 - 6 }

    private func jumpDown(_ t: Double) {
        walk.perch = nil
        walk.jump = (walk.x, walk.height, min(max(6, walk.x), maxX), 0, t, 0.45)
    }

    /// Wanders left and right, rests now and then, sleeps if it is asleep, and gets up to mischief.
    private func step(_ t: Double, _ pet: Pet) -> (CGFloat, PetMood, CGFloat) {
        let dt = CGFloat(min(0.2, walk.last.map { t - $0 } ?? 0))
        walk.last = t
        // Walking needs about 12 frames a second; the cases below ask for what they need.
        walk.pace = 1.0 / 12
        walk.inRoom = desk.windows.contains { $0.kind == .pet && !$0.minimized }
        if walk.inRoom { walk.pace = 0.5; return (UI.snap(walk.x), .normal, 0) }
        if pet.asleep {
            walk.pace = 1
            if walk.perch != nil || walk.height > 0 { walk.perch = nil; walk.jump = nil; walk.height = 0 }
            return (UI.snap(walk.x), .sleep, 0)
        }
        if antics.inTrash { walk.x = maxX; walk.dir = -1; walk.sneaking = false; return (walk.x, .normal, 0) }

        // Mid-jump: an arc from one spot to another.
        if let j = walk.jump {
            walk.pace = 1.0 / 20
            let k = min(1, (t - j.start) / j.dur)
            walk.x = j.fromX + (j.toX - j.fromX) * k
            walk.height = j.fromH + (j.toH - j.fromH) * k + sin(k * .pi) * 30
            if k >= 1 { walk.jump = nil; walk.height = j.toH; if j.toH == 0 { Sound.shared.play(.step) } }
            return (UI.snap(walk.x), .happy, 0)
        }

        // A win wakes it up: down it jumps to cheer.
        if walk.perch != nil && Date().timeIntervalSince(antics.cheered) < 2.2 {
            jumpDown(t)
            return (UI.snap(walk.x), .happy, 0)
        }

        // Napping on a window's title bar until the window moves, closes or the nap ends.
        if let p = walk.perch {
            guard let w = desk.windows.first(where: { $0.id == p.win }), !w.minimized, w.frame == p.frame, t < p.until else {
                jumpDown(t)
                return (UI.snap(walk.x), .happy, 0)
            }
            walk.x = w.frame.minX + p.dx
            walk.height = baseY - w.frame.minY - 1
            walk.pace = 0.25
            return (UI.snap(walk.x), .sleep, 0)
        }

        // Cheering after a win.
        if Date().timeIntervalSince(antics.cheered) < 2.2 {
            walk.pace = 1.0 / 20
            if walk.hearts < t { walk.hearts = t + 1.2 }
            return (UI.snap(walk.x), .happy, abs(sin(t * 9)) * 14)
        }

        // Panicking after an earthquake: running back and forth.
        if Date() < antics.panicUntil {
            walk.pace = 1.0 / 20
            walk.x += walk.dir * 150 * dt
            if walk.x < 6 { walk.x = 6; walk.dir = 1 }
            if walk.x > maxX { walk.x = maxX; walk.dir = -1 }
            return (UI.snap(walk.x), .sad, CGFloat(Int(t * 12) % 2) * Self.pixel * 2)
        }

        // Dancing to whatever Tune Box is playing.
        if let b = TuneBeat.beat(Date()) {
            walk.pace = 1.0 / 15
            walk.dir = Int(b) % 2 == 0 ? 1 : -1
            if b > 16 && !Self.danced { Self.danced = true; DispatchQueue.main.async { Awards.earn("dance") } }
            return (UI.snap(walk.x), .happy, CGFloat(abs(sin(b * .pi))) * 12)
        }

        if t > walk.nextAntic { startAntic(t) }

        if walk.sneaking {
            walk.dir = 1
            walk.x += 60 * dt
            // step() runs while SwiftUI draws, so the published change waits for the next turn of the run loop.
            if walk.x >= maxX { walk.sneaking = false; DispatchQueue.main.async { antics.hide() } }
            return (UI.snap(walk.x), .happy, CGFloat(Int(t * 10) % 2) * Self.pixel)
        }

        if t < walk.restUntil {
            // Standing still it only blinks (0.2 s every 3 s): draw at the blink's edges and when the rest ends.
            let k = t.truncatingRemainder(dividingBy: 3)
            walk.pace = max(0.05, min(k < 0.2 ? 0.2 - k : 3 - k, walk.restUntil - t, 0.5))
            return (UI.snap(walk.x), k < 0.2 ? .blink : (pet.need != nil ? .sad : .happy), 0)
        }
        if t > walk.nextRest {
            walk.restUntil = t + Double.random(in: 2...5)
            walk.nextRest = walk.restUntil + Double.random(in: 5...12)
            if Bool.random() { walk.dir *= -1 }
        }
        walk.x += walk.dir * 22 * dt
        if walk.x < 6 { walk.x = 6; walk.dir = 1 }
        if walk.x > maxX { walk.x = maxX; walk.dir = -1 }
        let hop = CGFloat(Int(t * 6) % 2) * Self.pixel
        return (UI.snap(walk.x), pet.need != nil ? .sad : .normal, hop)
    }

    /// Hop onto the front window for a nap, or sneak off into the Trash.
    private func startAntic(_ t: Double) {
        walk.nextAntic = t + Double.random(in: 60...150)
        // Debug: -antics YES naps on the front window right away, -sneak YES hides in the Trash.
        if Prefs.flag("sneak") || (Int.random(in: 0..<4) == 0 && !Prefs.flag("antics")) {
            walk.sneaking = true
            return
        }
        // Room above the title bar for the pet's head (windows sit near the top of the screen).
        guard let w = desk.active, !w.minimized, w.frame.width >= 190, w.frame.minY >= 58 else { return }
        // Near the top, keep clear of the camera cut-out in the middle of the screen.
        let spots = stride(from: CGFloat(10), through: w.frame.width - 130, by: 8).filter { dx in
            let x = w.frame.minX + dx + 24
            return w.frame.minY > 130 || x < width / 2 - 90 || x > width / 2 + 70
        }
        guard let dx = spots.randomElement() else { return }
        walk.perch = (w.id, w.frame, dx, t + Double.random(in: 25...45))
        walk.jump = (walk.x, 0, w.frame.minX + dx, baseY - w.frame.minY - 1, t, 0.6)
        Sound.shared.play(.hit, volume: 0.4)
    }
}
