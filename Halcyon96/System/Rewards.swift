import SwiftUI

// MARK: - bits

/// Bits: Halcyon's pocket money. Games, daily visits, surprises and certificates pay bits;
/// the Halcyon Store sells hardware upgrades, hats, toys, wallpapers and screen savers.
final class Wallet: ObservableObject {
    static let shared = Wallet()
    @Published private(set) var bits: Int
    /// Store items bought (StoreItem ids). Things that get used up are counted in `stock`.
    @Published private(set) var owned: Set<String>
    @Published private(set) var stock: [String: Int]
    /// The TURBO switch on the taskbar (it appears once the Turbo Button is installed).
    @Published var turbo: Bool { didSet { d.set(turbo, forKey: "turbo") } }
    private let d = UserDefaults.standard

    private init() {
        bits = d.integer(forKey: "bits")
        owned = Set(d.stringArray(forKey: "owned") ?? [])
        stock = d.dictionary(forKey: "stock") as? [String: Int] ?? [:]
        turbo = d.bool(forKey: "turbo")
        #if DEBUG
        // -bits 500 sets the wallet; -own turbo,gfx gives store items away (for testing).
        if let s = Prefs.arg("bits"), let n = Int(s) { bits = n }
        if let s = Prefs.arg("own") { for id in s.split(separator: ",") { owned.insert(String(id)) } }
        save()
        #endif
    }

    func has(_ id: String) -> Bool { owned.contains(id) }
    func count(_ id: String) -> Int { stock[id] ?? 0 }

    /// Adds bits and says so above the taskbar.
    func earn(_ n: Int, for reason: String? = nil, quiet: Bool = false) {
        guard n > 0 else { return }
        bits += n
        save()
        if !quiet {
            Toasts.shared.show(reason.map { T("+{0} bits: {1}", n, $0) } ?? T("+{0} bits", n), icon: PixelArt.coin, open: .store)
        }
        Awards.earn("first-bits")
    }

    /// Takes the price and hands over the item. False if there aren't enough bits.
    func buy(_ item: StoreItem, price: Int) -> Bool {
        guard bits >= price, !isFull(item) else { return false }
        bits -= price
        give(item.id)
        Awards.earn("shopper")
        if Catalog.hardware.allSatisfy({ has($0) }) { Awards.earn("hardware") }
        return true
    }

    /// Adds an item without paying (mystery files, pet trips).
    func give(_ id: String) {
        guard let item = Catalog.item(id) else { return }
        if item.max > 1 {
            stock[id] = min(item.max, count(id) + 1)
        } else {
            owned.insert(id)
            if case .hat(let h) = item.kind, !Prefs.shared.hats.contains(h) { Prefs.shared.hats.append(h) }
            if id == "toy-yarn" { PetVault.defaults.set(true, forKey: "yarn") }
        }
        save()
    }

    func isFull(_ item: StoreItem) -> Bool { item.max > 1 ? count(item.id) >= item.max : has(item.id) }

    /// Uses up one of something (a spare battery, a golden snack).
    @discardableResult
    func use(_ id: String) -> Bool {
        guard count(id) > 0 else { return false }
        stock[id] = count(id) - 1
        save()
        return true
    }

    private func save() {
        d.set(bits, forKey: "bits")
        d.set(Array(owned).sorted(), forKey: "owned")
        d.set(stock, forKey: "stock")
    }
}

/// The TURBO switch: faster games, double bits.
enum Turbo {
    static var on: Bool { Wallet.shared.turbo && Wallet.shared.has("turbo") }
    /// How much faster a game runs with TURBO on. Each game reads `on` once when it starts
    /// and keeps it, so flipping the switch mid-game changes neither its speed nor its pay.
    static let factor = 1.3
}

/// How many bits a finished game pays. Harder games pay more; TURBO doubles it.
enum Payout {
    static func bits(_ game: String, score: Int, won: Bool, _ d: Difficulty) -> Int {
        let base: Double
        switch game {
        case "bugs": base = Double(score) / 150 + (won ? 10 : 0)
        case "snake": base = Double(score) / 12
        // Bonus rounds have no end; a very long number still pays a sensible amount.
        case "dialup": base = Double(min(score, 30)) * 1.5 + (won ? 8 : 0)
        case "sectors": base = won ? 12 : 2
        case "defrag": base = won ? 6 : 0
        case "pinball": base = Double(score) / 10_000
        case "quest": base = won ? 8 : 0
        case "hiccup": return score
        default: base = 0
        }
        return Int((base * d.pick(1.0, 1.5, 2.0)).rounded())
    }
}

// MARK: - the Halcyon Store's shelves

struct StoreItem: Identifiable {
    enum Shelf: Int, CaseIterable { case hardware, pet, desktop }
    enum Kind: Equatable { case hardware, hat(Int), toy, wallpaper, saver, battery, snack }
    let id: String
    let shelf: Shelf
    let kind: Kind
    let name: L
    let blurb: L
    let price: Int
    let icon: [String]
    /// Things that get used up can be stocked up to this many.
    var max = 1
}

enum Catalog {
    static let hardware = ["turbo", "gfx", "sound", "modem"]

    static let items: [StoreItem] = [
        StoreItem(id: "turbo", shelf: .hardware, kind: .hardware,
                  name: L("Turbo Button", "加速按钮", "Botón Turbo"),
                  blurb: L("Puts a TURBO switch on the taskbar. Y2K Bugs, Byte Snake, Dial-Up and Pinball run faster and pay double bits.",
                           "在任务栏上装一个 TURBO 开关。千年虫、贪吃蛇、拨号上网和弹珠台会变快，奖励的比特翻倍。",
                           "Pone un interruptor TURBO en la barra de tareas. Bichos Y2K, Byte Snake, Módem y Pinball van más rápido y pagan el doble de bits."),
                  price: 150, icon: PixelArt.turboKit),
        StoreItem(id: "gfx", shelf: .hardware, kind: .hardware,
                  name: L("Halcyon Color 32", "Halcyon 32 色显卡", "Halcyon Color 32"),
                  blurb: L("A graphics card with 16 more colours for Paint and Pixel Camera, including skin tones and soft greys.",
                           "一块显卡，给画图和像素相机多加 16 种颜色，包括肤色和柔和的灰色。",
                           "Una tarjeta gráfica con 16 colores más para Paint y Cámara Píxel, con tonos de piel y grises suaves."),
                  price: 300, icon: PixelArt.gfxCard),
        StoreItem(id: "sound", shelf: .hardware, kind: .hardware,
                  name: L("SoundWave 16", "声浪 16 声卡", "SoundWave 16"),
                  blurb: L("A sound card with two new Tune Box instruments: Pluck and Synth.",
                           "一块声卡，给音乐盒加两种新乐器：拨弦和合成器。",
                           "Una tarjeta de sonido con dos instrumentos nuevos para la Caja de música: Pulsado y Sintetizador."),
                  price: 250, icon: PixelArt.soundCard),
        StoreItem(id: "modem", shelf: .hardware, kind: .hardware,
                  name: L("56k Modem", "56k 调制解调器", "Módem de 56k"),
                  blurb: L("Navigator dials in and loads pages four times faster. Downloads too.",
                           "领航员拨号和打开网页快四倍，下载也一样。",
                           "Navegador marca y carga las páginas cuatro veces más rápido. Las descargas también."),
                  price: 120, icon: PixelArt.modem),
        StoreItem(id: "battery", shelf: .hardware, kind: .battery,
                  name: L("Spare Battery", "备用电池", "Batería de repuesto"),
                  blurb: L("Keeps your Uptime going if you miss a day. You can keep up to 3.",
                           "如果你漏掉一天，它能保住你的连续运行天数。最多可以存 3 个。",
                           "Mantiene tu racha si te saltas un día. Puedes guardar hasta 3."),
                  price: 60, icon: PixelArt.battery, max: 3),

        StoreItem(id: "hat-top", shelf: .pet, kind: .hat(PetArt.Hat.topHat),
                  name: L("Top Hat", "高礼帽", "Sombrero de copa"),
                  blurb: L("Very fancy. Your pet will want to be called \"sir\" or \"madam\".", "非常讲究。你的宠物会希望你叫它“先生”或“女士”。", "Muy elegante. Tu mascota querrá que la llamen \"señor\" o \"señora\"."),
                  price: 80, icon: PixelArt.hatIcon(PetArt.Hat.topHat)),
        StoreItem(id: "hat-wizard", shelf: .pet, kind: .hat(PetArt.Hat.wizard),
                  name: L("Wizard Hat", "巫师帽", "Gorro de mago"),
                  blurb: L("Does not make your pet magic. Probably.", "不会让你的宠物变得会魔法。大概吧。", "No hace que tu mascota sea mágica. Seguramente."),
                  price: 100, icon: PixelArt.hatIcon(PetArt.Hat.wizard)),
        StoreItem(id: "hat-cowboy", shelf: .pet, kind: .hat(PetArt.Hat.cowboy),
                  name: L("Cowboy Hat", "牛仔帽", "Sombrero vaquero"),
                  blurb: L("For walking along the taskbar like it's the Wild West.", "戴上它，在任务栏上走得像在西部荒野。", "Para pasear por la barra de tareas como en el Lejano Oeste."),
                  price: 80, icon: PixelArt.hatIcon(PetArt.Hat.cowboy)),
        StoreItem(id: "hat-halo", shelf: .pet, kind: .hat(PetArt.Hat.halo),
                  name: L("Halo", "光环", "Aureola"),
                  blurb: L("For a very good pet. Even if it ate your README.", "送给非常乖的宠物。就算它吃过你的 README。", "Para una mascota muy buena. Aunque se comiera tu README."),
                  price: 150, icon: PixelArt.hatIcon(PetArt.Hat.halo)),
        StoreItem(id: "hat-propeller", shelf: .pet, kind: .hat(PetArt.Hat.propeller),
                  name: L("Propeller Cap", "螺旋桨帽", "Gorra con hélice"),
                  blurb: L("It spins in your imagination.", "它会在你的想象里转起来。", "Gira en tu imaginación."),
                  price: 60, icon: PixelArt.hatIcon(PetArt.Hat.propeller)),
        StoreItem(id: "toy-ball", shelf: .pet, kind: .toy,
                  name: L("Bouncy Ball", "弹力球", "Pelota saltarina"),
                  blurb: L("Lives in the pet's room. Playing is even more fun with it.", "放在宠物的房间里。有了它，玩耍更开心。", "Vive en el cuarto de tu mascota. Jugar es aún más divertido."),
                  price: 40, icon: PetArt.ball),
        StoreItem(id: "toy-duck", shelf: .pet, kind: .toy,
                  name: L("Rubber Duck", "橡皮鸭", "Patito de goma"),
                  blurb: L("Makes bath time fun. Squeak!", "让洗澡变得好玩。吱吱！", "Hace divertida la hora del baño. ¡Cuac!"),
                  price: 40, icon: PixelArt.duck),
        StoreItem(id: "toy-yarn", shelf: .pet, kind: .toy,
                  name: L("Ball of Yarn", "毛线球", "Ovillo de lana"),
                  blurb: L("Your pet plays with it by itself, even when you're away.", "就算你不在，宠物也会自己玩它。", "Tu mascota juega sola con él, aunque no estés."),
                  price: 40, icon: PixelArt.yarn),
        StoreItem(id: "snack-gold", shelf: .pet, kind: .snack,
                  name: L("Golden Snack", "金色点心", "Bocadillo dorado"),
                  blurb: L("Fills your pet up and gives extra experience. Find it in the Feed tray. You can keep up to 5.",
                           "能让宠物吃饱，还能多得经验。在喂食盘里找到它。最多可以存 5 个。",
                           "Llena a tu mascota y le da experiencia extra. Está en la bandeja de comida. Puedes guardar hasta 5."),
                  price: 25, icon: PixelArt.goldSnack, max: 5),

        StoreItem(id: "wp-sky", shelf: .desktop, kind: .wallpaper,
                  name: L("Night Sky", "夜空", "Cielo nocturno"),
                  blurb: L("A wallpaper with twinkling stars.", "一张满是闪烁星星的壁纸。", "Un fondo con estrellas que titilan."),
                  price: 40, icon: PixelArt.shootingStar),
        StoreItem(id: "wp-circuit", shelf: .desktop, kind: .wallpaper,
                  name: L("Circuit Board", "电路板", "Placa de circuito"),
                  blurb: L("A wallpaper for people who like to see the inside of things.", "给喜欢看东西内部的人的壁纸。", "Un fondo para quien quiere ver las cosas por dentro."),
                  price: 40, icon: PixelArt.gfxCard),
        StoreItem(id: "wp-checkers", shelf: .desktop, kind: .wallpaper,
                  name: L("Checkers", "棋盘格", "Damas"),
                  blurb: L("Teal and orange squares, very 1996.", "青绿色和橙色的格子，非常 1996。", "Cuadros turquesa y naranja, muy de 1996."),
                  price: 40, icon: PixelArt.flipbook),
        StoreItem(id: "wp-clouds", shelf: .desktop, kind: .wallpaper,
                  name: L("Clouds", "白云", "Nubes"),
                  blurb: L("Soft pixel clouds on a blue sky.", "蓝天上柔软的像素白云。", "Nubes de píxeles en un cielo azul."),
                  price: 40, icon: PixelArt.globe),
        StoreItem(id: "saver-stars", shelf: .desktop, kind: .saver,
                  name: L("Starfield", "星际飞行", "Campo de estrellas"),
                  blurb: L("A screen saver: fly through space at warp speed.", "一个屏幕保护程序：以曲速穿越太空。", "Un salvapantallas: vuela por el espacio a toda velocidad."),
                  price: 80, icon: PixelArt.shootingStar),
        StoreItem(id: "saver-lava", shelf: .desktop, kind: .saver,
                  name: L("Lava Lamp", "熔岩灯", "Lámpara de lava"),
                  blurb: L("A screen saver: slow blobs of colour, very relaxing.", "一个屏幕保护程序：慢慢飘动的彩色泡泡，非常放松。", "Un salvapantallas: burbujas de color lentas, muy relajante."),
                  price: 80, icon: PixelArt.mystery),
    ]

    static func item(_ id: String) -> StoreItem? { items.first { $0.id == id } }

    /// Half price today: a different item every day, the same one for everyone.
    static var dealID: String {
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: Daily.shared.today) &* 977)
        return items[Int.random(in: 0..<items.count, using: &rng)].id
    }

    static func price(_ item: StoreItem) -> Int { item.id == dealID ? item.price / 2 : item.price }
}

extension PixelArt {
    /// A pet hat drawn on a 16×16 icon.
    static func hatIcon(_ h: Int) -> [String] {
        let rows = PetArt.hats[h % PetArt.hats.count].rows
        let w = rows.map(\.count).max() ?? 0
        let pad = String(repeating: ".", count: max(0, (16 - w) / 2))
        let top = max(0, (16 - rows.count) / 2)
        let blank = String(repeating: ".", count: 16)
        var out = Array(repeating: blank, count: top)
        for r in rows { out.append(String((pad + r + blank).prefix(16))) }
        while out.count < 16 { out.append(blank) }
        return out
    }
}

// MARK: - Hall of Fame

struct ScoreEntry: Codable, Equatable {
    var name: String
    var score: Int
    var mine = false
}

/// Arcade high-score tables for the games with scores. They start with the scores Wren,
/// Jun, Mom, Gary and Floppy left in 1999. Beat Wren's and Wren writes to you.
enum HallOfFame {
    struct Game {
        let id: String
        let kind: AppKind
        /// Bad Sectors is a race: the fastest time wins.
        var lowerWins = false
    }

    static let games = [Game(id: "bugs", kind: .bugs), Game(id: "snake", kind: .snake), Game(id: "dialup", kind: .dialup),
                        Game(id: "sectors", kind: .sectors, lowerWins: true), Game(id: "pinball", kind: .pinball)]
    static let size = 5

    static func game(_ id: String) -> Game? { games.first { $0.id == id } }

    /// Who was who in 1999.
    static let legend: [(String, L)] = [
        ("WRN", L("Wren", "小雀", "Wren")), ("JUN", L("Jun", "小君", "Jun")), ("MOM", L("Wren's mom", "小雀的妈妈", "La mamá de Wren")),
        ("GRY", L("Gary, Halcyon art department", "加里，Halcyon 美术部", "Gary, departamento de arte de Halcyon")),
        ("FLP", L("Floppy the hamster", "仓鼠软软", "Disquete, el hámster")), ("ECO", L("???", "???", "???")),
    ]

    /// Scores from Wren's 1999 notebook, best first.
    static func defaults(_ game: String, _ d: Difficulty) -> [ScoreEntry] {
        let names = ["WRN", "JUN", "MOM", "GRY", "FLP"]
        let table: [Int]
        switch game {
        // Y2K Bugs has combos and the Millennium Bug, Snake has apple combos.
        case "bugs": table = d.pick([2800, 2400, 1700, 1000, 200], [2600, 2200, 1500, 900, 150], [2200, 1900, 1200, 750, 100])
        case "snake": table = d.pick([375, 325, 225, 150, 30], [525, 490, 300, 190, 45], [450, 375, 250, 175, 20])
        case "dialup":
            // Jun was the Dial-Up champion. Digits dialed back, bonus rounds included.
            let s = d.pick([12, 10, 8, 6, 2], [16, 13, 11, 8, 3], [14, 12, 9, 6, 2])
            return zip(["JUN", "WRN", "MOM", "GRY", "FLP"], s).map { ScoreEntry(name: $0, score: $1) }
        // Seconds to clear a disk with classic rules (Easy 8×10/10, Medium 9×12/17, Hard 10×13/26).
        case "sectors": table = d.pick([35, 45, 65, 100, 999], [70, 85, 120, 180, 999], [140, 170, 240, 360, 999])
        // Missions, their bonuses and extra balls.
        case "pinball": table = d.pick([200_000, 160_000, 100_000, 65_000, 5_000], [160_000, 130_000, 80_000, 50_000, 3_000], [120_000, 100_000, 60_000, 40_000, 2_000])
        default: table = [0, 0, 0, 0, 0]
        }
        return zip(names, table).map { ScoreEntry(name: $0, score: $1) }
    }

    private static var store: [String: [ScoreEntry]] = {
        guard let data = UserDefaults.standard.data(forKey: "hof"),
              let t = try? JSONDecoder().decode([String: [ScoreEntry]].self, from: data) else { return [:] }
        return t
    }()

    private static func save() {
        if let data = try? JSONEncoder().encode(store) { UserDefaults.standard.set(data, forKey: "hof") }
    }

    static func table(_ game: String, _ d: Difficulty) -> [ScoreEntry] { store["\(game).\(d.key)"] ?? defaults(game, d) }

    /// The games' scoring grew (combos, bonus rounds, missions): saved tables get the new 1999
    /// scores, keep the player's own, and Echo is worked out again. Once.
    static func refreshLegendsOnce() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: "hofScoring2") else { return }
        d.set(true, forKey: "hofScoring2")
        for id in ["bugs", "snake", "dialup", "pinball"] {
            guard let g = game(id) else { continue }
            for level in Difficulty.allCases {
                let key = "\(id).\(level.key)"
                guard let saved = store[key] else { continue }
                let merged = (saved.filter(\.mine) + defaults(id, level)).sorted { better($0.score, than: $1.score, lowerWins: g.lowerWins) }
                store[key] = Array(merged.prefix(size))
            }
        }
        save()
        if Season2.echoScores { addEcho() }
    }

    /// Back to the 1999 scores for one game (when its rules change and old scores no longer compare).
    static func clear(_ game: String) {
        for d in Difficulty.allCases { store["\(game).\(d.key)"] = nil }
        save()
    }

    static func better(_ a: Int, than b: Int, lowerWins: Bool) -> Bool { lowerWins ? a < b : a > b }

    /// Where a score would land in the table (0 = top), or nil if it doesn't make it.
    static func rank(_ game: String, _ d: Difficulty, score: Int) -> Int? {
        guard let g = self.game(game), score > 0 else { return nil }
        let t = table(game, d)
        let i = t.firstIndex { better(score, than: $0.score, lowerWins: g.lowerWins) } ?? t.count
        return i < size ? i : nil
    }

    @discardableResult
    static func insert(_ game: String, _ d: Difficulty, name: String, score: Int) -> Int? {
        guard let i = rank(game, d, score: score) else { return nil }
        var t = table(game, d)
        t.insert(ScoreEntry(name: name, score: score, mine: true), at: i)
        store["\(game).\(d.key)"] = Array(t.prefix(size))
        save()
        return i
    }

    /// The score of someone on the table, if they are still on it.
    static func entryScore(of who: String, _ game: String, _ d: Difficulty) -> Int? {
        table(game, d).first { $0.name == who && !$0.mine }?.score
    }

    /// Wren's 1999 score, which stays the target even after it falls off the table.
    static func wren(_ game: String, _ d: Difficulty) -> Int { defaults(game, d).first { $0.name == "WRN" }?.score ?? 0 }

    /// Echo starts playing at night in the second part of the story: ECO goes on top of every table.
    static func addEcho() {
        for g in games { for d in Difficulty.allCases {
            var t = table(g.id, d)
            // Echo's own entry, not a player who signs as ECO.
            guard !t.contains(where: { $0.name == "ECO" && !$0.mine }), let top = t.first?.score else { continue }
            // A little better than the best score so far (Dial-Up can't go past its last digit).
            let eco = g.lowerWins ? max(1, Int(Double(top) * 0.9)) : Int((Double(top) * 1.1).rounded())
            let i = t.firstIndex { better(eco, than: $0.score, lowerWins: g.lowerWins) } ?? t.count
            t.insert(ScoreEntry(name: "ECO", score: eco), at: i)
            store["\(g.id).\(d.key)"] = Array(t.prefix(size))
        } }
        save()
    }

    static func format(_ game: String, _ score: Int) -> String {
        switch game {
        case "sectors": return String(format: "%d:%02d", score / 60, score % 60)
        case "dialup": return T("{0} digits", score)
        default: return score.formatted()
        }
    }

    /// Initials for the next high score: the last ones typed.
    static var initials: String {
        get { UserDefaults.standard.string(forKey: "initials") ?? "YOU" }
        set { UserDefaults.standard.set(newValue, forKey: "initials") }
    }

    /// After a game: if the score makes the table, ask for initials. Beating Wren's 1999
    /// score brings a certificate and a letter from Wren; beating Echo's gets a cheer.
    static func offer(_ game: String, _ d: Difficulty, score: Int) {
        guard let g = self.game(game), rank(game, d, score: score) != nil else { return }
        let title = g.kind.title
        Notices.shared.show(DialogSpec(title: T("Hall of Fame"),
                                       message: T("New high score in {0}: {1}!\nType your initials:", title, format(game, score)),
                                       icon: PixelArt.trophy, field: initials, buttons: [T("OK")]) { _, raw in
            let clean = String(raw.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(3))
            let name = clean.isEmpty ? "YOU" : clean
            initials = name
            let echo = entryScore(of: "ECO", game, d)
            insert(game, d, name: name, score: score)
            Sound.shared.play(.fanfare)
            if better(score, than: wren(game, d), lowerWins: g.lowerWins) && !Awards.has("wren-\(game)") {
                Awards.earn("wren-\(game)")
                MailBox.shared.deliverSpecial("wrenbeat-\(game)")
            }
            if let e = echo, better(score, than: e, lowerWins: g.lowerWins) {
                Wallet.shared.earn(20, for: T("you beat Echo"))
            }
        })
    }
}

// MARK: - certificates

struct Award {
    let id: String
    let title: L
    let detail: L
    let icon: [String]
    let bits: Int
    /// Secret ones show as "???" until earned.
    var secret = false
}

/// Certificates: little goals all over Halcyon. Each one pays bits and can be shared.
enum Awards {
    static let all: [Award] = [
        Award(id: "first-bits", title: L("First Paycheck", "第一笔工资", "Primera paga"), detail: L("Earn your first bits.", "赚到你的第一笔比特。", "Gana tus primeros bits."), icon: PixelArt.coin, bits: 10),
        Award(id: "shopper", title: L("Window Shopper", "逛街达人", "De compras"), detail: L("Buy something in the Halcyon Store.", "在 Halcyon 商店买一样东西。", "Compra algo en la Tienda Halcyon."), icon: PixelArt.store, bits: 20),
        Award(id: "hardware", title: L("Fully Upgraded", "全面升级", "Mejorado del todo"), detail: L("Install all four hardware upgrades.", "装上全部四个硬件升级。", "Instala las cuatro mejoras de hardware."), icon: PixelArt.gfxCard, bits: 100),
        Award(id: "uptime-7", title: L("One Week Strong", "坚持一周", "Una semana seguida"), detail: L("Reach 7 days of Uptime.", "连续运行 7 天。", "Llega a 7 días de racha."), icon: PixelArt.uptime, bits: 30),
        Award(id: "uptime-30", title: L("Month of Calm", "安静的一个月", "Un mes de calma"), detail: L("Reach 30 days of Uptime.", "连续运行 30 天。", "Llega a 30 días de racha."), icon: PixelArt.uptime, bits: 100),
        Award(id: "pet-grown", title: L("All Grown Up", "长大啦", "Ya es mayor"), detail: L("Raise your pet to level 6.", "把宠物养到 6 级。", "Sube a tu mascota al nivel 6."), icon: PixelArt.pet, bits: 50),
        Award(id: "wren-bugs", title: L("Beat Wren: Y2K Bugs", "打败小雀：千年虫", "Ganarle a Wren: Bichos Y2K"), detail: L("Beat Wren's 1999 score in Y2K Bugs.", "在千年虫里打破小雀 1999 年的纪录。", "Supera la puntuación de Wren de 1999 en Bichos Y2K."), icon: PixelArt.bug, bits: 40),
        Award(id: "wren-snake", title: L("Beat Wren: Byte Snake", "打败小雀：贪吃蛇", "Ganarle a Wren: Byte Snake"), detail: L("Beat Wren's 1999 score in Byte Snake.", "在贪吃蛇里打破小雀 1999 年的纪录。", "Supera la puntuación de Wren de 1999 en Byte Snake."), icon: PixelArt.snake, bits: 40),
        Award(id: "wren-dialup", title: L("Beat Wren: Dial-Up", "打败小雀：拨号上网", "Ganarle a Wren: Módem"), detail: L("Dial more digits than Wren did in 1999.", "拨出的数字比小雀 1999 年的还多。", "Marca más dígitos que Wren en 1999."), icon: PixelArt.modem, bits: 40),
        Award(id: "wren-sectors", title: L("Beat Wren: Bad Sectors", "打败小雀：坏道扫雷", "Ganarle a Wren: Sectores dañados"), detail: L("Clear a disk faster than Wren did in 1999.", "比小雀 1999 年更快地清完一张磁盘。", "Limpia un disco más rápido que Wren en 1999."), icon: PixelArt.sectors, bits: 40),
        Award(id: "wren-pinball", title: L("Beat Wren: Pinball", "打败小雀：弹珠台", "Ganarle a Wren: Pinball"), detail: L("Beat Wren's 1999 score in Desktop Pinball.", "在桌面弹珠台里打破小雀 1999 年的纪录。", "Supera la puntuación de Wren de 1999 en Pinball de escritorio."), icon: PixelArt.pinball, bits: 40),
        Award(id: "hard", title: L("Hard as Nails", "硬核玩家", "Duro de pelar"), detail: L("Win any game on Hard.", "在困难难度下赢一局游戏。", "Gana cualquier juego en Difícil."), icon: PixelArt.sectors, bits: 30),
        Award(id: "daily-7", title: L("Daily Habit", "每日习惯", "Costumbre diaria"), detail: L("Solve 7 Daily Defrags.", "完成 7 道每日磁盘整理。", "Resuelve 7 Desfragmentar diarios."), icon: PixelArt.defrag, bits: 50),
        Award(id: "pinball-big", title: L("Flipper Master", "弹珠大师", "Maestro del pinball"), detail: L("Score 500,000 in one game of Pinball.", "在一局弹珠台里拿到 500,000 分。", "Consigue 500.000 puntos en una partida de Pinball."), icon: PixelArt.pinball, bits: 60),
        Award(id: "snake-battle", title: L("Two's Company", "两人成行", "Dos son compañía"), detail: L("Finish a Byte Snake battle with a friend.", "和朋友打完一场贪吃蛇对战。", "Termina una batalla de Byte Snake con alguien."), icon: PixelArt.snake, bits: 20),
        Award(id: "virus", title: L("Antivirus", "杀毒高手", "Antivirus"), detail: L("Catch Mr. Wiggles.", "抓住扭扭先生。", "Atrapa al Señor Meneos."), icon: PixelArt.virus, bits: 20),
        Award(id: "cleanup", title: L("Clean Sweep", "大扫除", "Limpieza total"), detail: L("Clean up a full disk.", "清理一次满了的磁盘。", "Limpia un disco lleno."), icon: PixelArt.trash, bits: 20),
        Award(id: "power", title: L("Night Light", "小夜灯", "Lucecita"), detail: L("Find your pet in a power cut.", "在停电的时候找到你的宠物。", "Encuentra a tu mascota en un apagón."), icon: PixelArt.about, bits: 20),
        Award(id: "mystery", title: L("Finders Keepers", "谁捡到归谁", "El que lo encuentra"), detail: L("Open a mystery file.", "打开一个神秘文件。", "Abre un archivo misterioso."), icon: PixelArt.mystery, bits: 10),
        Award(id: "night-owl", title: L("Night Owl", "夜猫子", "Búho nocturno"), detail: L("Turn on Halcyon at 3 AM.", "在凌晨 3 点打开 Halcyon。", "Enciende Halcyon a las 3 de la mañana."), icon: PixelArt.echo, bits: 30, secret: true),
        Award(id: "wish", title: L("Make a Wish", "许个愿", "Pide un deseo"), detail: L("Catch the shooting star at 11:11.", "在 11:11 抓住流星。", "Atrapa la estrella fugaz a las 11:11."), icon: PixelArt.shootingStar, bits: 11, secret: true),
        Award(id: "quake", title: L("Earthquake!", "地震啦！", "¡Terremoto!"), detail: L("Shake your iPhone.", "摇一摇你的 iPhone。", "Agita tu iPhone."), icon: PixelArt.quake, bits: 10, secret: true),
        Award(id: "prompt", title: L("Hacker", "黑客", "Hacker"), detail: L("Find Halcyon Prompt.", "找到 Halcyon 命令行。", "Encuentra Halcyon Prompt."), icon: PixelArt.prompt, bits: 20, secret: true),
        Award(id: "busy-desk", title: L("Busy Desk", "忙碌的桌面", "Escritorio ocupado"), detail: L("Have 8 windows open at once.", "同时打开 8 个窗口。", "Ten 8 ventanas abiertas a la vez."), icon: PixelArt.computer, bits: 15),
        Award(id: "camera", title: L("Say Cheese", "茄子！", "Di patata"), detail: L("Save a Pixel Camera photo.", "保存一张像素相机的照片。", "Guarda una foto de Cámara Píxel."), icon: PixelArt.camera, bits: 15),
        Award(id: "flipbook", title: L("Animator", "动画师", "Animador"), detail: L("Save a flipbook with 4 frames in Paint.", "在画图里保存一个有 4 帧的翻页动画。", "Guarda en Paint una animación de 4 fotogramas."), icon: PixelArt.flipbook, bits: 20),
        Award(id: "composer", title: L("Composer", "作曲家", "Compositor"), detail: L("Make your own song your startup sound.", "把你自己写的歌设为开机音乐。", "Usa una canción tuya como sonido de inicio."), icon: PixelArt.notes, bits: 20),
        Award(id: "trip", title: L("Explorer", "探险家", "Explorador"), detail: L("Your pet came back from an adventure.", "你的宠物探险回来了。", "Tu mascota volvió de una aventura."), icon: PixelArt.suitcase, bits: 15),
        Award(id: "visit", title: L("Pen Pal", "笔友", "Amigo por carta"), detail: L("Send your pet to visit a friend.", "让你的宠物去拜访朋友。", "Manda a tu mascota de visita a casa de alguien."), icon: PixelArt.suitcase, bits: 25),
        Award(id: "guest", title: L("Good Host", "好主人", "Buen anfitrión"), detail: L("Look after a visiting pet.", "照顾一只来做客的宠物。", "Cuida a una mascota de visita."), icon: PixelArt.pet, bits: 25),
        Award(id: "dance", title: L("Dance Party", "舞会", "Fiesta de baile"), detail: L("Play a song in Tune Box and watch your pet dance.", "在音乐盒里放一首歌，看你的宠物跳舞。", "Pon una canción en la Caja de música y mira bailar a tu mascota."), icon: PixelArt.notes, bits: 15),
        Award(id: "surfer", title: L("Web Surfer", "网上冲浪", "Surfista de la red"), detail: L("Visit every website in Navigator.", "在领航员里逛遍每一个网站。", "Visita todas las webs en Navegador."), icon: PixelArt.globe, bits: 40),
        Award(id: "guestbook", title: L("I Was Here", "到此一游", "Estuve aquí"), detail: L("Sign a guestbook.", "在留言簿上签名。", "Firma un libro de visitas."), icon: PixelArt.notepad, bits: 10),
        Award(id: "download", title: L("Downloader", "下载达人", "Descargador"), detail: L("Download a file in Navigator.", "在领航员里下载一个文件。", "Descarga un archivo en Navegador."), icon: PixelArt.floppyDisk, bits: 10),
        Award(id: "secret-page", title: L("View Source", "查看源代码", "Ver código fuente"), detail: L("Find the hidden page on Wren's homepage.", "找到小雀主页上的隐藏页面。", "Encuentra la página oculta en la web de Wren."), icon: PixelArt.lock, bits: 30, secret: true),
        Award(id: "code", title: L("Code Breaker", "密码破译者", "Descifrador"), detail: L("Open Wren's locked letter.", "打开小雀上了锁的信。", "Abre la carta con candado de Wren."), icon: PixelArt.lock, bits: 40),
        Award(id: "echo", title: L("Midnight Friend", "午夜的朋友", "Amigo de medianoche"), detail: L("Stay with Echo until midnight.", "陪回声一起等到午夜。", "Acompaña a Eco hasta la medianoche."), icon: PixelArt.echo, bits: 100, secret: true),
        Award(id: "weekly-gold", title: L("Champion of the Week", "本周冠军", "Campeón de la semana"), detail: L("Win gold in a Halcyon Weekly challenge.", "在 Halcyon 周刊的挑战里拿到金牌。", "Gana el oro en un reto de Halcyon Semanal."), icon: PixelArt.medal(2), bits: 30),
        Award(id: "weekly-five", title: L("Weekly Regular", "每周常客", "Fiel al Semanal"), detail: L("Win a medal in five different weeks.", "在五个不同的星期里拿到奖牌。", "Gana una medalla en cinco semanas distintas."), icon: PixelArt.medal(1), bits: 60),
    ]

    static func award(_ id: String) -> Award? { all.first { $0.id == id } }

    private static var earned: [String: Double] = UserDefaults.standard.dictionary(forKey: "awards") as? [String: Double] ?? [:]

    static func has(_ id: String) -> Bool { earned[id] != nil }
    static func date(_ id: String) -> Date? { earned[id].map { Date(timeIntervalSince1970: $0) } }
    static var count: Int { all.filter { has($0.id) }.count }

    /// Hands out a certificate once: a toast, a little fanfare and its bits.
    static func earn(_ id: String) {
        guard !has(id), let a = award(id) else { return }
        guard Thread.isMainThread else { DispatchQueue.main.async { earn(id) }; return }
        earned[id] = Date().timeIntervalSince1970
        UserDefaults.standard.set(earned, forKey: "awards")
        AwardsWatch.shared.changed += 1
        Toasts.shared.show(T("Certificate: {0}", a.title.text), icon: PixelArt.certificate, open: .fame)
        Wallet.shared.earn(a.bits, quiet: true)
    }
}

/// Lets the Hall of Fame window redraw when a certificate or a weekly medal arrives.
final class AwardsWatch: ObservableObject {
    static let shared = AwardsWatch()
    @Published var changed = 0
}

// MARK: - message boxes over the desktop

/// Dialogs any part of Halcyon can raise over the desktop, one at a time
/// (high-score initials, mystery files, a pet coming home).
final class Notices: ObservableObject {
    static let shared = Notices()
    @Published var current: DialogSpec? {
        didSet { if current == nil { DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.next() } } }
    }
    private var queue: [(spec: DialogSpec, whenFree: Bool)] = []

    /// `whenFree`: news that comes on its own clock (a pet coming home), which also waits
    /// until no game is in front, so it never covers a game that is still running.
    func show(_ d: DialogSpec, whenFree: Bool = false) {
        queue.append((d, whenFree))
        if current == nil { next() }
    }

    /// Something has the whole screen: Echo's midnight, the hiccups, a surprise or a secret.
    static var takeover: Bool {
        Midnight.shared.since != nil || DeskActions.desk?.hiccup == true
            || Surprises.shared.active != nil || Surprises.shared.secret != nil
    }

    static var gameInFront: Bool { DeskActions.desk?.active?.kind.isGame ?? false }

    private func next() {
        guard current == nil, let head = queue.first else { return }
        if Self.takeover || (head.whenFree && Self.gameInFront) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.next() }
            return
        }
        current = queue.removeFirst().spec
    }
}

extension Events {
    /// A game ended: pay its bits, hand out certificates and offer the Hall of Fame.
    /// Safe to call from a game's drawing pass: the work happens on the next turn of the run loop.
    /// `turbo` is whether that game ran with TURBO (only the four games it speeds up pass true).
    static func finish(_ game: String, score: Int, won: Bool, difficulty: Difficulty, turbo: Bool = false) {
        DispatchQueue.main.async {
            let pay = Payout.bits(game, score: score, won: won, difficulty) * (turbo && game != "hiccup" ? 2 : 1)
            if pay > 0 { Wallet.shared.earn(pay, for: AppKind(rawValue: game)?.title ?? T("Halcyon")) }
            if won && difficulty == .hard { Awards.earn("hard") }
            Weekly.record(game, score: score, won: won, difficulty: difficulty)
            Challenges.shared.check(game, score: score, won: won, difficulty: difficulty)
            HallOfFame.offer(game, difficulty, score: score)
        }
    }
}
