import SwiftUI

/// Halcyon Weekly: one game a week, Monday to Sunday, with three 1999 scores to beat on
/// Medium (Gary's for bronze, Wren's mom's for silver, Wren's for gold), and a newsletter
/// in Mail every week. Everyone gets the same game the same week. It never runs out, so
/// there is always something to play for after the story ends.
enum Weekly {
    static let games = ["bugs", "snake", "dialup", "sectors", "pinball"]
    /// Bits for bronze, silver and gold.
    static let pay = [10, 20, 40]
    /// Whose 1999 score each medal asks you to beat.
    static let rivals = ["GRY", "MOM", "WRN"]
    static let rivalNames = [L("Gary", "加里", "Gary"), L("Wren's mom", "小雀的妈妈", "la mamá de Wren"), L("Wren", "小雀", "Wren")]

    /// Weeks start on Monday; week 0 began on Monday 5 January 2026 (day 4).
    static func week(_ day: Int = Daily.shared.today) -> Int { Int((Double(day - 4) / 7).rounded(.down)) }
    static func daysLeft(_ day: Int = Daily.shared.today) -> Int { 7 - ((day - 4) % 7 + 7) % 7 }
    static func issue(_ week: Int) -> Int { week + 1 }

    /// The week's game: each run of five weeks plays every game once, in a shuffled order,
    /// and never the same game two weeks running.
    static func game(_ week: Int) -> String {
        #if DEBUG
        if let g = Prefs.arg("weeklyGame"), games.contains(g) { return g }
        #endif
        let n = games.count
        let cycle = Int((Double(week) / Double(n)).rounded(.down))
        var o = order(cycle)
        if o.first == order(cycle - 1).last { o.swapAt(0, 1) }
        return o[(week % n + n) % n]
    }

    private static func order(_ cycle: Int) -> [String] {
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: cycle) &+ 0xA11C_E96)
        return games.shuffled(using: &rng)
    }

    /// Bronze, silver and gold scores for a game.
    static func targets(_ game: String) -> [Int] {
        let table = HallOfFame.defaults(game, .medium)
        return rivals.map { who in table.first { $0.name == who }?.score ?? 0 }
    }

    static func lowerWins(_ game: String) -> Bool { HallOfFame.game(game)?.lowerWins ?? false }

    static func medals(_ game: String, best: Int?) -> Int {
        guard let b = best else { return 0 }
        return targets(game).filter { lowerWins(game) ? b < $0 : b > $0 }.count
    }

    static func medalName(_ tier: Int) -> String { [T("Bronze"), T("Silver"), T("Gold")][tier] }

    // MARK: results

    struct Result: Codable {
        var game: String
        var best: Int
    }

    private static var results: [String: Result] = {
        guard let data = UserDefaults.standard.data(forKey: "weekly"),
              let r = try? JSONDecoder().decode([String: Result].self, from: data) else { return [:] }
        return r
    }()

    static func result(_ week: Int) -> Result? { results[String(week)] }

    /// The best score that week, only if it was for that game (a debug -weeklyGame can switch it).
    static func best(_ week: Int, _ game: String) -> Int? {
        result(week).flatMap { $0.game == game ? $0.best : nil }
    }

    /// Every game that ends comes through here (from Events.finish, on the main thread).
    static func record(_ game: String, score: Int, won: Bool, difficulty: Difficulty) {
        let w = week()
        guard game == Self.game(w), difficulty == .medium else { return }
        // A race only counts when it was finished.
        if lowerWins(game) && (!won || score <= 0) { return }
        let old = best(w, game)
        let best = old.map { lowerWins(game) ? min($0, score) : max($0, score) } ?? score
        results[String(w)] = Result(game: game, best: best)
        if let data = try? JSONEncoder().encode(results) { UserDefaults.standard.set(data, forKey: "weekly") }
        AwardsWatch.shared.changed += 1

        let before = medals(game, best: old), after = medals(game, best: best)
        guard after > before else { return }
        let bits = pay[before..<after].reduce(0, +)
        Wallet.shared.earn(bits, quiet: true)
        Sound.shared.play(.fanfare)
        Toasts.shared.show(T("Halcyon Weekly: {0}! +{1} bits", medalName(after - 1), bits), icon: PixelArt.medal(after - 1), open: .fame)
        if after == 3 { Awards.earn("weekly-gold") }
        if results.values.filter({ medals($0.game, best: $0.best) > 0 }).count >= 5 { Awards.earn("weekly-five") }
    }

    // MARK: the newsletter

    static func letter(_ week: Int) -> Letter {
        let g = game(week)
        let name = AppKind(rawValue: g)?.title ?? g
        let t = targets(g).map { HallOfFame.format(g, $0) }
        var body = T("THIS WEEK: {0}, on Medium", name) + "\n"
            + T("Beat {0} for bronze, {1} for silver and {2} for gold. Those are Gary's, Wren's mom's and Wren's scores from 1999. Medals pay 10, 20 and 40 bits.", t[0], t[1], t[2])
        if lowerWins(g) { body += " " + T("Fastest time wins.") }
        body += "\n" + T("Play it from the Hall of Fame: tap Challenges.")

        if let r = result(week - 1), let lastName = AppKind(rawValue: r.game)?.title {
            let m = medals(r.game, best: r.best)
            body += "\n\n" + (m > 0
                ? T("LAST WEEK: {0} in {1}, with {2}. Well done!", medalName(m - 1), lastName, HallOfFame.format(r.game, r.best))
                : T("LAST WEEK: your best in {0} was {1}. No medal this time, but this week is a fresh start.", lastName, HallOfFame.format(r.game, r.best)))
        }
        let tip = tips[(week % tips.count + tips.count) % tips.count]
        let bag = mailbag[(week % mailbag.count + mailbag.count) % mailbag.count]
        body += "\n\n" + T("TIP OF THE WEEK") + "\n" + tip.text + "\n\n" + T("FROM THE MAILBAG") + "\n" + bag.text
        let subject = T("Halcyon Weekly No. {0}", issue(week))
        return Letter(id: "weekly-\(week)", from: .weekly, subject: L(subject, subject, subject), body: L(body, body, body))
    }

    static let tips: [L] = [
        L("Long-press an empty spot on the desktop to make a new folder.",
          "在桌面空白处长按，就能新建一个文件夹。",
          "Mantén pulsado un hueco vacío del escritorio para crear una carpeta nueva."),
        L("Drag a program onto a folder to put it inside. Drag it out of the folder window to put it back.",
          "把程序拖到文件夹上，就能把它放进去。从文件夹窗口里拖出来，它就回到桌面上了。",
          "Arrastra un programa sobre una carpeta para meterlo dentro. Sácalo de la ventana de la carpeta para devolverlo."),
        L("Shake your iPhone on the desktop for an earthquake. Arrange Icons tidies up afterwards.",
          "在桌面上摇一摇 iPhone，就会发生地震。之后点“整理图标”就能收拾好。",
          "Agita el iPhone en el escritorio y habrá un terremoto. Ordenar iconos lo arregla todo después."),
        L("The Turbo Button from the Store makes games faster, and they pay double bits.",
          "商店里的加速按钮会让游戏变快，比特也翻倍。",
          "El botón Turbo de la Tienda acelera los juegos, y pagan el doble de bits."),
        L("Your pet goes exploring while you're away. Its trip diary is saved on drive C:.",
          "你不在的时候，宠物会出去探险。它的旅行日记存在 C 盘里。",
          "Tu mascota sale a explorar cuando no estás. Su diario de viaje se guarda en la unidad C:."),
        L("Paint has a flipbook: tap + to add frames, then share it as a little animation.",
          "画图里有翻页动画：点 + 加一页，然后可以把它当作小动画分享。",
          "Pintar tiene un libro animado: toca + para añadir páginas y compártelo como una pequeña animación."),
        L("Control Panel > Display has a CRT screen with scanlines, just like a 1996 monitor.",
          "控制面板 > 显示 里有带扫描线的 CRT 屏幕，就像 1996 年的显示器。",
          "Panel de control > Pantalla tiene una pantalla CRT con líneas, como un monitor de 1996."),
        L("Pixel Camera turns any photo into a little picture you can open in Paint.",
          "像素相机能把任何照片变成一幅小画，还能在画图里打开。",
          "Cámara Píxel convierte cualquier foto en un dibujito que puedes abrir en Pintar."),
    ]

    static let mailbag: [L] = [
        L("\"My mouse ate my homework.\" Halcyon doesn't use a mouse. Try asking your pet.",
          "“我的鼠标把作业吃了。”Halcyon 不用鼠标。去问问你的宠物吧。",
          "\"Mi ratón se comió los deberes.\" Halcyon no usa ratón. Pregúntale a tu mascota."),
        L("\"How do I make my modem faster?\" Speak to it kindly. Or buy the better modem in the Store.",
          "“怎样让调制解调器快一点？”对它说话温柔点。或者去商店买个更好的。",
          "\"¿Cómo hago que mi módem vaya más rápido?\" Háblale con cariño. O compra uno mejor en la Tienda."),
        L("\"Is 1.44 MB enough for everything?\" It was in 1996.",
          "“1.44 MB 够装下所有东西吗？”在 1996 年是够的。",
          "\"¿1,44 MB es suficiente para todo?\" En 1996, sí."),
        L("\"My screen saver keeps catching fish.\" That's the kingfisher. It's very good at its job.",
          "“我的屏幕保护程序老是在抓鱼。”那是翠鸟。它干这行很在行。",
          "\"Mi salvapantallas no para de pescar.\" Es el martín pescador. Se le da muy bien."),
        L("\"Who is FLP on the high score tables?\" Floppy the hamster. Floppy still holds the record for naps.",
          "“排行榜上的 FLP 是谁？”是仓鼠软软。它至今还保持着打盹的纪录。",
          "\"¿Quién es FLP en las tablas de récords?\" Disquete, el hámster. Aún tiene el récord de siestas."),
        L("\"Why is it called Halcyon?\" A halcyon is a kingfisher. Calm seas, calm computer.",
          "“为什么叫 Halcyon？”Halcyon 就是翠鸟。海面平静，电脑也平静。",
          "\"¿Por qué se llama Halcyon?\" Halcyon es un martín pescador. Mar en calma, ordenador en calma."),
        L("\"Can I put a folder inside a folder?\" Not yet. Our engineers are still looking for the inside of the inside.",
          "“能把文件夹放进文件夹里吗？”还不行。我们的工程师还在寻找里面的里面。",
          "\"¿Puedo meter una carpeta dentro de otra?\" Todavía no. Nuestros ingenieros aún buscan el dentro del dentro."),
        L("\"When does the Weekly come out?\" Every Monday. Set your alarm clock.",
          "“周刊什么时候出？”每个星期一。记得定好闹钟。",
          "\"¿Cuándo sale el Semanal?\" Cada lunes. Pon el despertador."),
    ]
}

/// Hall of Fame > Challenges: the Halcyon Weekly challenge, its medals, today's challenges and past weeks.
struct WeeklyPanel: View {
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var watch = AwardsWatch.shared
    private let gold = Color(hex: 0xF2CF4A), green = Color(hex: 0x7CF08A)

    var body: some View {
        _ = watch.changed
        let w = Weekly.week(), g = Weekly.game(w)
        let kind = AppKind(rawValue: g) ?? .bugs
        let best = Weekly.best(w, g)
        let won = Weekly.medals(g, best: best)
        let targets = Weekly.targets(g)
        let left = Weekly.daysLeft()
        return VStack(spacing: 8) {
            // Scrolls on small screens, where today's challenges and past weeks don't fit below the card.
            ScrollView {
                VStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Sprite(rows: PixelArt.medal(2), pixel: 2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(T("HALCYON WEEKLY No. {0}", Weekly.issue(w))).font(.halcyon(1.2, bold: true)).foregroundStyle(gold)
                                Text(left == 1 ? T("Last day this week!") : T("{0} days left this week", left))
                                    .font(.halcyon()).foregroundStyle(.white.opacity(0.75))
                            }
                        }
                        HStack(spacing: 10) {
                            Sprite(rows: kind.icon, pixel: 2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(kind.title).font(.halcyon(1.25, bold: true)).foregroundStyle(.white)
                                Text(Weekly.lowerWins(g) ? T("On Medium. Fastest time wins.") : T("On Medium."))
                                    .font(.halcyon()).foregroundStyle(.white.opacity(0.75))
                            }
                        }
                        VStack(spacing: 2) {
                            ForEach(0..<3, id: \.self) { i in
                                HStack(spacing: 8) {
                                    Sprite(rows: PixelArt.medal(i), pixel: 1.5)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(Weekly.medalName(i)).font(.halcyon(bold: true))
                                        Text(T("Beat {0}: {1}", Weekly.rivalNames[i].text, HallOfFame.format(g, targets[i]))).font(.halcyon())
                                    }
                                    Spacer(minLength: 4)
                                    Text(won > i ? T("WON") : T("+{0} bits", Weekly.pay[i])).font(.halcyon(bold: true))
                                        .foregroundStyle(won > i ? green : gold)
                                }
                                .foregroundStyle(won > i ? green : .white)
                                .frame(height: 42)
                            }
                        }
                        Text(best.map { T("Your best this week: {0}", HallOfFame.format(g, $0)) } ?? T("You haven't played it this week yet."))
                            .font(.halcyon()).foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: 0x10201C))
                    .overlay(BevelBorder(style: .sunken))

                    ChallengesPanel()
                    pastWeeks(w)
                }
            }
            HStack {
                Spacer()
                Button(T("Play {0}", kind.title)) {
                    // Only Medium counts, so a fresh window starts on Medium (an open one may be
                    // on another level). The player's own level for that game stays as it was.
                    if let open = desk.windows.first(where: { $0.kind == kind }) { desk.close(open) }
                    Prefs.shared.startNext(g, on: .medium)
                    desk.open(kind)
                }
                .buttonStyle(.retro(bold: true))
            }
        }
    }

    /// The last few weeks that were played.
    private func pastWeeks(_ w: Int) -> some View {
        let past = (1...8).compactMap { back -> (Int, Weekly.Result)? in Weekly.result(w - back).map { (w - back, $0) } }.prefix(4)
        return VStack(alignment: .leading, spacing: 4) {
            Text(T("Past weeks:")).font(.halcyon(bold: true))
            if past.isEmpty {
                Text(T("Medals you win will be listed here.")).font(.halcyon()).foregroundStyle(UI.shadow)
            }
            ForEach(Array(past), id: \.0) { week, r in
                let m = Weekly.medals(r.game, best: r.best)
                HStack(spacing: 6) {
                    if m > 0 { Sprite(rows: PixelArt.medal(m - 1), pixel: 1) } else { Color.clear.frame(width: 16, height: 16) }
                    Text(T("No. {0}", Weekly.issue(week))).font(.halcyon()).frame(width: 64, alignment: .leading)
                    Text(AppKind(rawValue: r.game)?.title ?? r.game).font(.halcyon())
                    Spacer()
                    Text(m > 0 ? Weekly.medalName(m - 1) : HallOfFame.format(r.game, r.best)).font(.halcyon(bold: m > 0))
                }
            }
        }
        .foregroundStyle(UI.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
