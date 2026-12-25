import SwiftUI

/// The beat of whatever Tune Box is playing, so the pet can dance to it.
enum TuneBeat {
    private(set) static var bpm = 0
    private(set) static var since: Date?
    /// The Tune Box window playing: another window stopping doesn't stop its beat.
    private static var owner: UUID?

    static func start(bpm: Int, at d: Date, owner: UUID) { self.bpm = bpm; since = d; self.owner = owner }
    static func stop(owner: UUID) { if self.owner == owner { since = nil; self.owner = nil } }

    /// Beats since the song started (with a fraction), or nil when nothing is playing.
    static func beat(_ now: Date) -> Double? {
        guard let s = since, bpm > 0 else { return nil }
        return max(0, now.timeIntervalSince(s)) * Double(bpm) / 60
    }
}

/// The pet's adventures: trips around the computer while you're away (with a diary and
/// something found), visits to a friend's iPhone, and friends' pets visiting you.
final class PetTrips: ObservableObject {
    static let shared = PetTrips()
    /// Visiting a friend until then; the room is empty and the taskbar quiet.
    @Published private(set) var awayUntil: Date?
    /// A friend's pet staying on your taskbar until `guestUntil`.
    @Published private(set) var guest: PetDesign?
    @Published private(set) var guestUntil: Date?
    @Published var guestSay: (text: String, until: Date)?
    private var guestPats = 0
    private let d = UserDefaults.standard
    private var timer: Timer?

    static let visitMinutes = 30.0

    private init() {
        awayUntil = d.object(forKey: "visitUntil") as? Date
        if let data = d.data(forKey: "guest") { guest = (try? JSONDecoder().decode(PetDesign.self, from: data))?.safe }
        guestUntil = d.object(forKey: "guestUntil") as? Date
        guestPats = d.integer(forKey: "guestPats")
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.check() }
    }

    var isAway: Bool { awayUntil.map { $0 > Date() } ?? false }

    // MARK: trips while you're away

    /// Halcyon went to the background (or the user left).
    func wentAway() { d.set(Date(), forKey: "lastSeen") }

    /// Back after a while: a pet left alone for three hours or more goes exploring (twice a day at most).
    func cameBack() {
        let last = d.object(forKey: "lastSeen") as? Date
        d.set(Date(), forKey: "lastSeen")
        #if DEBUG
        let forced = Prefs.flag("trip") && !d.bool(forKey: "tripForced")
        if forced { d.set(true, forKey: "tripForced") }
        #else
        let forced = false
        #endif
        guard forced || (last.map { Date().timeIntervalSince($0) >= 3 * 3600 } ?? false) else { return }
        guard let pet = PetStore.shared.pet, !pet.asleep, !isAway else { return }
        let today = Daily.shared.today
        let count = d.integer(forKey: "tripDay") == today ? d.integer(forKey: "tripsToday") : 0
        guard forced || count < 2 else { return }
        d.set(today, forKey: "tripDay")
        d.set(count + 1, forKey: "tripsToday")
        let n = d.integer(forKey: "tripCount") + 1
        d.set(n, forKey: "tripCount")
        trip(pet.design.name, number: n)
    }

    private func trip(_ name: String, number n: Int) {
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: Daily.shared.today &* 131 &+ n &* 7))
        let place = Self.places[Int.random(in: 0..<Self.places.count, using: &rng)]
        let story = Self.stories[Int.random(in: 0..<Self.stories.count, using: &rng)]
        var lines = [T(story.text, place.text)]
        // What it brought back.
        let roll = Int.random(in: 0..<10, using: &rng)
        var gift = ""
        if n == 5 && !Prefs.shared.hats.contains(PetArt.Hat.bucket) {
            Prefs.shared.hats.append(PetArt.Hat.bucket)
            lines.append(L("Someone left a hat behind. It fits me perfectly! It's in Change Look now.",
                           "有人落下了一顶帽子。我戴正合适！现在可以在“换个造型”里找到它。",
                           "Alguien se dejó un sombrero. ¡Me queda perfecto! Ya está en Cambiar aspecto.").text)
            gift = T("a Bucket Hat")
        } else if roll < 2, Wallet.shared.count("snack-gold") < 5 {
            Wallet.shared.give("snack-gold")
            lines.append(L("I found a Golden Snack. I did not eat it. (I licked it a little.)",
                           "我找到了一份金色点心。我没吃。（只舔了一小口。）",
                           "Encontré un bocadillo dorado. No me lo comí. (Lo lamí un poquito.)").text)
            gift = T("a Golden Snack")
        } else if roll < 4 {
            let file = Self.savePicture(prefix: "TRIP", LetterArt.pattern(Daily.shared.today &* 3 &+ n))
            lines.append(T(L("I drew you a picture of what I saw. It's on your disk: {0}.", "我把看到的东西画下来送给你。它在你的磁盘上：{0}。",
                             "Te dibujé lo que vi. Está en tu disco: {0}.").text, file))
            gift = file
        } else {
            let bits = Int.random(in: 8...25, using: &rng)
            Wallet.shared.earn(bits, quiet: true)
            lines.append(T(L("I found {0} bits under a sofa. They're yours!", "我在沙发底下找到了 {0} 个比特。送给你！",
                             "Encontré {0} bits debajo de un sofá. ¡Son tuyos!").text, bits))
            gift = T("{0} bits", bits)
        }
        let file = writeDiary(lines.joined(separator: "\n"), from: name)
        Awards.earn("trip")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            Notices.shared.show(DialogSpec(title: T("Pixel Pet"), message: T("{0} went exploring while you were away and brought back {1}. Read all about it in the trip diary.", name, gift),
                                           icon: PixelArt.suitcase, buttons: [T("Read Diary"), T("Later")]) { i, _ in
                if i == 0 { DeskActions.open(.notepad, file: file) }
            }, whenFree: true)
        }
    }

    /// Adds a dated entry to the pet's diary, e.g. KIKITRIP.TXT. Returns the file's id.
    @discardableResult
    func writeDiary(_ text: String, from name: String) -> UUID {
        let disk = Disk.shared
        let file = Disk.dosName(String(name.prefix(4)) + "TRIP", ext: "TXT") ?? "PETTRIP.TXT"
        var f = DiskFile.saving(file, kind: .text, on: disk)
        let entry = "--- \(formatDate(Daily.now(), "MMMd")) ---\n\(text)\n\(T("love, {0}", name))\n"
        f.text = f.text.isEmpty ? entry : f.text + "\n" + entry
        disk.write(f)
        return f.id
    }

    static func diaryFile(_ name: String) -> DiskFile? {
        Disk.shared.named(Disk.dosName(String(name.prefix(4)) + "TRIP", ext: "TXT") ?? "PETTRIP.TXT")
    }

    /// Saves a picture under the next free name like TRIP01.PIC.
    static func savePicture(prefix: String, _ pixels: [UInt8]) -> String {
        let disk = Disk.shared
        var k = 1
        while disk.named(String(format: "%@%02d.PIC", prefix, k)) != nil && k < 99 { k += 1 }
        var name = String(format: "%@%02d.PIC", prefix, k)
        // All 99 are taken: a new ~ name rather than writing over the 99th.
        if disk.named(name) != nil { name = disk.uniqueName(name) }
        disk.write(DiskFile(name: name, kind: .picture, pixels: pixels))
        return name
    }

    static let places: [L] = [
        L("the Fonts folder", "字体文件夹", "la carpeta de Fuentes"),
        L("the very back of the Trash", "回收站的最里面", "el fondo de la Papelera"),
        L("the modem cable", "调制解调器的电话线", "el cable del módem"),
        L("the screen saver pond", "屏保里的池塘", "el estanque del salvapantallas"),
        L("the CD-ROM tray", "光驱托盘", "la bandeja del CD-ROM"),
        L("the Start menu", "开始菜单", "el menú Inicio"),
        L("the Paint palette", "画图的调色板", "la paleta de Paint"),
        L("sector 0 of drive C:", "C 盘的 0 号扇区", "el sector 0 de la unidad C:"),
        L("the Tune Box speaker", "音乐盒的喇叭", "el altavoz de la Caja de música"),
        L("behind the Control Panel", "控制面板后面", "detrás del Panel de control"),
        L("Wren's old folder", "小雀的旧文件夹", "la carpeta vieja de Wren"),
        L("the clouds of Halcyon Net", "Halcyon 网的云里", "las nubes de Halcyon Net"),
    ]

    static let stories: [L] = [
        L("Today I went to {0}. It was dark, so I sang a song. The song was mostly the word \"snack\".",
          "今天我去了{0}。那里很黑，所以我唱了一首歌。歌词基本上只有“点心”两个字。",
          "Hoy fui a {0}. Estaba oscuro, así que canté una canción. La canción era casi solo la palabra \"bocadillo\"."),
        L("I found a secret door in {0}. Behind it was another door. I went home.",
          "我在{0}找到了一扇秘密的门。门后面还有一扇门。我就回家了。",
          "Encontré una puerta secreta en {0}. Detrás había otra puerta. Me volví a casa."),
        L("I explored {0}. I met a byte. We are friends now. Its name is 01100010.",
          "我去{0}探险了。我认识了一个字节。我们现在是朋友了。它叫 01100010。",
          "Exploré {0}. Conocí a un byte. Ahora somos amigos. Se llama 01100010."),
        L("I took a nap in {0}. Very warm. Would nap again.",
          "我在{0}睡了一觉。非常暖和。还想再睡。",
          "Dormí la siesta en {0}. Muy calentito. Repetiría."),
        L("{0} was very dusty. I sneezed 40 times. Bless me.",
          "{0}灰好多。我打了 40 个喷嚏。祝我健康。",
          "{0} tenía mucho polvo. Estornudé 40 veces. Salud, yo."),
        L("I raced a mouse pointer through {0}. I won. (It did not know we were racing.)",
          "我和鼠标指针在{0}赛跑。我赢了。（它不知道我们在比赛。）",
          "Hice una carrera con el puntero por {0}. Gané. (No sabía que estábamos compitiendo.)"),
        L("In {0} I found an old floppy disk with WREN written on it. I put it back very carefully.",
          "我在{0}找到一张旧软盘，上面写着“小雀”。我很小心地把它放回去了。",
          "En {0} encontré un disquete viejo que decía WREN. Lo dejé en su sitio con mucho cuidado."),
        L("I walked all the way to {0} and back. My legs are very tired. Carry me?",
          "我一路走到{0}又走回来。腿好累。抱抱我？",
          "Caminé hasta {0} y volví. Tengo las patitas cansadas. ¿Me llevas en brazos?"),
    ]

    // MARK: visiting a friend

    /// Sends the pet to a friend as a .h96 file. When the share goes through, the pet is away
    /// for half an hour and comes home with a souvenir.
    func sendVisit(_ pet: Pet) {
        let f = SharedFile(visitor: pet.design)
        guard let data = try? JSONEncoder().encode(f) else { return }
        let name = Disk.dosName(pet.design.name, ext: SharedFile.ext.uppercased()).map { String($0.prefix { $0 != "." }) } ?? "PET"
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("visit-\(UUID().uuidString.prefix(8))", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(name + "." + SharedFile.ext)
        guard (try? data.write(to: url)) != nil else { return }
        let text = T("{0} wants to visit you! Open this file in Halcyon 96 and {0} will stay on your taskbar for a while.", pet.design.name)
        Share.present([url, text]) { [weak self] done in
            guard done, let self else { return }
            let until = Date().addingTimeInterval(Self.visitMinutes * 60)
            self.awayUntil = until
            self.d.set(until, forKey: "visitUntil")
            PetVault.defaults.set(until, forKey: "visitUntil")
            PetVault.save(PetStore.shared.pet)
            Awards.earn("visit")
            Toasts.shared.show(T("{0} is off to visit your friend!", pet.design.name), icon: PixelArt.suitcase, open: .pet)
        }
    }

    // MARK: a friend's pet visiting you

    /// A .h96 pet file arrived: the friend's pet stays on the taskbar for twelve hours.
    func welcome(_ design: PetDesign) {
        if guest != nil { farewell(early: true) }
        let hours: Double = Prefs.arg("guestMinutes").flatMap(Double.init).map { $0 / 60 } ?? 12
        guest = design
        guestUntil = Date().addingTimeInterval(hours * 3600)
        guestPats = 0
        save()
        Sound.shared.play(.door)
        Notices.shared.show(DialogSpec(title: T("A Visitor!"), message: T("{0} came to visit from a friend's computer! It will stay on your taskbar for a while. Tap it to say hello.", design.name),
                                       icon: PixelArt.suitcase), whenFree: true)
    }

    func patGuest() {
        guard let g = guest else { return }
        guestPats += 1
        d.set(guestPats, forKey: "guestPats")
        let lines = [T("Hi! I'm {0}!", g.name), T("Nice taskbar!"), T("Your desktop is cosy."), T("Do you have snacks?"), T("I like it here!")]
        guestSay = (lines[min(guestPats - 1, lines.count - 1)], Date().addingTimeInterval(2.4))
        Sound.shared.play(.pickup, volume: 0.6)
        Haptics.tap()
    }

    /// Time's up (or another visitor arrived): the guest goes home and leaves a thank-you.
    private func farewell(early: Bool = false) {
        guard let g = guest else { return }
        guest = nil
        guestUntil = nil
        save()
        guard !early else { return }
        let file = Self.savePicture(prefix: String(g.name.uppercased().filter { $0.isLetter }.prefix(4)).isEmpty ? "PET" : String(g.name.uppercased().filter { $0.isLetter }.prefix(4)),
                                    PetPortrait.pixels(g, background: 13))
        Wallet.shared.earn(25, quiet: true)
        Awards.earn("guest")
        Notices.shared.show(DialogSpec(title: T("Pixel Pet"), message: T("{0} went home. It left you a thank-you: 25 bits and a portrait, {1}.", g.name, file),
                                       icon: PixelArt.suitcase), whenFree: true)
    }

    private func save() {
        if let g = guest, let data = try? JSONEncoder().encode(g) { d.set(data, forKey: "guest") } else { d.removeObject(forKey: "guest") }
        d.set(guestUntil, forKey: "guestUntil")
        d.set(guestPats, forKey: "guestPats")
    }

    /// Every 15 seconds: is the pet home yet? Has the guest's visit ended?
    func check() {
        if let a = awayUntil, a <= Date() {
            awayUntil = nil
            d.removeObject(forKey: "visitUntil")
            PetVault.defaults.removeObject(forKey: "visitUntil")
            PetVault.save(PetStore.shared.pet)
            let name = PetStore.shared.pet?.design.name ?? T("Your pet")
            let file = PetStore.shared.pet.map { Self.savePicture(prefix: "TRIP", PetPortrait.pixels($0.design, background: [9, 11, 13, 15][Int.random(in: 0..<4)])) } ?? ""
            Wallet.shared.earn(20, quiet: true)
            Sound.shared.play(.door)
            Notices.shared.show(DialogSpec(title: T("Pixel Pet"), message: T("{0} is home! It brought you a souvenir photo from the trip ({1}) and 20 bits.", name, file),
                                           icon: PixelArt.suitcase), whenFree: true)
        }
        if let u = guestUntil, u <= Date() { farewell() }
    }
}

/// A pet drawn into a 48×48 Paint picture (souvenirs and thank-you portraits).
enum PetPortrait {
    static func pixels(_ design: PetDesign, background: UInt8) -> [UInt8] {
        let n = PicPalette.size
        var p = [UInt8](repeating: background, count: n * n)
        // A floor to stand on.
        for y in 40..<n { for x in 0..<n { p[y * n + x] = y == 40 ? 7 : 5 } }
        let g = PetArt.grid(design, .happy)
        let c = PetArt.colors[PetArt.wrap(design.color, PetArt.colors.count)]
        let body = PicPalette.nearest(c.body), shade = PicPalette.nearest(c.shade)
        for (y, row) in g.enumerated() {
            for (x, ch) in row.enumerated() where ch != "." {
                let v: UInt8?
                switch ch {
                case "B": v = body
                case "S": v = shade
                case "W": v = 0
                default: v = PicPalette.fromSprite[ch]
                }
                guard let v else { continue }
                for dy in 0..<2 { for dx in 0..<2 {
                    let px = 8 + x * 2 + dx, py = 1 + y * 2 + dy
                    if px < n, py < n { p[py * n + px] = v }
                } }
            }
        }
        return p
    }
}

/// A friend's pet strolling along the taskbar during its visit.
struct GuestWalker: View {
    let design: PetDesign
    let width: CGFloat
    @ObservedObject private var trips = PetTrips.shared
    @ObservedObject private var idle = IdleWatch.shared
    @EnvironmentObject var desk: DesktopModel

    var body: some View {
        TimelineView(PacedSchedule(paused: idle.showing) { Pace.calm ? 0.2 : 1.0 / 12 }) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let pos = position(t)
            // In front of a window the guest lets taps through to it.
            let size = CGSize(width: 16 * PetWalker.pixel * 1.2, height: 20 * PetWalker.pixel * 1.2)
            let inFront = desk.windows.contains {
                !$0.minimized && $0.frame.intersects(CGRect(x: pos.0, y: desk.bounds.maxY - size.height, width: size.width, height: size.height))
            }
            ZStack(alignment: .bottom) {
                PetSprite(design: design, mood: Int(t) % 5 == 0 ? .blink : .happy, pixel: PetWalker.pixel, flip: pos.1 < 0)
                    .offset(y: -CGFloat(Int(t * 6) % 2) * PetWalker.pixel)
                Sprite(rows: ["kkkk", "knnk", "kkkk"], pixel: 2).offset(x: 14, y: -4)
            }
            .frame(width: 16 * PetWalker.pixel * 1.2, height: 20 * PetWalker.pixel * 1.2 + 20, alignment: .bottom)
            .overlay(alignment: bubbleAlignment(pos.0)) {
                if let s = trips.guestSay, s.until > tl.date {
                    Text(s.text).font(.halcyon(bold: true)).foregroundStyle(UI.ink).fixedSize()
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background { Color.white }
                        .overlay(Rectangle().stroke(UI.ink, lineWidth: UI.px))
                        .offset(y: -26)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { trips.patGuest() }
            .allowsHitTesting(!inFront)
            .offset(x: pos.0)
        }
    }

    /// A slow back-and-forth walk across the right half of the taskbar.
    private func position(_ t: Double) -> (CGFloat, CGFloat) {
        let span = max(40, width * 0.45)
        let k = (t / 18).truncatingRemainder(dividingBy: 2)
        let u = k < 1 ? k : 2 - k
        return (width - 60 - span * CGFloat(u), k < 1 ? -1 : 1)
    }

    /// Near the end of the taskbar the bubble lines up with the guest's edge, so it stays on screen.
    private func bubbleAlignment(_ x: CGFloat) -> Alignment {
        Alignment(horizontal: x > width - 130 ? .trailing : x < 70 ? .leading : .center, vertical: .top)
    }
}

/// Opens programs from places that don't have the desktop model at hand (notices, trips).
enum DeskActions {
    static weak var desk: DesktopModel?
    static func open(_ kind: AppKind, file: UUID? = nil) { desk?.open(kind, file: file) }
}
