import SwiftUI

/// BAD SECTORS (扫雷): drive C: hides bad sectors. Scan a cluster to see how many of the eight
/// clusters around it are bad; a cluster with none opens its neighbours by itself. Tag the bad
/// ones and scan every safe cluster to win. Scanning a bad sector crashes the drive.
/// The first scan is always safe, and every disk can be worked out without guessing.
final class SectorGame: ObservableObject {
    enum State { case ready, playing, won, lost }

    struct Cell {
        var bad = false
        var scanned = false
        var tagged = false
        /// Bad sectors among the eight clusters around this one.
        var count = 0
    }

    @Published var level: Difficulty
    @Published var cells: [Cell] = []
    @Published var state = State.ready
    @Published var tagMode = false
    @Published var started: Date?
    @Published var finished: Date?
    @Published var newBest = false
    /// The bad sector that crashed the drive.
    @Published var crashed: Int?
    /// The clusters the last scan opened and where it started, so they open in a ripple.
    @Published var lastOpened: Set<Int> = []
    @Published var rippleFrom = 0
    /// A number whose tags don't add up yet: its hidden neighbours show pressed for a moment.
    @Published var peek: Int?
    /// Bumped on a crash to shake the drive.
    @Published var shakes: CGFloat = 0
    /// Disks cleared in a row on this level.
    @Published var streak = 0

    init(level: Difficulty) {
        self.level = level
        reset()
    }

    /// Easy 8×10 with 10 bad sectors, Medium 9×12 with 17, Hard 10×13 with 26.
    var cols: Int { level.pick(8, 9, 10) }
    var rows: Int { level.pick(10, 12, 13) }
    var badCount: Int { level.pick(10, 17, 26) }

    private var streakKey: String { "sectorStreak.\(level.key)" }

    func reset() {
        cells = Array(repeating: Cell(), count: cols * rows)
        state = .ready
        started = nil
        finished = nil
        newBest = false
        crashed = nil
        lastOpened = []
        peek = nil
        streak = UserDefaults.standard.integer(forKey: streakKey)
    }

    func start(_ l: Difficulty) {
        level = l
        Prefs.shared.setDifficulty(l, "sectors")
        reset()
    }

    /// Like the counter on a 1996 drive tool: it goes below zero when too many are tagged.
    var badLeft: Int { badCount - cells.filter(\.tagged).count }

    func steps(_ a: Int, _ b: Int) -> Int { max(abs(a % cols - b % cols), abs(a / cols - b / cols)) }

    func around(_ i: Int) -> [Int] { Self.around(i, cols: cols, rows: rows) }

    static func around(_ i: Int, cols: Int, rows: Int) -> [Int] {
        let x = i % cols, y = i / cols
        var out: [Int] = []
        for dy in -1...1 { for dx in -1...1 where dx != 0 || dy != 0 {
            let nx = x + dx, ny = y + dy
            if nx >= 0, ny >= 0, nx < cols, ny < rows { out.append(ny * cols + nx) }
        } }
        return out
    }

    // MARK: laying the bad sectors

    /// After the first scan: never on it or next to it (so it opens some room), and so that the
    /// whole disk can be worked out without a guess, if such a disk turns up in a fraction of a second.
    private func lay(avoiding first: Int) {
        let clear = Set([first] + around(first))
        let free = cells.indices.filter { !clear.contains($0) }
        let deadline = Date().addingTimeInterval(0.35)
        var bad = Set(free.shuffled().prefix(badCount))
        while !Self.solvable(cols: cols, rows: rows, bad: bad, first: first) && Date() < deadline {
            bad = Set(free.shuffled().prefix(badCount))
        }
        for i in bad { cells[i].bad = true }
        for i in cells.indices where !cells[i].bad { cells[i].count = around(i).filter { bad.contains($0) }.count }
    }

    /// Whether plain deduction clears the disk from the first scan: a number whose tags are all
    /// placed frees its other neighbours; a number with as many hidden neighbours as missing tags
    /// tags them all; when one number's hidden neighbours all lie around another, the rest of the
    /// other's hold the difference; and the count of bad sectors left settles the end.
    static func solvable(cols: Int, rows: Int, bad: Set<Int>, first: Int) -> Bool {
        let n = cols * rows
        let near = (0..<n).map { around($0, cols: cols, rows: rows) }
        let count = (0..<n).map { i in near[i].filter { bad.contains($0) }.count }
        var open = [Bool](repeating: false, count: n), tag = [Bool](repeating: false, count: n)
        var safeLeft = n - bad.count, tags = 0
        func reveal(_ s: Int) {
            var stack = [s]
            while let c = stack.popLast() {
                guard !open[c], !tag[c] else { continue }
                open[c] = true
                safeLeft -= 1
                if count[c] == 0 { stack += near[c] }
            }
        }
        func mark(_ c: Int) { if !tag[c] { tag[c] = true; tags += 1 } }
        reveal(first)
        var progress = true
        while progress && safeLeft > 0 {
            progress = false
            var rules: [(cells: Set<Int>, bad: Int)] = []
            for c in 0..<n where open[c] && count[c] > 0 {
                let hidden = near[c].filter { !open[$0] && !tag[$0] }
                guard !hidden.isEmpty else { continue }
                let left = count[c] - near[c].filter { tag[$0] }.count
                if left == 0 { hidden.forEach(reveal); progress = true }
                else if left == hidden.count { hidden.forEach(mark); progress = true }
                else { rules.append((Set(hidden), left)) }
            }
            if progress { continue }
            search: for a in rules {
                for b in rules where a.cells.count < b.cells.count && a.cells.isSubset(of: b.cells) {
                    let rest = b.cells.subtracting(a.cells), k = b.bad - a.bad
                    if k == 0 { rest.forEach(reveal); progress = true; break search }
                    if k == rest.count { rest.forEach(mark); progress = true; break search }
                }
            }
            if progress { continue }
            let hidden = (0..<n).filter { !open[$0] && !tag[$0] }
            if tags == bad.count { hidden.forEach(reveal); progress = true }
            else if bad.count - tags == hidden.count { hidden.forEach(mark); progress = true }
        }
        return safeLeft == 0
    }

    // MARK: playing

    func tap(_ i: Int) {
        guard state == .ready || state == .playing else { return }
        if cells[i].scanned { chord(i); return }
        // The first tap always scans: there is nothing to tag before the disk is laid out.
        if tagMode && state == .playing { tag(i) } else { scan(i) }
    }

    func tag(_ i: Int) {
        guard state == .playing, !cells[i].scanned else { return }
        cells[i].tagged.toggle()
        Sound.shared.play(.click, volume: 0.6)
        Haptics.pickUp()
    }

    private func scan(_ i: Int) {
        guard !cells[i].tagged, !cells[i].scanned else { return }
        if state == .ready {
            lay(avoiding: i)
            state = .playing
            started = Date()
        }
        if cells[i].bad { crash(i); return }
        open([i], from: i)
        #if DEBUG
        autoplay()
        #endif
    }

    #if DEBUG
    /// -sectorsAuto YES: after the first scan the safe clusters get scanned one by one, to test the win.
    private func autoplay() {
        guard Prefs.flag("sectorsAuto"), state == .playing,
              let next = cells.indices.first(where: { !cells[$0].bad && !cells[$0].scanned }) else { return }
        // Not on a disk started again meanwhile (that scan would lay it out by itself).
        let disk = started
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { if self.started == disk { self.scan(next) } }
    }
    #endif

    /// Tapping a number whose tags are all in place scans the rest of its neighbours.
    private func chord(_ i: Int) {
        let near = around(i)
        let hidden = near.filter { !cells[$0].scanned && !cells[$0].tagged }
        guard state == .playing, cells[i].count > 0, !hidden.isEmpty else { return }
        guard near.filter({ cells[$0].tagged }).count == cells[i].count else {
            // Not yet: show which clusters it means.
            peek = i
            Sound.shared.play(.click, volume: 0.35)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { if self.peek == i { self.peek = nil } }
            return
        }
        if let bad = hidden.first(where: { cells[$0].bad }) { crash(bad); return }
        open(hidden, from: i)
    }

    /// Scans clusters, opening the neighbours of every one with no bad sector around it.
    private func open(_ starts: [Int], from origin: Int) {
        var cs = cells, stack = starts, opened = Set<Int>()
        while let c = stack.popLast() {
            guard !cs[c].scanned, !cs[c].tagged, !cs[c].bad else { continue }
            cs[c].scanned = true
            opened.insert(c)
            if cs[c].count == 0 { stack += around(c) }
        }
        rippleFrom = origin
        lastOpened = opened
        cells = cs
        Sound.shared.play(opened.count > 1 ? .seek : .click, volume: opened.count > 1 ? 1 : 0.7)
        Haptics.tap()
        if cells.allSatisfy({ $0.bad || $0.scanned }) { win() }
    }

    private func crash(_ i: Int) {
        cells[i].scanned = true
        crashed = i
        rippleFrom = i
        lastOpened = []
        state = .lost
        finished = Date()
        streak = 0
        UserDefaults.standard.set(0, forKey: streakKey)
        withAnimation(.linear(duration: 0.4)) { shakes += 1 }
        Haptics.buzz()
        Sound.shared.play(.lifeLost)
        Events.ouch()
        Events.finish("sectors", score: 0, won: false, difficulty: level)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { Sound.shared.play(.error) }
    }

    private func win() {
        state = .won
        finished = Date()
        for i in cells.indices where cells[i].bad { cells[i].tagged = true }
        let secs = max(1, Int(finished!.timeIntervalSince(started ?? finished!)))
        let key = "\(level.rawValue)"
        if let best = Prefs.shared.sectorBest[key], best <= secs {
            newBest = false
        } else {
            newBest = true
            Prefs.shared.sectorBest[key] = secs
        }
        streak += 1
        UserDefaults.standard.set(streak, forKey: streakKey)
        Haptics.success()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { Sound.shared.play(.solved) }
        Events.win("sectors")
        Events.finish("sectors", score: secs, won: true, difficulty: level)
    }

    func seconds(_ now: Date) -> Int {
        guard let s = started else { return 0 }
        return Int((finished ?? now).timeIntervalSince(s))
    }

    /// The disk game used to be a distance puzzle with backup disks; its best times and Hall of
    /// Fame tables don't compare with classic play, so they start over once.
    static func startClassicRecords() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: "sectorsClassic") else { return }
        d.set(true, forKey: "sectorsClassic")
        Prefs.shared.sectorBest = [:]
        HallOfFame.clear("sectors")
        if Season2.echoScores { HallOfFame.addEcho() }
    }
}

struct BadSectorsView: View {
    @EnvironmentObject var prefs: Prefs
    @StateObject private var game = SectorGame(level: Prefs.shared.startingDifficulty("sectors"))

    var body: some View {
        MenuHost(menus: menus) {
            VStack(spacing: 6) {
                header
                GeometryReader { geo in
                    // Leaves room for the sunken frame's padding, so the drive never spills past its space.
                    let cell = floor(min((geo.size.width - UI.px * 4) / CGFloat(game.cols), (geo.size.height - UI.px * 4) / CGFloat(game.rows)) * 3) / 3
                    let over = game.state == .lost || game.state == .won
                    ZStack(alignment: .topLeading) {
                        ForEach(game.cells.indices, id: \.self) { i in
                            SectorCell(cell: game.cells[i], over: over, crashed: game.crashed == i,
                                       pressed: game.peek.map { game.around($0).contains(i) } ?? false,
                                       size: cell, delay: delay(i))
                                .frame(width: cell, height: cell)
                                .offset(x: CGFloat(i % game.cols) * cell, y: CGFloat(i / game.cols) * cell)
                                .gesture(
                                    LongPressGesture(minimumDuration: 0.35).onEnded { _ in game.tag(i) }
                                        .exclusively(before: TapGesture().onEnded { game.tap(i) })
                                )
                        }
                    }
                    .frame(width: cell * CGFloat(game.cols), height: cell * CGFloat(game.rows), alignment: .topLeading)
                    .padding(UI.px * 2)
                    .bevel(.sunken, fill: Color(hex: 0xE6E6DE))
                    .modifier(DriveShake(shakes: game.shakes))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay { if over { result } }
                }
                controls
            }
            .padding(6)
        }
        .dialog($dialog)
    }

    /// Newly opened clusters ripple out from the scan; after a crash the bad sectors show up
    /// one ring at a time from the one that was hit.
    private func delay(_ i: Int) -> Double {
        if game.state == .lost, let c = game.crashed { return min(0.6, Double(game.steps(c, i)) * 0.05) }
        guard game.lastOpened.contains(i) else { return 0 }
        return min(0.35, Double(game.steps(game.rippleFrom, i)) * 0.03)
    }

    private var header: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Sprite(rows: SectorCell.tagSprite, pixel: UI.px * 1.25)
                Text(T("Bad sectors left: {0}", game.badLeft)).font(.halcyon(bold: true))
            }
            Spacer(minLength: 2)
            // Ticks only while a disk is being scanned.
            TimelineView(.animation(minimumInterval: 1, paused: game.state != .playing)) { tl in
                let s = game.seconds(tl.date)
                Text(T("Time {0}", String(format: "%d:%02d", s / 60, s % 60))).font(.halcyon())
            }
        }
        .foregroundStyle(UI.ink)
        .padding(.horizontal, 6)
        .frame(height: 36)
        .bevel(.thinSunken)
    }

    @ViewBuilder
    private var controls: some View {
        if game.state == .ready {
            HStack {
                DifficultyPicker(value: game.level) { game.start($0) }
                Spacer(minLength: 4)
                Text(hint).font(.halcyon()).foregroundStyle(UI.ink).lineLimit(2).multilineTextAlignment(.trailing)
            }
            .frame(height: 34)
        } else {
            playControls
        }
    }

    private var playControls: some View {
        HStack(spacing: 6) {
            Button { game.tagMode = false } label: { Text(T("Scan")).frame(minWidth: 54) }
                .buttonStyle(SectorToggle(on: !game.tagMode))
            Button { game.tagMode = true } label: { Text(T("Tag")).frame(minWidth: 54) }
                .buttonStyle(SectorToggle(on: game.tagMode))
            Spacer(minLength: 4)
            Text(hint).font(.halcyon()).foregroundStyle(UI.ink).lineLimit(2).minimumScaleFactor(0.8)
                .multilineTextAlignment(.trailing)
        }
        .frame(height: 34)
    }

    private var hint: String {
        switch game.state {
        case .ready: return T("Tap any cluster to start.")
        case .playing: return game.tagMode ? T("Tap to tag a bad sector.") : T("Hold to tag. Tap a number to clear around it.")
        default: return T("{0} level", game.level.name)
        }
    }

    private var result: some View {
        VStack(spacing: 8) {
            Text(game.state == .won ? T("Drive C: is safe!") : T("Drive crashed!"))
                .font(.halcyon(1.5, bold: true))
                .foregroundStyle(game.state == .won ? UI.teal : Color(hex: 0xC8402E))
            if game.state == .won {
                let s = game.seconds(Date())
                Text(T("Scanned in {0}", String(format: "%d:%02d", s / 60, s % 60))).font(.halcyon())
                if game.newBest { Text(T("New best time!")).font(.halcyon(bold: true)).foregroundStyle(UI.orange) }
                if game.streak > 1 { Text(T("Win streak: {0}", game.streak)).font(.halcyon()) }
            } else {
                Text(T("You scanned a bad sector.")).font(.halcyon())
            }
            Button(T("Scan Again")) { game.reset(); Sound.shared.play(.click) }.buttonStyle(.retro(bold: true))
        }
        .foregroundStyle(UI.ink)
        .padding(14)
        .bevel(.raised)
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
        // Waits for the bad sectors to finish showing.
        .transition(.opacity.animation(.easeOut(duration: 0.2).delay(game.state == .lost ? 0.7 : 0.25)))
    }

    private var menus: [MenuSpec] {
        [
            MenuSpec(title: T("Game"), items: [
                MenuItem(title: T("New Scan")) { game.reset(); Sound.shared.play(.click) },
                .divider,
            ] + Difficulty.allCases.map { l in
                MenuItem(title: l.name + bestText(l), checked: game.level == l) { game.start(l); Sound.shared.play(.click) }
            }),
            MenuSpec(title: T("Help"), items: [
                MenuItem(title: T("How to Play")) {
                    dialog = DialogSpec(title: T("Bad Sectors"), message: helpText, icon: PixelArt.sectors)
                },
            ]),
        ]
    }

    @State private var dialog: DialogSpec?

    private func bestText(_ l: Difficulty) -> String {
        guard let s = prefs.sectorBest["\(l.rawValue)"] else { return "" }
        return "  " + String(format: "%d:%02d", s / 60, s % 60)
    }
}

extension BadSectorsView {
    var helpText: String {
        T("Scan a cluster to see how many of the eight clusters around it are bad. A cluster with none opens up its neighbours.\n\nHold a cluster (or use Tag) to tag a bad sector. Tap a number whose tags are all placed to scan the rest around it.\n\nScan every safe cluster to win, but scan a bad sector and the drive crashes. The first scan is always safe, and every disk can be solved without guessing.")
    }
}

private struct SectorToggle: ButtonStyle {
    let on: Bool
    func makeBody(configuration: Configuration) -> some View {
        let down = on || configuration.isPressed
        configuration.label
            .font(.halcyon(bold: on))
            .foregroundStyle(UI.ink)
            .padding(.horizontal, 6)
            .frame(height: 28)
            .offset(x: down ? UI.px : 0, y: down ? UI.px : 0)
            .background(on ? AnyView(ZStack { UI.face; Dither(color: .white) }) : AnyView(UI.face))
            .overlay(BevelBorder(style: down ? .pressed : .raised))
            .contentShape(Rectangle())
    }
}

/// A short side-to-side shake of the drive when a bad sector is scanned.
private struct DriveShake: GeometryEffect {
    var shakes: CGFloat
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: UI.snap(sin(shakes * .pi * 8) * 5), y: 0))
    }
}

struct SectorCell: View {
    let cell: SectorGame.Cell
    let over: Bool
    /// The bad sector that crashed the drive.
    var crashed = false
    /// Shown pushed in while a number points out its neighbours.
    var pressed = false
    let size: CGFloat
    /// When this cluster's change shows (the scan's ripple, or the crash's).
    var delay: Double = 0

    /// One colour per count, from Halcyon's palette.
    static let colors: [UInt32] = [0x000000, 0x0E7C86, 0x3E9A48, 0xC8402E, 0x2E5BB8, 0x8A3A1E, 0x7A4AA8, 0x141414, 0x868A86]
    static let tagSprite = ["....k...", "...kyk..", "...kyk..", "..kykyk.", "..kykyk.", ".kyyyyyk", ".kyykyyk", "kkkkkkkk"]

    var body: some View {
        ZStack {
            if cell.bad && (cell.scanned || (over && !cell.tagged)) {
                Rectangle().fill(crashed ? Color(hex: 0xC8402E) : UI.ink)
                Text(T("\u{00d7}")).font(.halcyon(1.5, bold: true)).foregroundStyle(crashed ? Color.white : Color(hex: 0xC8402E))
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            } else if cell.scanned {
                Rectangle().fill(Color(hex: 0xF4F2EA))
                    .overlay(Rectangle().stroke(Color(hex: 0xD2D2CA), lineWidth: 0.75))
                if cell.count > 0 {
                    Text("\(cell.count)")
                        .font(.halcyon(size > 34 ? 1.5 : 1.25, bold: true))
                        .foregroundStyle(Color(hex: Self.colors[min(cell.count, Self.colors.count - 1)]))
                }
            } else if pressed && !cell.tagged {
                Rectangle().fill(Color(hex: 0xF4F2EA)).overlay(BevelBorder(style: .pressed))
            } else {
                Rectangle().fill(UI.face).overlay(BevelBorder(style: .raised))
                if cell.tagged { Sprite(rows: Self.tagSprite, pixel: max(1, (size * 0.55 / 8 * 3).rounded() / 3)) }
                if over && cell.tagged && !cell.bad {
                    // A tag on a good cluster: crossed out.
                    Text(T("\u{00d7}")).font(.halcyon(1.5, bold: true)).foregroundStyle(Color(hex: 0xC8402E))
                }
            }
        }
        .animation(.easeOut(duration: 0.14).delay(delay), value: cell.scanned)
        .animation(.easeOut(duration: 0.14).delay(delay), value: over)
        .contentShape(Rectangle())
    }
}
