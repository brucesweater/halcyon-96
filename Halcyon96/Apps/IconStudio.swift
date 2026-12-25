import SwiftUI

/// ICON STUDIO: redraw any desktop icon pixel by pixel, then apply it to the desktop,
/// title bars, taskbar and Halcyon menu.
struct IconStudioView: View {
    enum Tool { case pencil, fill, eraser }

    @EnvironmentObject var prefs: Prefs
    @State private var target = AppKind.notepad
    @State private var grid: [[Character]] = Self.blank
    @State private var ink: Character = "k"
    @State private var tool = Tool.pencil
    @State private var undo: [[[Character]]] = []
    @State private var stroking = false
    @State private var lastCell: (Int, Int)?
    @State private var dirty = false
    @State private var dialog: DialogSpec?

    static let size = 16
    static let blank = [[Character]](repeating: [Character](repeating: ".", count: size), count: size)
    static let inks: [Character] = ["k", "d", "s", "g", "w", "r", "o", "O", "y", "Y", "n", "G", "L", "t", "T", "b", "B", "p", "P"]
    static var targets: [AppKind] { DesktopView.baseKinds + (Prefs.shared.secrets.contains("prompt") ? [.prompt] : []) }

    var body: some View {
        VStack(spacing: 6) {
            targets
            GeometryReader { geo in
                let cell = floor(min(geo.size.width, geo.size.height) / CGFloat(Self.size) * 3) / 3
                let side = cell * CGFloat(Self.size)
                IconCanvas(grid: grid, cell: cell)
                    .frame(width: side, height: side)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { g in draw(at: g.location, cell: cell) }
                        .onEnded { _ in stroking = false; lastCell = nil })
                    .padding(UI.px * 2)
                    .bevel(.sunken, fill: UI.shadow)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            palette
            HStack(alignment: .top, spacing: 8) {
                preview
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 3) {
                        toolButton(.pencil, PaintTool.pencil.sprite)
                        toolButton(.fill, PaintTool.fill.sprite)
                        toolButton(.eraser, PaintTool.eraser.sprite)
                        Button(T("Undo")) { if let g = undo.popLast() { grid = g; dirty = true } }
                            .disabled(undo.isEmpty)
                    }
                    HStack(spacing: 3) {
                        Button(T("Flip")) { change { $0 = $0.map { $0.reversed() } } }
                        Button(T("Clear")) { change { $0 = Self.blank } }
                        Button(T("Original")) { change { $0 = Self.parse(target.defaultIcon) } }
                    }
                    Button { apply() } label: { Text(T("Apply to Desktop")).frame(maxWidth: .infinity) }
                        .buttonStyle(.retro(bold: true))
                }
                .buttonStyle(.retro)
            }
        }
        .padding(6)
        .dialog($dialog)
        .onAppear { load(target) }
    }

    // MARK: pieces

    private var targets: some View {
        HStack(spacing: 6) {
            Text(T("Icon for:")).font(.halcyon()).foregroundStyle(UI.ink)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 3) {
                    ForEach(Self.targets, id: \.self) { k in
                        Button { pick(k) } label: {
                            Sprite(rows: k.icon, pixel: 1.5)
                                .frame(width: 34, height: 34)
                                .offset(x: target == k ? UI.px : 0, y: target == k ? UI.px : 0)
                                .background(target == k ? AnyView(ZStack { UI.face; Dither(color: .white) }) : AnyView(UI.face))
                                .overlay(BevelBorder(style: target == k ? .pressed : .raised))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var palette: some View {
        HStack(spacing: 6) {
            Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                ForEach(0..<2, id: \.self) { r in
                    GridRow {
                        ForEach(0..<10, id: \.self) { c in
                            let i = r * 10 + c
                            if i < Self.inks.count {
                                let ch = Self.inks[i]
                                (PixelArt.palette[ch] ?? .clear)
                                    .frame(width: 24, height: 20)
                                    .overlay(BevelBorder(style: .sunken))
                                    .overlay { if ink == ch && tool != .eraser { Rectangle().stroke(UI.ink, lineWidth: UI.px).padding(-UI.px) } }
                                    .onTapGesture { ink = ch; if tool == .eraser { tool = .pencil } }
                            } else {
                                Color.clear.frame(width: 24, height: 20)
                            }
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var preview: some View {
        let rows = grid.map { String($0) }
        return VStack(spacing: 3) {
            Sprite(rows: rows, pixel: UI.px * 2)
            Text(target.title).font(.halcyon()).foregroundStyle(.white).lineLimit(1)
                .shadow(color: .black, radius: 0, x: UI.px, y: UI.px)
        }
        .frame(width: 96, height: 76)
        .background(Wallpaper(name: prefs.wallpaper).clipped())
        .overlay(BevelBorder(style: .sunken))
    }

    private func toolButton(_ t: Tool, _ sprite: [String]) -> some View {
        Button { tool = t } label: {
            Sprite(rows: sprite, pixel: UI.px * 1.1)
                .frame(width: 30, height: 26)
                .offset(x: tool == t ? UI.px : 0, y: tool == t ? UI.px : 0)
                .background(tool == t ? AnyView(ZStack { UI.face; Dither(color: .white) }) : AnyView(UI.face))
                .overlay(BevelBorder(style: tool == t ? .pressed : .raised))
        }
        .buttonStyle(.plain)
    }

    // MARK: drawing

    private func draw(at p: CGPoint, cell: CGFloat) {
        let x = Int(p.x / cell), y = Int(p.y / cell)
        guard x >= 0, y >= 0, x < Self.size, y < Self.size else { return }
        if !stroking {
            stroking = true
            undo.append(grid)
            if undo.count > 40 { undo.removeFirst() }
            if tool == .fill { fill(x, y, ink); dirty = true; return }
        }
        guard tool != .fill else { return }
        let c: Character = tool == .eraser ? "." : ink
        // Join this touch to the last one so quick strokes leave no gaps.
        for (px, py) in PaintDoc.line(lastCell ?? (x, y), (x, y)) where grid[py][px] != c {
            grid[py][px] = c
            dirty = true
        }
        lastCell = (x, y)
    }

    private func fill(_ x: Int, _ y: Int, _ c: Character) {
        let target = grid[y][x]
        guard target != c else { return }
        var stack = [(x, y)]
        while let (cx, cy) = stack.popLast() {
            guard cx >= 0, cy >= 0, cx < Self.size, cy < Self.size, grid[cy][cx] == target else { continue }
            grid[cy][cx] = c
            stack += [(cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)]
        }
    }

    private func change(_ f: (inout [[Character]]) -> Void) {
        undo.append(grid)
        f(&grid)
        dirty = true
        Sound.shared.play(.click, volume: 0.5)
    }

    // MARK: targets

    static func parse(_ rows: [String]) -> [[Character]] {
        (0..<size).map { y in
            let r = y < rows.count ? Array(rows[y]) : []
            return (0..<size).map { x in x < r.count ? r[x] : "." }
        }
    }

    private func load(_ k: AppKind) {
        target = k
        grid = Self.parse(k.icon)
        undo = []
        dirty = false
    }

    private func pick(_ k: AppKind) {
        guard k != target else { return }
        Sound.shared.play(.click, volume: 0.5)
        guard dirty else { load(k); return }
        dialog = DialogSpec(title: T("Icon Studio"), message: T("Apply your new {0} icon first?", target.title),
                            icon: target.icon, buttons: [T("Apply"), T("Discard")]) { i, _ in
            if i == 0 { apply() }
            load(k)
        }
    }

    private func apply() {
        let rows = grid.map { String($0) }
        if rows == target.defaultIcon {
            prefs.customIcons[target.rawValue] = nil
        } else {
            prefs.customIcons[target.rawValue] = rows
        }
        dirty = false
        Sound.shared.play(.solved)
    }
}

/// The 16×16 editing grid with a checkerboard where pixels are see-through.
struct IconCanvas: View {
    let grid: [[Character]]
    let cell: CGFloat

    var body: some View {
        Canvas { ctx, size in
            for y in 0..<grid.count {
                for x in 0..<grid[y].count {
                    let r = CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)
                    if let c = PixelArt.palette[grid[y][x]] {
                        ctx.fill(Path(r), with: .color(c))
                    } else {
                        ctx.fill(Path(r), with: .color(Color(hex: 0xE8E8E2)))
                        ctx.fill(Path(CGRect(x: r.minX, y: r.minY, width: cell / 2, height: cell / 2)), with: .color(Color(hex: 0xD4D4CC)))
                        ctx.fill(Path(CGRect(x: r.midX, y: r.midY, width: cell / 2, height: cell / 2)), with: .color(Color(hex: 0xD4D4CC)))
                    }
                }
            }
            var lines = Path()
            for i in 1..<16 {
                let v = CGFloat(i) * cell
                lines.move(to: CGPoint(x: v, y: 0)); lines.addLine(to: CGPoint(x: v, y: size.height))
                lines.move(to: CGPoint(x: 0, y: v)); lines.addLine(to: CGPoint(x: size.width, y: v))
            }
            ctx.stroke(lines, with: .color(.black.opacity(0.12)), lineWidth: 0.5)
        }
    }
}
