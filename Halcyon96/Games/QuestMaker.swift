import SwiftUI

/// QUEST MAKER: paint a 12×12 adventure with tiles, then press Play and walk it.
struct QuestView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var disk = Disk.shared
    @State private var level = QuestLevel()
    @State private var brush = QTile.wall
    @State private var play: QuestPlay?
    @State private var fileID: UUID?
    @State private var name = "UNTITLED.LVL"
    @State private var dirty = false
    @State private var undo: [QuestLevel] = []
    @State private var stroking = false
    @State private var note = ""
    @State private var dialog: DialogSpec?
    @State private var picker: PickerSpec?

    var body: some View {
        MenuHost(menus: menus) {
            VStack(spacing: 6) {
                topBar
                GeometryReader { geo in
                    let cell = floor(min(geo.size.width, geo.size.height) / CGFloat(QuestLevel.w) * 3) / 3
                    let side = cell * CGFloat(QuestLevel.w)
                    QuestBoard(level: level, play: play, cell: cell)
                        .frame(width: side, height: side)
                        .contentShape(Rectangle())
                        .gesture(editGesture(cell), including: play == nil ? .all : .none)
                        .simultaneousGesture(swipeGesture, including: play != nil ? .all : .none)
                        .overlay { if let p = play, p.dead || p.won { result(p) } }
                        .padding(UI.px * 2)
                        .bevel(.sunken, fill: UI.shadow)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if play == nil { palette } else { pad }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 4)
        }
        .dialog($dialog)
        .filePicker($picker)
        .onAppear(perform: load)
        .onChange(of: disk.file(fileID)?.name) { _, renamed in
            if let n = renamed, n != name { name = n; updateTitle() }
        }
    }

    // MARK: pieces

    private var topBar: some View {
        HStack(spacing: 6) {
            Button { stopPlaying() } label: { Text(T("Edit")).frame(width: 54) }
                .buttonStyle(ToggleStyle(on: play == nil))
            Button { startPlaying() } label: { Text(T("\u{25b6} Play")).frame(width: 64) }
                .buttonStyle(ToggleStyle(on: play != nil))
            Spacer(minLength: 4)
            Text(status).font(.halcyon()).foregroundStyle(UI.ink).lineLimit(2).multilineTextAlignment(.trailing)
        }
    }

    private var status: String {
        guard let p = play else { return note.isEmpty ? T("Draw your level") : note }
        let total = level.tiles.filter { $0 == QTile.coin.rawValue }.count
        return T("Coins {0}/{1}  Keys {2}  Moves {3}", total - p.coinsLeft, total, p.keys, p.moves)
    }

    private var palette: some View {
        VStack(spacing: 4) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(42), spacing: 4), count: 7), spacing: 4) {
                ForEach(QTile.allCases, id: \.self) { t in
                    Button { brush = t; Sound.shared.play(.click, volume: 0.5) } label: {
                        QuestTileIcon(tile: t, size: 30)
                            .frame(width: 42, height: 36)
                            .offset(x: brush == t ? UI.px : 0, y: brush == t ? UI.px : 0)
                            .background(brush == t ? AnyView(ZStack { UI.face; Dither(color: .white) }) : AnyView(UI.face))
                            .overlay(BevelBorder(style: brush == t ? .pressed : .raised))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(T(t.name))
                    .accessibilityAddTraits(brush == t ? .isSelected : [])
                }
            }
            Text("\(T(brush.name)): \(T(Self.hint(brush)))")
                .font(.halcyon())
                .foregroundStyle(UI.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                .padding(.horizontal, 6)
                .bevel(.thinSunken)
        }
    }

    private var pad: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(spacing: 6) {
                Button(T("Start Over")) { restart() }
                Button(T("Stop")) { stopPlaying() }
            }
            .buttonStyle(.retro(minWidth: 76))
            Spacer(minLength: 0)
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow { Color.clear.frame(width: 1, height: 1); arrow(0, -1); Color.clear.frame(width: 1, height: 1) }
                GridRow { arrow(-1, 0); Color.clear.frame(width: 44, height: 38); arrow(1, 0) }
                GridRow { Color.clear.frame(width: 1, height: 1); arrow(0, 1); Color.clear.frame(width: 1, height: 1) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .frame(height: 128)
    }

    private func arrow(_ dx: Int, _ dy: Int) -> some View {
        Button { step(dx, dy) } label: {
            Sprite(rows: Self.arrowSprite(dx, dy), pixel: UI.px * 1.5)
                .frame(width: 48, height: 38)
        }
        .buttonStyle(.retro)
        .accessibilityLabel(Self.arrowName(dx, dy))
    }

    private func result(_ p: QuestPlay) -> some View {
        VStack(spacing: 8) {
            Text(p.won ? T("Quest complete!") : T("Ouch!")).font(.halcyon(1.5, bold: true)).foregroundStyle(p.won ? UI.teal : Color(hex: 0xC8402E))
            Text(p.won ? T("You made it in {0} moves.", p.moves) : T("Watch out for spikes and slimes.")).font(.halcyon())
            HStack {
                Button(p.won ? T("Play Again") : T("Try Again")) { restart() }.buttonStyle(.retro(bold: true))
                Button(T("Edit")) { stopPlaying() }.buttonStyle(.retro)
            }
        }
        .foregroundStyle(UI.ink)
        .padding(12)
        .bevel(.raised)
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
    }

    // MARK: editing

    private func editGesture(_ cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { g in
                let x = Int(g.location.x / cell), y = Int(g.location.y / cell)
                guard x >= 0, y >= 0, x < QuestLevel.w, y < QuestLevel.h else { return }
                if !stroking { stroking = true; undo.append(level); if undo.count > 40 { undo.removeFirst() } }
                guard level[x, y] != brush else { return }
                if brush == .start {
                    for i in level.tiles.indices where level.tiles[i] == QTile.start.rawValue { level.tiles[i] = QTile.floor.rawValue }
                }
                level[x, y] = brush
                note = ""
                markDirty()
            }
            .onEnded { _ in stroking = false }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 14).onEnded { g in
            let t = g.translation
            if abs(t.width) > abs(t.height) { step(t.width > 0 ? 1 : -1, 0) } else { step(0, t.height > 0 ? 1 : -1) }
        }
    }

    // MARK: playing

    private func startPlaying() {
        guard play == nil else { return }
        guard level.hasStart else {
            dialog = DialogSpec(title: T("Quest Maker"), message: T("Place the Hero first. Pick the little hero from the tiles and tap where the quest begins."))
            return
        }
        play = QuestPlay(level)
        Sound.shared.play(.open)
    }

    private func stopPlaying() {
        guard play != nil else { return }
        play = nil
        Sound.shared.play(.close)
    }

    private func restart() {
        play = QuestPlay(level)
        Sound.shared.play(.click)
    }

    /// Each different level pays once a day, and three levels a day at most, so neither replaying
    /// an easy one nor saving it again under a new name prints money.
    private func payOnce() {
        let d = UserDefaults.standard, today = Daily.shared.today
        var paid = (d.dictionary(forKey: "questPaid") as? [String: Int] ?? [:]).filter { $0.value == today }
        // FNV-1a over the tiles: the same level gives the same key on every launch.
        let key = String(level.tiles.reduce(UInt64(14_695_981_039_346_656_037)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }, radix: 36)
        guard paid[key] == nil, paid.count < 3 else { return }
        paid[key] = today
        d.set(paid, forKey: "questPaid")
        Events.finish("quest", score: 0, won: true, difficulty: .medium)
    }

    private func step(_ dx: Int, _ dy: Int) {
        guard var p = play, !p.dead, !p.won else { return }
        let ev = p.move(dx, dy)
        play = p
        if ev.contains(.won) { Sound.shared.play(.solved); Events.win("quest"); payOnce() }
        else if ev.contains(.died) { Sound.shared.play(.ouch); Events.ouch() }
        else if ev.contains(.splash) { Sound.shared.play(.splash) }
        else if ev.contains(.door) { Sound.shared.play(.door) }
        else if ev.contains(.key) { Sound.shared.play(.pickup) }
        else if ev.contains(.coin) { Sound.shared.play(.coin) }
        else if ev.contains(.push) { Sound.shared.play(.push) }
        else if ev.contains(.bump) { Sound.shared.play(.error, volume: 0.35) }
        else if ev.contains(.locked) { Sound.shared.play(.ding, volume: 0.5) }
        else { Sound.shared.play(.step, volume: 0.6) }
    }

    // MARK: menus and files

    private var menus: [MenuSpec] {
        [
            MenuSpec(title: T("File"), items: [
                MenuItem(title: T("New")) { askToSave { replace(QuestLevel(), id: nil, name: "UNTITLED.LVL") } },
                MenuItem(title: T("Open\u{2026}")) { askToSave { openPicker() } },
                MenuItem(title: T("Save")) { save() },
                MenuItem(title: T("Save As\u{2026}")) { saveAs() },
                .divider,
                MenuItem(title: T("Send to a Friend\u{2026}")) {
                    Share.file(DiskFile(name: name, kind: .level, pixels: level.tiles))
                },
                .divider,
                MenuItem(title: T("Close")) { desk.requestClose(win) },
            ]),
            MenuSpec(title: T("Level"), items: [
                MenuItem(title: T("Undo"), enabled: !undo.isEmpty && play == nil) { if let l = undo.popLast() { level = l; markDirty() } },
                MenuItem(title: play == nil ? T("\u{25b6} Play") : T("\u{25a0} Stop")) { play == nil ? startPlaying() : stopPlaying() },
                .divider,
                MenuItem(title: T("Wall Border"), enabled: play == nil) { edit { l in
                    for x in 0..<QuestLevel.w { l[x, 0] = .wall; l[x, QuestLevel.h - 1] = .wall }
                    for y in 0..<QuestLevel.h { l[0, y] = .wall; l[QuestLevel.w - 1, y] = .wall }
                } },
                MenuItem(title: T("Clear Inside"), enabled: play == nil) { edit { l in
                    for y in 1..<(QuestLevel.h - 1) { for x in 1..<(QuestLevel.w - 1) { l[x, y] = .floor } }
                } },
                MenuItem(title: T("Check Level"), enabled: play == nil) { checkLevel() },
            ]),
            MenuSpec(title: T("Samples"), items: samples),
            MenuSpec(title: T("Help"), items: [
                MenuItem(title: T("How to Play")) {
                    dialog = DialogSpec(title: T("Quest Maker"), message: T("EDIT: pick a tile below and paint the board.\n\nPLAY: swipe or use the arrows. Collect every coin, then reach the flag. Keys open doors. Push crates; a crate pushed into water makes a bridge. Slimes step each time you do."), icon: PixelArt.joystick)
                },
            ]),
        ]
    }

    /// Two built-in quests per difficulty; picking one loads it and starts playing.
    private var samples: [MenuItem] {
        var items: [MenuItem] = []
        for d in Difficulty.allCases {
            if d != .easy { items.append(.divider) }
            for lib in QuestLevel.library where lib.difficulty == d.rawValue {
                items.append(MenuItem(title: "\(d.name) \u{00b7} \(lib.name.prefix { $0 != "." })") {
                    askToSave {
                        replace(lib.level, id: nil, name: lib.name)
                        startPlaying()
                    }
                })
            }
        }
        return items
    }

    private func edit(_ change: (inout QuestLevel) -> Void) {
        undo.append(level)
        change(&level)
        markDirty()
    }

    private func checkLevel() {
        guard level.hasStart else { startPlaying(); return }
        note = T("Checking\u{2026}")
        let snapshot = level
        DispatchQueue.global(qos: .userInitiated).async {
            let n = QuestPlay.solve(snapshot, limit: 120_000)
            DispatchQueue.main.async {
                note = ""
                dialog = DialogSpec(title: T("Check Level"),
                                    message: n.map { T("This quest can be won. The shortest way takes {0} moves.", $0) } ?? T("Halcyon could not find a way to win. Make sure every coin and the flag can be reached."),
                                    icon: n == nil ? PixelArt.warning : PixelArt.joystick)
            }
        }
    }

    private static func hint(_ t: QTile) -> String {
        switch t {
        case .floor: "an empty square"
        case .wall, .bush: "blocks the way"
        case .water: "blocks the way until a crate fills it"
        case .coin: "collect them all to raise the flag"
        case .key: "opens one door"
        case .door: "needs a key"
        case .spike: "ouch! do not step here"
        case .box: "push it around"
        case .slimeH: "walks left and right"
        case .slimeV: "walks up and down"
        case .start: "where the quest begins"
        case .goal: "the finish line"
        }
    }

    private func markDirty() {
        if !dirty { dirty = true; updateTitle() }
    }

    private func updateTitle() { win.unsaved = dirty; win.title = "\(name)\(dirty ? "*" : "") - \(T("Quest Maker"))" }

    private func load() {
        win.onCloseRequest = { askToSave { desk.close(win) } }
        if let f = disk.file(win.fileID), f.kind == .level {
            replace(QuestLevel(tiles: f.pixels), id: f.id, name: f.name)
            if f.name.hasPrefix("FIRST") || f.name.hasPrefix("KEYS") || f.name.hasPrefix("SLIMES") { note = T("Tap \u{25b6} Play to try it") }
        } else {
            level[1, 1] = .start
        }
        updateTitle()
    }

    private func replace(_ l: QuestLevel, id: UUID?, name n: String) {
        level = l
        fileID = id
        win.fileID = id
        name = n
        undo = []
        play = nil
        dirty = false
        updateTitle()
    }

    private func openPicker() {
        picker = PickerSpec(title: T("Open Level"), kind: .level) { id in
            if let f = disk.file(id) { replace(QuestLevel(tiles: f.pixels), id: f.id, name: f.name) }
        }
    }

    private func askToSave(then: @escaping () -> Void) {
        guard dirty else { then(); return }
        dialog = DialogSpec(title: T("Quest Maker"), message: T("Save changes to {0}?", name), buttons: [T("Yes"), T("No"), T("Cancel")]) { i, _ in
            if i == 0 { save(then: then) } else if i == 1 { then() }
        }
    }

    private func save(then: (() -> Void)? = nil) {
        guard let id = fileID, var f = disk.file(id), !f.trashed else { saveAs(then: then); return }
        f.pixels = level.tiles
        disk.write(f)
        dirty = false
        updateTitle()
        Sound.shared.play(.seek)
        then?()
    }

    private func saveAs(then: (() -> Void)? = nil) {
        dialog = DialogSpec(title: T("Save Level"), message: T("Level name (8 letters or fewer):"), icon: PixelArt.levelFile,
                            field: name == "UNTITLED.LVL" ? "" : String(name.prefix { $0 != "." }),
                            buttons: [T("Save"), T("Cancel")]) { i, raw in
            guard i == 0 else { return }
            guard let n = Disk.dosName(raw, ext: "LVL") else {
                DispatchQueue.main.async { dialog = DialogSpec(title: T("Quest Maker"), message: T("Please type a name using letters and numbers.")) }
                return
            }
            DispatchQueue.main.async {
                disk.confirmSave(n, current: fileID, window: win, in: desk, ask: { dialog = $0 }) {
                    var f = DiskFile.saving(n, kind: .level, on: disk)
                    f.pixels = level.tiles
                    disk.write(f)
                    fileID = f.id
                    win.fileID = f.id
                    name = n
                    dirty = false
                    updateTitle()
                    Sound.shared.play(.seek)
                    then?()
                }
            }
        }
    }

    /// What VoiceOver calls an arrow button.
    static func arrowName(_ dx: Int, _ dy: Int) -> String {
        dy < 0 ? T("Up") : dy > 0 ? T("Down") : dx < 0 ? T("Left") : T("Right")
    }

    static func arrowSprite(_ dx: Int, _ dy: Int) -> [String] {
        let up = ["...k...", "..kkk..", ".kkkkk.", "kkkkkkk", "..kkk..", "..kkk..", "..kkk.."]
        let grid = up.map(Array.init)
        func at(_ x: Int, _ y: Int) -> Character { grid[y][x] }
        return (0..<7).map { y in
            String((0..<7).map { x -> Character in
                if dy < 0 { return at(x, y) }
                if dy > 0 { return at(x, 6 - y) }
                if dx < 0 { return at(y, x) }
                return at(y, 6 - x)
            })
        }
    }
}

/// Pressed-in when on: the Edit / Play switch.
private struct ToggleStyle: ButtonStyle {
    let on: Bool
    func makeBody(configuration: Configuration) -> some View {
        let down = on || configuration.isPressed
        configuration.label
            .font(.halcyon(bold: on))
            .foregroundStyle(UI.ink)
            .frame(height: 28)
            .offset(x: down ? UI.px : 0, y: down ? UI.px : 0)
            .background(on ? AnyView(ZStack { UI.face; Dither(color: .white) }) : AnyView(UI.face))
            .overlay(BevelBorder(style: down ? .pressed : .raised))
            .contentShape(Rectangle())
    }
}

/// The 8×8 sprites of Quest Maker, cached as paths.
enum QuestArt {
    static let floor = Color(hex: 0xE4E9C9)

    static let sprites: [QTile: [String]] = [
        .wall: ["ssssdsss", "ssssdsss", "dddddddd", "sdssssds", "sdssssds", "dddddddd", "ssssdsss", "ssssdsss"],
        .bush: ["..GGGG..", ".GLLGGG.", "GLGGGLGG", "GGGLGGGG", "GGGGGLGG", ".GGGGGG.", "..GnnG..", "...nn..."],
        .water: ["bbbbbbbb", "bBBbbbbb", "bbbbbbbb", "bbbbbBBb", "bbbbbbbb", "bBBbbbbb", "bbbbbbbb", "bbbbbBBb"],
        .coin: ["........", "..kkkk..", ".kyyYyk.", ".kyYyyk.", ".kyYyyk.", ".kyyyyk.", "..kkkk..", "........"],
        .key: ["........", ".yyy....", "y...y...", "y...yyyy", "y...y.yy", ".yyy....", "........", "........"],
        .door: ["kkkkkkkk", "knnnnnnk", "knOnnOnk", "knnnnnnk", "knnnnnyk", "knOnnOnk", "knnnnnnk", "kkkkkkkk"],
        .spike: ["........", ".k...k..", ".w...w..", "kwk.kwk.", "kgk.kgk.", "kggkkggk", "dddddddd", "........"],
        .box: ["kkkkkkkk", "knOOOOnk", "kOnOOnOk", "kOOnnOOk", "kOOnnOOk", "kOnOOnOk", "knOOOOnk", "kkkkkkkk"],
        .slimeH: ["........", "..pppp..", ".pPpppp.", "ppwkpwkp", "pppppppp", "ppppkppp", ".pppppp.", "........"],
        .slimeV: ["........", "..oooo..", ".oOoooo.", "oowkowko", "oooooooo", "ooookooo", ".oooooo.", "........"],
        .start: ["..tttt..", ".tTTTTt.", "..OOOO..", "..OkOk..", "...OO...", ".tttttt.", "..t..t..", ".kk..kk."],
        .goal: [".k......", ".krrrr..", ".krrrrr.", ".krrrr..", ".k......", ".k......", ".k......", "kkk....."],
    ]
    static let lockedGoal = [".k......", ".kdddd..", ".kddddd.", ".kdddd..", ".k......", ".k......", ".k......", "kkk....."]

    /// Colour → path in 8×8 unit space, built once per sprite.
    private static var cache: [String: [(Color, Path)]] = [:]

    static func paths(_ rows: [String]) -> [(Color, Path)] {
        let key = rows.joined()
        if let c = cache[key] { return c }
        var byChar: [Character: Path] = [:]
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where PixelArt.palette[ch] != nil {
                byChar[ch, default: Path()].addRect(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        let out = byChar.map { (PixelArt.palette[$0.key]!, $0.value) }
        cache[key] = out
        return out
    }

    static func draw(_ rows: [String], in ctx: GraphicsContext, at r: CGRect) {
        var c = ctx
        c.translateBy(x: r.minX, y: r.minY)
        c.scaleBy(x: r.width / 8, y: r.height / 8)
        for (color, path) in paths(rows) { c.fill(path, with: .color(color)) }
    }
}

struct QuestBoard: View {
    let level: QuestLevel
    let play: QuestPlay?
    let cell: CGFloat

    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(QuestArt.floor))
            for y in 0..<QuestLevel.h {
                for x in 0..<QuestLevel.w {
                    let r = CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)
                    let t = play?.tile(x, y) ?? level[x, y]
                    if play == nil {
                        ctx.stroke(Path(r), with: .color(Color(hex: 0xD2D8B4)), lineWidth: 0.5)
                    }
                    if t == .goal, let p = play, p.coinsLeft > 0 {
                        QuestArt.draw(QuestArt.lockedGoal, in: ctx, at: r)
                    } else if let s = QuestArt.sprites[t] {
                        QuestArt.draw(s, in: ctx, at: r)
                    }
                }
            }
            if let p = play {
                for s in p.slimes {
                    let r = CGRect(x: CGFloat(s.x) * cell, y: CGFloat(s.y) * cell, width: cell, height: cell)
                    QuestArt.draw(QuestArt.sprites[s.dx != 0 ? .slimeH : .slimeV]!, in: ctx, at: r)
                }
                let r = CGRect(x: CGFloat(p.px) * cell, y: CGFloat(p.py) * cell, width: cell, height: cell)
                QuestArt.draw(QuestArt.sprites[.start]!, in: ctx, at: r)
                if p.dead {
                    ctx.fill(Path(r.insetBy(dx: -2, dy: -2)), with: .color(Color(hex: 0xC8402E).opacity(0.45)))
                }
            }
        }
    }
}

struct QuestTileIcon: View {
    let tile: QTile
    let size: CGFloat
    var body: some View {
        Canvas { ctx, s in
            ctx.fill(Path(CGRect(origin: .zero, size: s)), with: .color(QuestArt.floor))
            if let rows = QuestArt.sprites[tile] { QuestArt.draw(rows, in: ctx, at: CGRect(origin: .zero, size: s)) }
        }
        .frame(width: size, height: size)
        .overlay(Rectangle().stroke(UI.shadow, lineWidth: 1))
    }
}
