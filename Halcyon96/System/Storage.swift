import SwiftUI

/// Settings that survive a reboot. `-sound NO` on the launch line always wins.
final class Prefs: ObservableObject {
    static let shared = Prefs()
    private let d = UserDefaults.standard

    @Published var soundOn: Bool {
        didSet {
            d.set(soundOn, forKey: "sound")
            if !soundOn { Sound.shared.stopAll() }   // Tune Box loops and previews too, from any switch
        }
    }
    @Published var wallpaper: String {
        didSet {
            d.set(wallpaper, forKey: "wallpaper")
            if wallpaper.hasPrefix("pic:") { Goals.done("wallpaper") }
        }
    }
    @Published var clock24: Bool { didSet { d.set(clock24, forKey: "clock24") } }
    @Published var showWelcome: Bool { didSet { d.set(showWelcome, forKey: "showWelcome") } }
    @Published var iconSlots: [String: Int] { didSet { d.set(iconSlots, forKey: "iconSlots") } }
    @Published var defragLevel: Int { didSet { d.set(defragLevel, forKey: "defragLevel") } }
    @Published var bugsBest: Int { didSet { d.set(bugsBest, forKey: "bugsBest") } }
    @Published var dialBest: Int { didSet { d.set(dialBest, forKey: "dialBest") } }
    /// Best Bad Sectors times in seconds, keyed by level number.
    @Published var sectorBest: [String: Int] { didSet { d.set(sectorBest, forKey: "sectorBest") } }
    /// Chosen difficulty per game (Difficulty raw values), keyed "defrag", "bugs", "dialup", "sectors", "pet".
    @Published var difficulties: [String: Int] { didSet { d.set(difficulties, forKey: "difficulties") } }
    /// Progress and best scores per game and difficulty, keyed like "bugs.hard".
    @Published var records: [String: Int] { didSet { d.set(records, forKey: "records") } }
    /// "auto" (follow the iPhone), "en", "zh" or "es". Takes effect after a restart.
    @Published var language: String { didSet { d.set(language, forKey: "language") } }
    @Published var petWalks: Bool { didSet { d.set(petWalks, forKey: "petWalks") } }
    /// Hand-drawn desktop icons from Icon Studio, keyed by AppKind raw value.
    @Published var customIcons: [String: [String]] { didSet { d.set(customIcons, forKey: "customIcons") } }
    /// A Tune Box file to play instead of the startup chime ("" = the chime).
    @Published var startupTune: String { didSet { d.set(startupTune, forKey: "startupTune") } }
    @Published var saver: String { didSet { d.set(saver, forKey: "saver") } }
    @Published var saverDelay: Int { didSet { d.set(saverDelay, forKey: "saverDelay") } }
    /// Little taps you can feel on buttons, window drags and games.
    @Published var haptics: Bool { didSet { d.set(haptics, forKey: "haptics") } }
    /// Which Halcyon the computer runs (Edition raw value) and the newest one installed. Takes effect after a restart.
    @Published var edition: Int { didSet { d.set(edition, forKey: "edition") } }
    @Published var editionsOwned: Int { didSet { d.set(editionsOwned, forKey: "editionsOwned") } }
    /// Snow in December, bats at Halloween, a party hat on your birthday.
    @Published var seasonal: Bool { didSet { d.set(seasonal, forKey: "seasonal") } }
    /// The pet puts on the holiday's hat (Pixel Pet > Pet > Holiday Hats).
    @Published var holidayHats: Bool { didSet { d.set(holidayHats, forKey: "holidayHats") } }
    /// "MM-dd", or "" when not set.
    @Published var birthday: String { didSet { d.set(birthday, forKey: "birthday") } }
    /// One reminder a day at most (pet hungry, or a letter waiting). Asked for after the first egg hatches.
    @Published var reminders: Bool { didSet { d.set(reminders, forKey: "reminders"); Reminders.enabled = reminders } }
    @Published var remindersAsked: Bool { didSet { d.set(remindersAsked, forKey: "remindersAsked") } }
    /// Secrets the user has found, e.g. "prompt".
    @Published var secrets: [String] { didSet { d.set(secrets, forKey: "secrets") } }
    /// Scan lines and glow, like a 1996 monitor (Control Panel > Display).
    @Published var crt: Bool { didSet { d.set(crt, forKey: "crt") } }
    /// Pet hats that came as gifts (PetArt.hats indexes).
    @Published var hats: [Int] { didSet { d.set(hats, forKey: "hats") } }
    /// Getting Started steps that are done (Goals.steps ids).
    @Published var goals: [String] { didSet { d.set(goals, forKey: "goals") } }

    private init() {
        // bool(forKey:) also understands "-sound NO" from the launch line.
        soundOn = d.object(forKey: "sound") == nil ? true : d.bool(forKey: "sound")
        wallpaper = d.string(forKey: "wallpaper") ?? "gray"
        clock24 = d.bool(forKey: "clock24")
        showWelcome = d.object(forKey: "showWelcome") == nil ? true : d.bool(forKey: "showWelcome")
        iconSlots = d.dictionary(forKey: "iconSlots") as? [String: Int] ?? [:]
        defragLevel = max(1, d.integer(forKey: "defragLevel"))
        bugsBest = d.integer(forKey: "bugsBest")
        dialBest = d.integer(forKey: "dialBest")
        sectorBest = d.dictionary(forKey: "sectorBest") as? [String: Int] ?? [:]
        difficulties = d.dictionary(forKey: "difficulties") as? [String: Int] ?? [:]
        records = d.dictionary(forKey: "records") as? [String: Int] ?? [:]
        language = d.string(forKey: "lang") ?? d.string(forKey: "language") ?? "auto"
        petWalks = d.object(forKey: "petWalks") == nil ? true : d.bool(forKey: "petWalks")
        customIcons = d.dictionary(forKey: "customIcons") as? [String: [String]] ?? [:]
        startupTune = d.string(forKey: "startupTune") ?? ""
        saver = d.string(forKey: "saver") ?? "pond"
        saverDelay = d.object(forKey: "saverDelay") == nil ? 60 : d.integer(forKey: "saverDelay")
        haptics = d.object(forKey: "haptics") == nil ? true : d.bool(forKey: "haptics")
        edition = d.integer(forKey: "edition")
        editionsOwned = d.integer(forKey: "editionsOwned")
        seasonal = d.object(forKey: "seasonal") == nil ? true : d.bool(forKey: "seasonal")
        holidayHats = d.object(forKey: "holidayHats") == nil ? true : d.bool(forKey: "holidayHats")
        birthday = d.string(forKey: "birthday") ?? ""
        reminders = d.bool(forKey: "reminders")
        remindersAsked = d.bool(forKey: "remindersAsked")
        secrets = d.stringArray(forKey: "secrets") ?? []
        hats = d.array(forKey: "hats") as? [Int] ?? []
        crt = d.bool(forKey: "crt")
        goals = d.stringArray(forKey: "goals") ?? []
        // The widget reschedules reminders too, so it needs to know the answer.
        Reminders.enabled = reminders
    }

    func difficulty(_ game: String) -> Difficulty { Difficulty(rawValue: difficulties[game] ?? 1) ?? .medium }

    /// A level for the next window of a game only (Halcyon Weekly plays on Medium), leaving the
    /// player's own choice alone. Not saved.
    private var nextLevel: [String: Difficulty] = [:]
    func startNext(_ game: String, on level: Difficulty) { nextLevel[game] = level }
    /// The level a new game window starts on: a one-off level if one is waiting, else the saved one.
    func startingDifficulty(_ game: String) -> Difficulty { nextLevel.removeValue(forKey: game) ?? difficulty(game) }
    func setDifficulty(_ v: Difficulty, _ game: String) { difficulties[game] = v.rawValue }

    /// A saved number for one game at one difficulty. Scores from before difficulty levels count as Medium.
    func record(_ game: String, _ v: Difficulty) -> Int {
        if let r = records["\(game).\(v.key)"] { return r }
        guard v == .medium else { return 0 }
        switch game {
        case "bugs": return bugsBest
        case "dialup": return dialBest
        case "defrag": return defragLevel
        default: return 0
        }
    }

    func setRecord(_ game: String, _ v: Difficulty, _ value: Int) { records["\(game).\(v.key)"] = value }

    static func flag(_ key: String) -> Bool { UserDefaults.standard.bool(forKey: key) }
    static func arg(_ key: String) -> String? { UserDefaults.standard.string(forKey: key) }
}

/// The colours of Paint, also used for pictures on the disk: 16 to start with, and 16 more
/// (skin tones, greys, deep colours) with the Halcyon Color 32 graphics card from the Store.
enum PicPalette {
    static let hex: [UInt32] = [0xFFFFFF, 0x141414, 0xC6C6BE, 0x6E706C, 0xC8402E, 0xE8822C, 0xF2CF4A, 0x8A5A2B,
                                0x3E9A48, 0xA6DC70, 0x0E7C86, 0x4FC3C9, 0x2E5BB8, 0x9CC2F2, 0x7A4AA8, 0xF2A6BE,
                                0xF6DCC4, 0xE0B08A, 0xB97A56, 0x6E4630, 0x3A3C3A, 0x9EA19A, 0xE6E6E0, 0x7A1E1E,
                                0xF7E3A8, 0x6E7A2A, 0x1E3A7A, 0x1E5A3A, 0xC4E6F2, 0xC0A8E0, 0xF2C2A0, 0x2A2240]
    static let colors: [Color] = hex.map { Color(hex: $0) }
    /// Every colour a picture may hold.
    static let count = 32
    /// Colours you can paint with: 16, or 32 with the graphics card.
    static var available: Int { Wallet.shared.has("gfx") ? 32 : 16 }

    /// The palette colour closest to an RGB colour, among the first `limit`.
    static func nearest(_ c: UInt32, limit: Int = 16) -> UInt8 {
        nearest(r: Int(c >> 16 & 0xFF), g: Int(c >> 8 & 0xFF), b: Int(c & 0xFF), limit: limit)
    }

    static func nearest(r: Int, g: Int, b: Int, limit: Int = 16) -> UInt8 {
        var best = 0, bestD = Int.max
        for i in 0..<min(limit, hex.count) {
            let o = hex[i]
            let dr = Int(o >> 16 & 0xFF) - r, dg = Int(o >> 8 & 0xFF) - g, db = Int(o & 0xFF) - b
            // Weighted a little like the eye: green matters most.
            let d = 3 * dr * dr + 4 * dg * dg + 2 * db * db
            if d < bestD { bestD = d; best = i }
        }
        return UInt8(best)
    }

    /// For Invert Colors: each colour's opposite (255 − r, g, b), snapped to the nearest palette colour.
    /// The first 16 stay among the first 16, so a picture never needs the graphics card after inverting.
    static let inverse: [UInt8] = hex.enumerated().map { i, c in
        nearest(r: 255 - Int(c >> 16 & 0xFF), g: 255 - Int(c >> 8 & 0xFF), b: 255 - Int(c & 0xFF), limit: i < 16 ? 16 : 32)
    }
    static let size = 48
    /// Sprite characters → palette index, so icons can be stamped into pictures.
    static let fromSprite: [Character: UInt8] = ["k": 1, "w": 0, "g": 2, "d": 3, "s": 3, "r": 4, "o": 5, "O": 5, "y": 6, "Y": 6,
                                                 "n": 7, "G": 8, "L": 9, "t": 10, "T": 11, "b": 12, "B": 13, "p": 14, "P": 15]
}

struct DiskFile: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case text, picture, level, tune

        var ext: String { ["text": "TXT", "picture": "PIC", "level": "LVL", "tune": "TUN"][rawValue]! }
        var icon: [String] {
            switch self {
            case .text: PixelArt.textFile
            case .picture: PixelArt.pictureFile
            case .level: PixelArt.levelFile
            case .tune: PixelArt.tuneFile
            }
        }
        var app: AppKind {
            switch self {
            case .text: .notepad
            case .picture: .paint
            case .level: .quest
            case .tune: .tunes
            }
        }
    }
    var id = UUID()
    var name: String
    var kind: Kind
    var text = ""
    var pixels: [UInt8] = []
    var modified = Date()
    var trashed = false
    /// A Paint flipbook: frames 2-4 (the first frame is `pixels`), played at `fps`.
    var frames: [[UInt8]]?
    var fps: Int?

    var bytes: Int { kind == .text ? max(1, text.utf8.count) : 1_206 + (pixels.count + (frames ?? []).reduce(0) { $0 + $1.count }) / 2 }
    /// Every frame of a picture, the first one first.
    var allFrames: [[UInt8]] { [pixels] + (frames ?? []) }

    /// Writes this file into the one with the same name, or makes a new one.
    static func saving(_ name: String, kind: Kind, on disk: Disk) -> DiskFile {
        if let f = disk.named(name), f.kind == kind { return f }
        return DiskFile(name: name, kind: kind)
    }
}

/// Drive C:. A JSON file in Documents holds every file the user saves.
final class Disk: ObservableObject {
    static let shared = Disk()
    @Published private(set) var files: [DiskFile] = []
    private let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("drive-c.json")

    var live: [DiskFile] { files.filter { !$0.trashed }.sorted { $0.name < $1.name } }
    var trashed: [DiskFile] { files.filter(\.trashed).sorted { $0.name < $1.name } }
    var freeKB: Int { max(0, 1_457 - files.reduce(0) { $0 + $1.bytes } / 1024) }

    private init() {
        if Prefs.flag("resetDisk") { try? FileManager.default.removeItem(at: url) }
        if let data = try? Data(contentsOf: url) {
            if let f = try? JSONDecoder().decode([DiskFile].self, from: data) {
                files = f
            } else {
                // Never lose a drive we can't read: keep a copy before starting fresh.
                try? data.write(to: url.deletingLastPathComponent().appendingPathComponent("drive-c-unreadable-\(Int(Date().timeIntervalSince1970)).json"))
                files = Self.seed() + Self.seedV2()
            }
        } else {
            files = Self.seed() + Self.seedV2()
        }
        // Drives from before Quest Maker get the sample levels and a tune once.
        if !UserDefaults.standard.bool(forKey: "seededV2") {
            UserDefaults.standard.set(true, forKey: "seededV2")
            for f in Self.seedV2() where named(f.name) == nil { files.append(f) }
        }
        persist()
    }

    func file(_ id: UUID?) -> DiskFile? { files.first { $0.id == id } }
    func named(_ name: String) -> DiskFile? { files.first { !$0.trashed && $0.name == name } }

    func write(_ f: DiskFile) {
        var f = f
        f.modified = Date()
        if let i = files.firstIndex(where: { $0.id == f.id }) { files[i] = f } else { files.append(f) }
        persist()
    }

    func trash(_ id: UUID) { mutate(id) { $0.trashed = true } }
    /// Back from the Trash; if its name was taken meanwhile it comes back as NAME~1.TXT, DOS style.
    func restore(_ id: UUID) {
        guard let f = file(id) else { return }
        let name = named(f.name) == nil ? f.name : uniqueName(f.name)
        mutate(id) { $0.trashed = false; $0.name = name }
    }

    func uniqueName(_ name: String) -> String {
        let ext = name.split(separator: ".").last.map(String.init) ?? ""
        let base = String(name.prefix { $0 != "." })
        for k in 1...99 {
            let n = "\(base.prefix(8 - 1 - String(k).count))~\(k).\(ext)"
            if named(n) == nil { return n }
        }
        return name
    }

    /// Save As: write at once, or ask before replacing another file with that name.
    /// A file that is open in another window is never replaced.
    func confirmSave(_ name: String, current: UUID?, window: WindowModel, in desk: DesktopModel,
                     ask: @escaping (DialogSpec) -> Void, write: @escaping () -> Void) {
        guard let other = named(name), other.id != current else { write(); return }
        if desk.windows.contains(where: { $0 !== window && $0.fileID == other.id }) {
            ask(DialogSpec(title: T("Save As"), message: T("{0} is open in another window. Please choose another name.", name)))
            return
        }
        ask(DialogSpec(title: T("Save As"), message: T("{0} already exists. Replace it?", name), buttons: [T("Replace"), T("Cancel")]) { i, _ in
            if i == 0 { write() }
        })
    }
    func rename(_ id: UUID, to name: String) { mutate(id) { $0.name = name } }
    func emptyTrash() { files.removeAll(where: \.trashed); persist() }

    private func mutate(_ id: UUID, _ change: (inout DiskFile) -> Void) {
        guard let i = files.firstIndex(where: { $0.id == id }) else { return }
        change(&files[i])
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(files) { try? data.write(to: url, options: .atomic) }
    }

    /// Turns anything the user types into an 8.3 name like DIARY.TXT (Chinese names work too).
    static func dosName(_ raw: String, ext: String) -> String? {
        var base = raw.uppercased()
        if let dot = base.lastIndex(of: ".") { base = String(base[..<dot]) }
        base = String(base.filter { $0.isLetter || $0.isNumber || "-_".contains($0) }.prefix(8))
        return base.isEmpty ? nil : base + "." + ext
    }

    static func seed() -> [DiskFile] {
        let readme = """
        WELCOME TO HALCYON 96
        =====================

        Thank you for choosing Halcyon 96, the calm
        operating system.

        * Drag a window by its title bar.
        * Drag the corner grip to resize it.
        * Double-tap a title bar to maximize.
        * Hold and drag desktop icons to tidy up.
        * Paint a picture, then pick
          File > Set as Wallpaper.

        GAMES
        -----
        DEFRAG - put every file back in one piece.
        Y2K BUGS - squash bugs until midnight, 1999.
        DIAL-UP - repeat the number. Get online.

        MAKE YOUR OWN
        -------------
        QUEST MAKER - build a level, then play it.
        TUNE BOX - write a song. It can even be
          your startup sound.
        ICON STUDIO - redraw any desktop icon.

        Halcyon Systems, Des Moines, 1996.
        (A made-up company for a made-up OS.)
        """
        let todo = """
        TO DO
        - beat Y2K BUGS before midnight
        - defrag drive C: (again)
        - get online at 56k
        - paint a kingfisher
        """
        let (readmeText, todoText) = Lang.current == .zh ? (readmeZH, todoZH) : Lang.current == .es ? (readmeES, todoES) : (readme, todo)
        return [
            DiskFile(name: "README.TXT", kind: .text, text: readmeText),
            DiskFile(name: "TODO.TXT", kind: .text, text: todoText),
            DiskFile(name: "KINGFSHR.PIC", kind: .picture, pixels: kingfisherPicture()),
            DiskFile(name: "NIGHT.PIC", kind: .picture, pixels: nightPicture()),
        ]
    }

    static let readmeZH = """
    欢迎使用 HALCYON 96
    ====================

    感谢你选择 Halcyon 96，安静的操作系统。

    * 拖动标题栏可以移动窗口。
    * 拖动右下角的条纹角可以改变大小。
    * 双击标题栏可以全屏。
    * 按住桌面图标拖动，可以整理桌面。
    * 在画图里画一幅画，然后选
      文件 > 设为桌面壁纸。

    游戏
    ----
    磁盘整理 - 把每个文件拼回一整块。
    千年虫 - 坚持到 1999 年的午夜。
    拨号上网 - 按出号码，连上网络。
    坏道扫雷 - 找出硬盘上的坏道。

    自己创作
    --------
    关卡制作器 - 画一个关卡，然后来玩。
    音乐盒 - 写一首歌，还能当开机音乐。
    图标工作室 - 重画任何桌面图标。
    像素宠物 - 设计并养一只小宠物。

    Halcyon Systems，得梅因，1996。
    （一家虚构的公司，一个虚构的系统。）
    """

    static let todoZH = """
    待办事项
    - 在午夜前打败千年虫
    - 再整理一次 C 盘
    - 用 56k 连上网络
    - 给宠物喂一条鱼
    """

    static let readmeES = """
    BIENVENIDO A HALCYON 96
    =======================

    Gracias por elegir Halcyon 96, el sistema
    operativo tranquilo.

    * Arrastra una ventana por su barra de título.
    * Arrastra la esquina rayada para cambiar
      su tamaño.
    * Toca dos veces la barra de título para
      maximizar.
    * Mantén pulsado un icono y arrástralo.
    * Pinta un dibujo y elige
      Archivo > Usar como fondo.

    JUEGOS
    ------
    DESFRAGMENTAR - une cada archivo otra vez.
    BICHOS Y2K - aguanta hasta la medianoche.
    MÓDEM - repite el número y conéctate.
    SECTORES DAÑADOS - encuentra los sectores
      dañados del disco.

    CREA LO TUYO
    ------------
    CREADOR DE AVENTURAS - diseña un nivel y juégalo.
    CAJA DE MÚSICA - compón una canción. ¡Puede ser
      tu sonido de inicio!
    ESTUDIO DE ICONOS - redibuja cualquier icono.
    MASCOTA PÍXEL - diseña y cuida una mascota.

    Halcyon Systems, Des Moines, 1996.
    (Una empresa inventada para un sistema inventado.)
    """

    static let todoES = """
    PENDIENTE
    - vencer a los bichos Y2K antes de medianoche
    - desfragmentar la unidad C: (otra vez)
    - conectarse a 56k
    - darle un pescado a la mascota
    """

    static func seedV2() -> [DiskFile] {
        QuestLevel.samples.map { DiskFile(name: $0.name, kind: .level, pixels: $0.level.tiles) }
            + [DiskFile(name: "SUNRISE.TUN", kind: .tune, pixels: Tune.sunrise.bytes)]
    }

    static func kingfisherPicture() -> [UInt8] {
        let n = PicPalette.size
        var p = [UInt8](repeating: 13, count: n * n)
        for y in 30..<n { for x in 0..<n { p[y * n + x] = y < 34 ? 9 : 8 } }
        for y in 4..<12 { for x in 36..<44 where (x - 40) * (x - 40) + (y - 8) * (y - 8) < 16 { p[y * n + x] = 6 } }
        for (y, row) in PixelArt.kingfisher.enumerated() {
            for (x, ch) in row.enumerated() {
                guard let c = PicPalette.fromSprite[ch] else { continue }
                for dy in 0..<2 { for dx in 0..<2 { p[(6 + y * 2 + dy) * n + 8 + x * 2 + dx] = c } }
            }
        }
        return p
    }

    static func nightPicture() -> [UInt8] {
        let n = PicPalette.size
        var p = [UInt8](repeating: 12, count: n * n)
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<40 { p[Int.random(in: 0..<(n * 30), using: &rng)] = [0, 6, 13][Int.random(in: 0..<3, using: &rng)] }
        for y in 6..<14 { for x in 32..<40 where (x - 36) * (x - 36) + (y - 10) * (y - 10) < 14 { p[y * n + x] = 6 } }
        for x in 0..<n {
            let h = 30 + Int(4 * sin(Double(x) / 5)) + (x % 7 == 0 ? -3 : 0)
            for y in h..<n { p[y * n + x] = y < h + 2 ? 14 : 1 }
        }
        return p
    }
}
