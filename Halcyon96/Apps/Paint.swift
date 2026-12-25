import SwiftUI

final class PaintDoc: ObservableObject {
    static let n = PicPalette.size
    @Published var pixels: [UInt8]
    @Published var preview: [Int: UInt8] = [:]
    private var undoStack: [[UInt8]] = []

    init(pixels: [UInt8]? = nil) {
        self.pixels = pixels ?? [UInt8](repeating: 0, count: Self.n * Self.n)
    }

    var canUndo: Bool { !undoStack.isEmpty }

    func checkpoint() {
        undoStack.append(pixels)
        if undoStack.count > 40 { undoStack.removeFirst() }
    }

    func undo() {
        guard let last = undoStack.popLast() else { return }
        pixels = last
    }

    func replace(_ p: [UInt8]) { undoStack.removeAll(); pixels = p }

    static func inside(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < n && y < n }

    func set(_ x: Int, _ y: Int, _ c: UInt8) {
        if Self.inside(x, y) { pixels[y * Self.n + x] = c }
    }

    func color(_ x: Int, _ y: Int) -> UInt8? { Self.inside(x, y) ? pixels[y * Self.n + x] : nil }

    func fill(_ x: Int, _ y: Int, _ c: UInt8) {
        guard let target = color(x, y), target != c else { return }
        var stack = [(x, y)]
        var p = pixels
        while let (cx, cy) = stack.popLast() {
            guard Self.inside(cx, cy), p[cy * Self.n + cx] == target else { continue }
            p[cy * Self.n + cx] = c
            stack += [(cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)]
        }
        pixels = p
    }

    static func line(_ a: (Int, Int), _ b: (Int, Int)) -> [(Int, Int)] {
        var (x0, y0) = a
        let (x1, y1) = b
        let dx = abs(x1 - x0), dy = -abs(y1 - y0)
        let sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1
        var err = dx + dy
        var out: [(Int, Int)] = []
        while true {
            out.append((x0, y0))
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x0 += sx }
            if e2 <= dx { err += dx; y0 += sy }
        }
        return out
    }

    static func rect(_ a: (Int, Int), _ b: (Int, Int), filled: Bool) -> [(Int, Int)] {
        let x0 = min(a.0, b.0), x1 = max(a.0, b.0), y0 = min(a.1, b.1), y1 = max(a.1, b.1)
        var out: [(Int, Int)] = []
        for y in y0...y1 { for x in x0...x1 where filled || x == x0 || x == x1 || y == y0 || y == y1 { out.append((x, y)) } }
        return out
    }

    static func ellipse(_ a: (Int, Int), _ b: (Int, Int)) -> [(Int, Int)] {
        let x0 = min(a.0, b.0), x1 = max(a.0, b.0), y0 = min(a.1, b.1), y1 = max(a.1, b.1)
        let cx = Double(x0 + x1) / 2, cy = Double(y0 + y1) / 2
        let rx = max(0.5, Double(x1 - x0) / 2), ry = max(0.5, Double(y1 - y0) / 2)
        var out: [(Int, Int)] = []
        let steps = Int((rx + ry) * 8) + 16
        for i in 0..<steps {
            let t = Double(i) / Double(steps) * 2 * .pi
            out.append((Int((cx + rx * cos(t)).rounded()), Int((cy + ry * sin(t)).rounded())))
        }
        return out
    }
}

enum PaintTool: CaseIterable {
    case pencil, brush, eraser, fill, picker, spray, line, rect, box, ellipse

    /// What VoiceOver calls the tool: its button is only a picture.
    var label: String {
        switch self {
        case .pencil: T("Pencil")
        case .brush: T("Brush")
        case .eraser: T("Eraser")
        case .fill: T("Fill")
        case .picker: T("Color Picker")
        case .spray: T("Spray Can")
        case .line: T("Line")
        case .rect: T("Rectangle")
        case .box: T("Filled Box")
        case .ellipse: T("Ellipse")
        }
    }

    var sprite: [String] {
        switch self {
        case .pencil: ["........kk", ".......kOk", "......kyk.", ".....kyk..", "....kyk...", "...kyk....", "..kyk.....", ".kwk......", ".kk.......", "k........."]
        case .brush: ["........kk", ".......knk", "......knk.", ".....knk..", "....kkk...", "...kbbk...", "..kbbbk...", ".kbbbk....", ".kbbk.....", "kkk......."]
        case .eraser: ["..........", ".....kkkkk", "....kPPPPk", "...kPPPPkk", "..kwwwwkPk", ".kwwwwkPk.", ".kwwwwkk..", ".kkkkkk...", "..........", ".........."]
        case .fill: ["...k......", "..kwk.....", ".kwwwk....", "kwwwwwk...", ".kwwwwwk.b", "..kwwwk.bb", "...kwk..bb", "....k...bb", ".........b", ".........."]
        case .picker: [".......kk.", "......kkkk", ".....kkkk.", "....kwkk..", "...kwwk...", "..kwwk....", ".kbwk.....", ".kbk......", "k.........", ".........."]
        case .spray: ["......k.k.", "....k..k.k", "......k.k.", "..kkk..k..", ".kwwk.....", ".kwwk.....", ".kwwk.....", ".kwwk.....", ".kkkk.....", ".........."]
        case .line: ["k.........", ".k........", "..k.......", "...k......", "....k.....", ".....k....", "......k...", ".......k..", "........k.", ".........k"]
        case .rect: ["..........", "kkkkkkkkkk", "k........k", "k........k", "k........k", "k........k", "k........k", "kkkkkkkkkk", "..........", ".........."]
        case .box: ["..........", "kkkkkkkkkk", "kbbbbbbbbk", "kbbbbbbbbk", "kbbbbbbbbk", "kbbbbbbbbk", "kbbbbbbbbk", "kkkkkkkkkk", "..........", ".........."]
        case .ellipse: ["..........", "...kkkk...", ".kk....kk.", "k........k", "k........k", "k........k", ".kk....kk.", "...kkkk...", "..........", ".........."]
        }
    }

    var shape: Bool { [.line, .rect, .box, .ellipse].contains(self) }
}

struct PaintView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var disk = Disk.shared
    @StateObject private var doc = PaintDoc()
    @State private var tool = PaintTool.pencil
    @State private var color: UInt8 = 1
    @State private var fileID: UUID?
    @State private var name = "UNTITLED.PIC"
    @State private var dirty = false
    @State private var start: (Int, Int)?
    @State private var last: (Int, Int)?
    @State private var cursor: (Int, Int)?
    @State private var dialog: DialogSpec?
    @State private var picker: PickerSpec?
    /// Flipbook: every frame (the one being drawn lives in `doc` until you switch away).
    @State private var frames: [[UInt8]] = []
    @State private var frame = 0
    @State private var fps = 4
    @State private var playing = false
    @State private var onion = true
    /// Which 16 colours the palette shows (the second page needs the graphics card).
    @State private var page = 0
    @ObservedObject private var wallet = Wallet.shared

    var body: some View {
        MenuHost(menus: menus) {
            VStack(spacing: 6) {
                HStack(spacing: 2) {
                    ForEach(PaintTool.allCases, id: \.self) { t in
                        Button { tool = t; Sound.shared.play(.click, volume: 0.5) } label: {
                            Sprite(rows: t.sprite, pixel: UI.px * 1.25)
                                .frame(width: 29, height: 28)
                                .offset(x: tool == t ? UI.px : 0, y: tool == t ? UI.px : 0)
                                .background(tool == t ? AnyView(ZStack { UI.face; Dither(color: .white) }) : AnyView(UI.face))
                                .overlay(BevelBorder(style: tool == t ? .pressed : .raised))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(t.label)
                        .accessibilityAddTraits(tool == t ? .isSelected : [])
                    }
                }

                frameStrip

                GeometryReader { geo in
                    let cell = floor(min(geo.size.width, geo.size.height) / CGFloat(PaintDoc.n) * 3) / 3
                    let side = cell * CGFloat(PaintDoc.n)
                    Group {
                        if playing && frames.count > 1 {
                            TimelineView(.periodic(from: .now, by: 1 / Double(fps))) { tl in
                                let k = Int(tl.date.timeIntervalSinceReferenceDate * Double(fps)) % frames.count
                                PicCanvas(pixels: k == frame ? doc.pixels : frames[k], cell: cell)
                            }
                        } else {
                            PicCanvas(pixels: doc.pixels, preview: doc.preview, cell: cell,
                                      under: onion && frame > 0 && frames.count > frame ? frames[frame - 1] : nil)
                        }
                    }
                        .frame(width: side, height: side)
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                            stroke(at: g.location, cell: cell, first: start == nil)
                        }.onEnded { g in
                            finish(at: g.location, cell: cell)
                        })
                        .padding(UI.px * 2)
                        .bevel(.sunken, fill: UI.shadow)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                HStack(spacing: 8) {
                    ZStack {
                        PicPalette.colors[Int(color) % PicPalette.count].frame(width: 30, height: 30)
                            .overlay(BevelBorder(style: .sunken))
                    }
                    .padding(3)
                    .bevel(.thinSunken)
                    Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                        ForEach(0..<2, id: \.self) { r in
                            GridRow {
                                ForEach(0..<8, id: \.self) { c in
                                    let i = UInt8(page * 16 + r * 8 + c)
                                    PicPalette.colors[Int(i)]
                                        .frame(width: 26, height: 18)
                                        .overlay(BevelBorder(style: .sunken))
                                        .overlay { if i == color { Rectangle().stroke(UI.ink, lineWidth: UI.px).padding(-UI.px) } }
                                        .onTapGesture { color = i; if tool == .eraser || tool == .picker { tool = .pencil } }
                                }
                            }
                        }
                    }
                    if wallet.has("gfx") {
                        // Halcyon Color 32: a second page of 16 colours.
                        Button { page = 1 - page; Sound.shared.play(.click, volume: 0.5) } label: {
                            Text(page == 0 ? T("\u{2192}") : T("\u{2190}")).frame(width: 22, height: 38)
                        }
                        .buttonStyle(.retro)
                    }
                    Spacer(minLength: 0)
                }
                Text(status).font(.halcyon()).foregroundStyle(UI.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4).frame(height: 20).bevel(.thinSunken)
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

    private var status: String {
        if let c = cursor { return "\(c.0), \(c.1)" }
        if frames.count > 1 { return "\(name)  " + T("Frame {0}/{1}", frame + 1, frames.count) }
        return "\(name)  \(PaintDoc.n)x\(PaintDoc.n)"
    }

    // MARK: flipbook

    /// Frames 1-4, add or remove a frame, onion skin and play.
    private var frameStrip: some View {
        HStack(spacing: 3) {
            ForEach(0..<max(1, frames.count), id: \.self) { i in
                Button { goTo(i) } label: { Text("\(i + 1)").frame(width: 24) }
                    .buttonStyle(PressStyle(on: frame == i))
            }
            Button { addFrame() } label: { Text(T("+")).frame(width: 22) }
                .buttonStyle(.retro)
                .disabled(frames.count >= 4)
            Button { removeFrame() } label: { Text(T("\u{2212}")).frame(width: 22) }
                .buttonStyle(.retro)
                .disabled(frames.count <= 1)
            Spacer(minLength: 2)
            if frames.count > 1 {
                Button { onion.toggle(); Sound.shared.play(.click, volume: 0.5) } label: {
                    Sprite(rows: Self.onionSprite, pixel: UI.px).frame(width: 26)
                }
                .buttonStyle(PressStyle(on: onion))
                .accessibilityLabel(T("Onion Skin"))
                .accessibilityAddTraits(onion ? .isSelected : [])
                Button { fps = fps == 2 ? 4 : fps == 4 ? 8 : 2; Sound.shared.play(.click, volume: 0.5) } label: {
                    Text(T("{0}/s", fps)).frame(width: 34)
                }
                .buttonStyle(.retro)
                Button { syncFrame(); playing.toggle(); Sound.shared.play(.click, volume: 0.5) } label: {
                    Text(playing ? T("\u{25a0}") : T("\u{25b6}")).frame(width: 24)
                }
                .buttonStyle(PressStyle(on: playing))
            }
        }
        .frame(height: 26)
    }

    static let onionSprite = ["kkkkk...", "kddddk..", "kd.kkkkk", "kd.kwwwk", "kkkkwwwk", "...kwwwk", "...kkkkk"]

    /// Keeps the frame being drawn in the frame list.
    private func syncFrame() {
        if frames.isEmpty { frames = [doc.pixels]; frame = 0 }
        if frame < frames.count { frames[frame] = doc.pixels }
    }

    private func goTo(_ i: Int) {
        guard i != frame || frames.isEmpty else { return }
        syncFrame()
        playing = false
        frame = min(i, frames.count - 1)
        doc.replace(frames[frame])
        Sound.shared.play(.click, volume: 0.5)
    }

    /// A new frame starts as a copy of this one, so you only draw what moves.
    private func addFrame() {
        syncFrame()
        guard frames.count < 4 else { return }
        frames.insert(doc.pixels, at: frame + 1)
        frame += 1
        doc.replace(frames[frame])
        mark()
        Sound.shared.play(.seek)
    }

    private func removeFrame() {
        syncFrame()
        guard frames.count > 1 else { return }
        frames.remove(at: frame)
        frame = min(frame, frames.count - 1)
        doc.replace(frames[frame])
        playing = false
        mark()
        Sound.shared.play(.close)
    }

    /// The picture as it will be saved: the first frame plus any others.
    private func current(_ name: String) -> DiskFile {
        syncFrame()
        var f = DiskFile(name: name, kind: .picture, pixels: frames.first ?? doc.pixels)
        if frames.count > 1 { f.frames = Array(frames.dropFirst()); f.fps = fps }
        return f
    }

    private var menus: [MenuSpec] {
        [
            MenuSpec(title: T("File"), items: [
                MenuItem(title: T("New")) { askToSave { doc.replace([UInt8](repeating: 0, count: PaintDoc.n * PaintDoc.n)); frames = [doc.pixels]; frame = 0; playing = false; fileID = nil; win.fileID = nil; name = "UNTITLED.PIC"; dirty = false; updateTitle() } },
                MenuItem(title: T("Open\u{2026}")) { askToSave { openPicker() } },
                MenuItem(title: T("Save")) { save() },
                MenuItem(title: T("Save As\u{2026}")) { saveAs() },
                .divider,
                MenuItem(title: T("Set as Wallpaper")) { save { if let id = fileID { prefs.wallpaper = "pic:\(id.uuidString)" } } },
                MenuItem(title: frames.count > 1 ? T("Share Animation\u{2026}") : T("Share Picture\u{2026}")) {
                    let f = current(name)
                    if f.frames == nil { Share.picture(f) } else { Share.gif(f) }
                },
                .divider,
                MenuItem(title: T("Close")) { desk.requestClose(win) },
            ]),
            MenuSpec(title: T("Edit"), items: [
                MenuItem(title: T("Undo"), enabled: doc.canUndo) { doc.undo(); dirty = true; updateTitle() },
                .divider,
                MenuItem(title: T("Flip Horizontal")) { transform { x, y in (PaintDoc.n - 1 - x, y) } },
                MenuItem(title: T("Flip Vertical")) { transform { x, y in (x, PaintDoc.n - 1 - y) } },
                MenuItem(title: T("Invert Colors")) { doc.checkpoint(); doc.pixels = doc.pixels.map { PicPalette.inverse[Int($0) % PicPalette.count] }; dirty = true; updateTitle() },
                MenuItem(title: T("Clear Picture")) { doc.checkpoint(); doc.pixels = doc.pixels.map { _ in 0 }; dirty = true; updateTitle() },
            ]),
        ]
    }

    private func transform(_ f: (Int, Int) -> (Int, Int)) {
        doc.checkpoint()
        let n = PaintDoc.n
        var out = doc.pixels
        for y in 0..<n { for x in 0..<n { let (sx, sy) = f(x, y); out[y * n + x] = doc.pixels[sy * n + sx] } }
        doc.pixels = out
        dirty = true
        updateTitle()
    }

    // MARK: drawing

    private func cellAt(_ p: CGPoint, _ cell: CGFloat) -> (Int, Int) {
        (Int(floor(p.x / cell)), Int(floor(p.y / cell)))
    }

    private func stroke(at p: CGPoint, cell: CGFloat, first: Bool) {
        let c = cellAt(p, cell)
        cursor = PaintDoc.inside(c.0, c.1) ? c : nil
        if first {
            start = c
            last = c
            if tool != .picker { doc.checkpoint() }
            switch tool {
            case .fill: doc.fill(c.0, c.1, color); mark(); return
            case .picker:
                if let v = doc.color(c.0, c.1) { color = v % UInt8(PicPalette.count) }
                return
            default: break
            }
        }
        guard let s = start else { return }
        switch tool {
        case .pencil, .brush, .eraser:
            let paint: UInt8 = tool == .eraser ? 0 : color
            let r = tool == .pencil ? 0 : 1
            for (x, y) in PaintDoc.line(last ?? c, c) {
                for dy in -r...r { for dx in -r...r where tool != .brush || abs(dx) + abs(dy) < 2 { doc.set(x + dx, y + dy, paint) } }
            }
            last = c
            mark()
        case .spray:
            for _ in 0..<6 {
                let a = Double.random(in: 0..<(2 * .pi)), d = Double.random(in: 0...3.2)
                doc.set(c.0 + Int((cos(a) * d).rounded()), c.1 + Int((sin(a) * d).rounded()), color)
            }
            mark()
        case .line: preview(PaintDoc.line(s, c))
        case .rect: preview(PaintDoc.rect(s, c, filled: false))
        case .box: preview(PaintDoc.rect(s, c, filled: true))
        case .ellipse: preview(PaintDoc.ellipse(s, c))
        case .fill, .picker: break
        }
    }

    private func preview(_ pts: [(Int, Int)]) {
        var p: [Int: UInt8] = [:]
        for (x, y) in pts where PaintDoc.inside(x, y) { p[y * PaintDoc.n + x] = color }
        doc.preview = p
    }

    private func finish(at p: CGPoint, cell: CGFloat) {
        if tool.shape {
            for (i, c) in doc.preview { doc.pixels[i] = c }
            doc.preview = [:]
            mark()
        }
        start = nil
        last = nil
        cursor = nil
    }

    private func mark() {
        if !dirty { dirty = true; updateTitle() }
    }

    // MARK: files

    private func load() {
        win.onCloseRequest = { askToSave { desk.close(win) } }
        if let f = disk.file(win.fileID), f.pixels.count == PaintDoc.n * PaintDoc.n {
            fileID = f.id
            name = f.name
            show(f)
        } else {
            frames = [doc.pixels]
        }
        updateTitle()
    }

    private func show(_ f: DiskFile) {
        frames = f.allFrames.filter { $0.count == PaintDoc.n * PaintDoc.n }
        frame = 0
        fps = f.fps ?? 4
        playing = false
        doc.replace(frames.first ?? f.pixels)
    }

    private func updateTitle() { win.unsaved = dirty; win.title = "\(name)\(dirty ? "*" : "") - \(T("Paint"))" }

    private func openPicker() {
        picker = PickerSpec(title: T("Open Picture"), kind: .picture) { id in
            guard let f = disk.file(id), f.pixels.count == PaintDoc.n * PaintDoc.n else { return }
            fileID = f.id
            win.fileID = f.id
            name = f.name
            show(f)
            dirty = false
            updateTitle()
        }
    }

    private func askToSave(then: @escaping () -> Void) {
        guard dirty else { then(); return }
        dialog = DialogSpec(title: T("Paint"), message: T("Save changes to {0}?", name), buttons: [T("Yes"), T("No"), T("Cancel")]) { i, _ in
            if i == 0 { save(then: then) } else if i == 1 { then() }
        }
    }

    private func save(then: (() -> Void)? = nil) {
        guard let id = fileID, var f = disk.file(id), !f.trashed else { saveAs(then: then); return }
        let made = current(f.name)
        f.pixels = made.pixels
        f.frames = made.frames
        f.fps = made.fps
        disk.write(f)
        if frames.count >= 4 { Awards.earn("flipbook") }
        dirty = false
        updateTitle()
        Sound.shared.play(.seek)
        Goals.done("paint")
        then?()
    }

    private func saveAs(then: (() -> Void)? = nil) {
        dialog = DialogSpec(title: T("Save Picture"), message: T("File name (8 letters or fewer):"), icon: PixelArt.pictureFile,
                            field: name == "UNTITLED.PIC" ? "" : String(name.prefix { $0 != "." }),
                            buttons: [T("Save"), T("Cancel")]) { i, raw in
            guard i == 0 else { return }
            guard let n = Disk.dosName(raw, ext: "PIC") else {
                DispatchQueue.main.async { dialog = DialogSpec(title: T("Paint"), message: T("Please type a name using letters and numbers.")) }
                return
            }
            DispatchQueue.main.async {
                disk.confirmSave(n, current: fileID, window: win, in: desk, ask: { dialog = $0 }) {
                    var f = DiskFile.saving(n, kind: .picture, on: disk)
                    let made = current(n)
                    f.pixels = made.pixels
                    f.frames = made.frames
                    f.fps = made.fps
                    disk.write(f)
                    if frames.count >= 4 { Awards.earn("flipbook") }
                    fileID = f.id
                    win.fileID = f.id
                    name = n
                    dirty = false
                    updateTitle()
                    Sound.shared.play(.seek)
                    Goals.done("paint")
                    then?()
                }
            }
        }
    }
}

/// Draws a 48×48 picture, merging runs of one colour into single rectangles.
/// With `under` (onion skin) the frame before shows faintly through the white parts.
struct PicCanvas: View {
    let pixels: [UInt8]
    var preview: [Int: UInt8] = [:]
    let cell: CGFloat
    var under: [UInt8]?

    var body: some View {
        Canvas { ctx, size in
            let n = PicPalette.size
            guard pixels.count == n * n else { return }
            if let u = under, u.count == n * n {
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                var ghost = Path()
                for i in 0..<(n * n) where u[i] != 0 { ghost.addRect(CGRect(x: CGFloat(i % n) * cell, y: CGFloat(i / n) * cell, width: cell, height: cell)) }
                ctx.fill(ghost, with: .color(Color(hex: 0x9CC2F2).opacity(0.55)))
            }
            let clearWhite = under != nil
            var paths = [Path](repeating: Path(), count: PicPalette.count)
            for y in 0..<n {
                var x = 0
                while x < n {
                    let c = preview[y * n + x] ?? pixels[y * n + x]
                    var e = x + 1
                    while e < n && (preview[y * n + e] ?? pixels[y * n + e]) == c { e += 1 }
                    if !(clearWhite && c == 0) {
                        paths[Int(c) % PicPalette.count].addRect(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: CGFloat(e - x) * cell, height: cell))
                    }
                    x = e
                }
            }
            for (i, p) in paths.enumerated() { ctx.fill(p, with: .color(PicPalette.colors[i])) }
        }
    }
}
