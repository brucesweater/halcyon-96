import SwiftUI

/// The gray desktop: wallpaper, icons, windows, taskbar and the Halcyon menu.
struct DesktopView: View {
    let screen: CGSize
    let insets: EdgeInsets
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var disk = Disk.shared
    @ObservedObject private var mail = MailBox.shared
    @ObservedObject private var petStore = PetStore.shared
    @ObservedObject private var antics = PetAntics.shared
    @ObservedObject private var toasts = Toasts.shared
    @ObservedObject private var notices = Notices.shared
    @ObservedObject private var surprises = Surprises.shared
    @ObservedObject private var quake = Quake.shared
    @ObservedObject private var trips = PetTrips.shared
    @ObservedObject private var midnight = Midnight.shared
    @ObservedObject private var folders = Folders.shared
    @State private var selectedIcon: DeskItem?
    @State private var dragging: (DeskItem, CGSize)?
    @State private var shown = false
    /// Where the desktop was long-pressed: its little menu is open there.
    @State private var deskMenu: CGPoint?
    @State private var touch = TouchSpot()
    /// True while a finger is on the wallpaper; SwiftUI resets it even when the touch is cancelled.
    @GestureState private var touching = false

    static let baseKinds: [AppKind] = [.disk, .mail, .navigator, .store, .notepad, .calculator, .paint, .camera, .defrag, .bugs, .dialup,
                                       .sectors, .snake, .pinball, .quest, .tunes, .icons, .pet, .fame, .control, .trash]

    /// Halcyon Prompt joins the desktop once its secret is found.
    private var iconKinds: [AppKind] {
        prefs.secrets.contains("prompt") ? Self.baseKinds.dropLast() + [.prompt, .trash] : Self.baseKinds
    }

    /// What sits on the desktop: programs that aren't in a folder, each folder where its first
    /// program would be (empty ones at the end), and the Trash last.
    private var items: [DeskItem] {
        let filed = Set(folders.list.flatMap(\.items))
        let anchors = Dictionary(grouping: folders.list) { f in iconKinds.firstIndex { f.items.contains($0.rawValue) } ?? Int.max }
        var out: [DeskItem] = []
        for (i, k) in iconKinds.enumerated() where k != .trash {
            out += (anchors[i] ?? []).map { .folder($0.id) }
            if !filed.contains(k.rawValue) { out.append(.app(k)) }
        }
        out += (anchors[Int.max] ?? []).map { .folder($0.id) }
        return out + [.app(.trash)]
    }

    /// Screen y of the taskbar's top edge.
    private var baseY: CGFloat { screen.height - insets.bottom - UI.taskbarHeight + UI.px }

    private var bounds: CGRect {
        let top = max(insets.top, 20)
        return CGRect(x: 0, y: top, width: screen.width, height: screen.height - top - insets.bottom - UI.taskbarHeight)
    }

    // MARK: icon grid

    private var cols: Int { max(3, Int((screen.width - 8) / 90)) }
    /// Enough rows for every icon: on a short screen the rows get tighter instead of icons piling up.
    private var rows: Int {
        max(4, Int((bounds.height - 8) / 84), Int((Double(items.count) / Double(cols)).rounded(.up)))
    }
    private var cell: CGSize { CGSize(width: (screen.width - 8) / CGFloat(cols), height: min(84, (bounds.height - 8) / CGFloat(rows))) }

    /// Every icon's grid slot: where the user dragged it, else its home spot (the Trash in the
    /// last one), else the first free one.
    private var slots: [DeskItem: Int] {
        let all = items
        let count = rows * cols
        var used = Set<Int>(), out: [DeskItem: Int] = [:]
        for it in all {
            if let s = prefs.iconSlots[it.key], s < count, !used.contains(s) { out[it] = s; used.insert(s) }
        }
        for (i, it) in all.enumerated() where out[it] == nil {
            var s = it == .app(.trash) ? count - 1 : min(i, count - 1)
            if used.contains(s) { s = (0..<count).first { !used.contains($0) } ?? 0 }
            out[it] = s
            used.insert(s)
        }
        return out
    }

    private func slot(_ item: DeskItem) -> Int { slots[item] ?? 0 }

    /// The grid spot under a point.
    private func slotIndex(at p: CGPoint) -> Int {
        let c = min(cols - 1, max(0, Int((p.x - 4) / cell.width)))
        let r = min(rows - 1, max(0, Int((p.y - bounds.minY - 6) / cell.height)))
        return r * cols + c
    }

    private func origin(_ slot: Int) -> CGPoint {
        CGPoint(x: 4 + CGFloat(slot % cols) * cell.width, y: bounds.minY + 6 + CGFloat(slot / cols) * cell.height)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Wallpaper(name: prefs.wallpaper)
                .frame(width: screen.width, height: screen.height)
                .contentShape(Rectangle())
                // A tap clears the selection; holding still opens New Folder and Arrange Icons where
                // the finger is. Timed by hand (TouchSpot): one touch is never both.
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("desk"))
                    .updating($touching) { _, on, _ in on = true }
                    .onChanged { g in
                        touch.moved(from: g.startLocation, by: hypot(g.translation.width, g.translation.height)) { at in
                            Haptics.pickUp()
                            desk.startOpen = false
                            deskMenu = at
                        }
                    }
                    .onEnded { g in
                        if touch.ended(by: hypot(g.translation.width, g.translation.height)) {
                            selectedIcon = nil
                            desk.startOpen = false
                            deskMenu = nil
                        }
                    })

            if let h = Holiday.today() {
                SeasonOverlay(holiday: h, size: screen)
            }

            let spots = slots
            ForEach(Array(items.enumerated()), id: \.element) { i, item in
                icon(item, at: origin(spots[item] ?? 0))
                    .modifier(Wiggle(on: surprises.active == .virus, seed: i))
                    .scaleEffect(shown ? 1 : 0.3)
                    .opacity(shown ? 1 : 0)
                    .animation(.spring(duration: 0.35, bounce: 0.4).delay(Double(i) * 0.05), value: shown)
                    .animation(.interpolatingSpring(stiffness: 70, damping: 7).delay(Double(i % 6) * 0.05), value: quake.icons[item.key])
            }

            if petStore.pet == nil {
                // A brand-new desktop: an egg waits on the taskbar, asking to be tapped.
                DesktopEgg()
                    .offset(x: UI.snap(screen.width * 0.22), y: UI.snap(baseY - 124))
                    .onTapGesture { Haptics.tap(); desk.open(.pet) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(T("Hatch your pet"))
                    .accessibilityAddTraits(.isButton)
            }

            ForEach(desk.windows) { w in
                WindowView(win: w)
                    .transition(.opacity)
            }

            if prefs.petWalks {
                // The pet strolls along the top edge of the taskbar.
                PetWalker(width: screen.width, baseY: baseY)
                    .frame(width: screen.width, height: baseY, alignment: .bottomLeading)
                    .zIndex(99_000)
            }

            if let g = trips.guest {
                // A friend's pet, visiting.
                GuestWalker(design: g, width: screen.width)
                    .frame(width: screen.width, height: baseY, alignment: .bottomLeading)
                    .zIndex(99_001)
            }

            if quake.isDown {
                Button(T("Arrange Icons")) { quake.arrange(desk) }
                    .buttonStyle(.retro(bold: true))
                    .compositingGroup()
                    .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
                    .frame(width: screen.width)
                    .offset(y: bounds.minY + 8)
                    .zIndex(99_200)
                    .transition(.opacity)
            }

            SurpriseLayer(screen: screen, trashAt: origin(slot(.app(.trash))))
                .zIndex(surprises.active == .power || surprises.secret == .night ? 100_005 : 99_400)

            if let t = toasts.current {
                ToastView(toast: t)
                    .padding(.trailing, 6)
                    .padding(.bottom, 8)
                    .frame(width: screen.width, height: baseY, alignment: .bottomTrailing)
                    .zIndex(99_500)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            // A program being dragged out of a folder window, above every window.
            FolderGhost(cellWidth: cell.width)
                .frame(width: screen.width, height: screen.height)
                .allowsHitTesting(false)
                .zIndex(99_300)

            if let at = deskMenu {
                Color.black.opacity(0.001)
                    .frame(width: screen.width, height: screen.height)
                    .onTapGesture { deskMenu = nil }
                    .zIndex(99_600)
                DeskMenu(newFolder: { newFolder(at: at) }, arrange: arrangeIcons)
                    .offset(x: UI.snap(min(at.x, screen.width - 186)), y: UI.snap(max(bounds.minY, min(at.y, baseY - 80))))
                    .zIndex(99_601)
            }

            Taskbar(screen: screen, insets: insets)
                .offset(y: screen.height - insets.bottom - UI.taskbarHeight)
                .zIndex(100_000)

            if desk.startOpen {
                Color.black.opacity(0.001)
                    .frame(width: screen.width, height: screen.height)
                    .onTapGesture { desk.startOpen = false }
                    .zIndex(100_001)
                // The menu stays below the camera and the rounded corners: it takes the tallest rows
                // that fit there, and scrolls only on the smallest iPhones.
                let top = bounds.minY + 6
                ViewThatFits(in: .vertical) {
                    ForEach([31, 30, 29, 28, 27, 26, 25] as [CGFloat], id: \.self) { StartMenu(rowHeight: $0, screenWidth: screen.width) }
                    // Opens at its foot, next to the Halcyon button, like the menus above.
                    ScrollView(showsIndicators: false) { StartMenu(rowHeight: 25, screenWidth: screen.width) }
                        .defaultScrollAnchor(.bottom)
                        .frame(width: 232)
                }
                    .padding(.leading, 2)
                    .padding(.bottom, 1)
                    .frame(width: screen.width, height: baseY - UI.px - top, alignment: .bottomLeading)
                    .offset(y: top)
                    .zIndex(100_002)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if desk.shutdownAsked {
                ShutdownDialog()
                    .frame(width: screen.width, height: screen.height)
                    .zIndex(100_003)
            }

            if let m = midnight.since {
                MidnightView(start: m) { withAnimation { midnight.end() } }
                    .frame(width: screen.width, height: screen.height)
                    .zIndex(100_009)
                    .transition(.opacity)
            }

            if desk.hiccup {
                HiccupView(pays: desk.hiccupPays) { withAnimation { desk.hiccup = false } }
                    .frame(width: screen.width, height: screen.height)
                    .zIndex(100_010)
                    .transition(.opacity)
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .modifier(QuakeRattle(amount: quake.rattle))
        .dialog($desk.powerDialog)
        .dialog($notices.current)
        .coordinateSpace(name: "desk")
        .animation(.easeOut(duration: 0.14), value: desk.windows.map(\.id))
        .animation(.easeOut(duration: 0.12), value: desk.startOpen)
        .onAppear {
            desk.bounds = bounds
            shown = true
            Toasts.shared.ready = true
            DeskActions.desk = desk
            Surprises.shared.arm(desk)
            #if DEBUG
            if Prefs.flag("quake") { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { earthquake() } }
            // -visitor YES: a friend's pet arrives, as if a .h96 pet file had been opened.
            if Prefs.flag("visitor") && trips.guest == nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { trips.welcome(PetDesign(body: 1, color: 4, eyes: 1, hat: 2, pattern: 1, blush: true, name: "Mochi")) }
            }
            #endif
        }
        .onDisappear { Toasts.shared.ready = false; Surprises.shared.disarm() }
        .onChange(of: screen) { desk.bounds = bounds }
        .onReceive(NotificationCenter.default.publisher(for: Quake.shook)) { _ in earthquake() }
        .onReceive(NotificationCenter.default.publisher(for: Folders.dropped)) { n in
            if let d = n.object as? FolderDrop { land(d) }
        }
        // Folders are about to change (a folder deleted, a program moved between folders): keep
        // every icon where it is, so the change doesn't shuffle the desktop.
        .onReceive(NotificationCenter.default.publisher(for: Folders.willChange)) { _ in prefs.iconSlots = pinned(slots) }
        // A cancelled touch (a call, Control Center) never reaches onEnded: stop its long-press clock.
        .onChange(of: touching) { _, on in if !on { touch.cancel() } }
        // The long-press menu closes when anything else happens on the desktop.
        .onChange(of: desk.startOpen) { _, open in if open { deskMenu = nil } }
        .onChange(of: desk.windows.map(\.id)) { deskMenu = nil }
        .onChange(of: quake.rattle) { deskMenu = nil }
    }

    /// Shaking the iPhone (Pinball uses a shake to nudge the table instead).
    private func earthquake() {
        guard desk.active?.kind != .pinball, !desk.hiccup, surprises.active == nil, surprises.secret == nil,
              midnight.since == nil else { return }
        let s = slots
        let spots = Dictionary(uniqueKeysWithValues: items.map { ($0.key, origin(s[$0] ?? 0)) })
        quake.shake(desk, spots: spots, cell: cell, floor: baseY)
    }

    /// The folder under a point: an open folder window on top there, else a folder icon's spot.
    private func folderTarget(at p: CGPoint, skipping item: DeskItem? = nil) -> UUID? {
        if let w = desk.windows.filter({ !$0.minimized && $0.frame.contains(p) }).max(by: { $0.z < $1.z }) {
            return w.kind == .folder ? w.fileID : nil
        }
        let s = slots
        for case .folder(let id) in items where DeskItem.folder(id) != item {
            if CGRect(origin: origin(s[.folder(id)] ?? 0), size: cell).contains(p) { return id }
        }
        return nil
    }

    /// Puts an icon on a grid spot; whatever was there takes the icon's old spot.
    private func place(_ item: DeskItem, at target: Int) {
        let now = slots
        var saved = pinned(now)
        if let other = saved.first(where: { $0.value == target && $0.key != item.key })?.key {
            saved[other] = now[item]
            // Its fall offset was measured from the spot it is leaving: it lands back in the grid.
            quake.pickUp(other)
        }
        saved[item.key] = target
        withAnimation(.easeOut(duration: 0.15)) { prefs.iconSlots = saved }
        Sound.shared.play(.click)
    }

    /// A program dragged out of a folder window: into the folder under the finger, or onto the
    /// desktop at the spot under it. Let go over the taskbar, it stays in its folder.
    private func land(_ d: FolderDrop) {
        if let id = folderTarget(at: d.at) {
            if id != d.from {
                withAnimation(.easeOut(duration: 0.15)) { folders.move(d.kind, into: id) }
                Sound.shared.play(.seek)
            }
            return
        }
        guard d.at.y < baseY else { return }
        var keep = pinned(slots)
        folders.takeOut(d.kind)
        // The spot under the finger, or the next free one if something is already there.
        let count = rows * cols, used = Set(keep.values), target = slotIndex(at: d.at)
        keep[DeskItem.app(d.kind).key] = (Array(target..<count) + Array(0..<target)).first { !used.contains($0) } ?? target
        withAnimation(.easeOut(duration: 0.15)) { prefs.iconSlots = keep }
        Sound.shared.play(.click)
    }

    /// Every icon's spot as it is now, to save: then a program joining or leaving the desktop
    /// doesn't shuffle the others.
    private func pinned(_ now: [DeskItem: Int]) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: now.map { ($0.key.key, $0.value) })
    }

    /// A new folder where the desktop was long-pressed (if that spot is free), then its name.
    private func newFolder(at p: CGPoint) {
        deskMenu = nil
        let id = folders.create()
        let target = slotIndex(at: p)
        if !slots.contains(where: { $0.key != .folder(id) && $0.value == target }) {
            prefs.iconSlots[DeskItem.folder(id).key] = target
        }
        Sound.shared.play(.click)
        Notices.shared.show(DialogSpec(title: T("New Folder"), message: T("Name for the new folder:"), icon: PixelArt.folder,
                                       field: T("New Folder"), capitals: false, buttons: [T("OK"), T("Cancel")]) { i, raw in
            if i == 0 { Folders.shared.rename(id, to: raw) }
        })
    }

    /// Every icon back to its home spot (and the pile after an earthquake picked up).
    private func arrangeIcons() {
        deskMenu = nil
        if quake.isDown { quake.arrange(desk) }
        withAnimation(.spring(duration: 0.4, bounce: 0.2)) { prefs.iconSlots = [:] }
        Sound.shared.play(.seek)
    }

    @ViewBuilder
    private func icon(_ item: DeskItem, at o: CGPoint) -> some View {
        let drag = dragging?.0 == item ? dragging!.1 : .zero
        let fall = quake.icons[item.key] ?? Quake.Fall(dx: 0, dy: 0, tilt: 0)
        Group {
            switch item {
            case .app(let k):
                DesktopIcon(title: k.title,
                            sprite: k == .trash && (!disk.trashed.isEmpty || antics.inTrash) ? PixelArt.trashFull : k.icon,
                            selected: selectedIcon == item,
                            busyWallpaper: Wallpaper.busy(prefs.wallpaper),
                            badge: k == .mail ? mail.unread : 0,
                            peek: k == .trash && antics.inTrash ? petStore.pet?.design : nil)
            case .folder(let id):
                // Mail tucked into a folder still shows its unread letters on the folder.
                DesktopIcon(title: folders.folder(id)?.title ?? "",
                            sprite: folders.folder(id)?.icon ?? PixelArt.folder,
                            selected: selectedIcon == item,
                            busyWallpaper: Wallpaper.busy(prefs.wallpaper),
                            badge: folders.folder(id)?.items.contains(AppKind.mail.rawValue) == true ? mail.unread : 0)
            }
        }
            .frame(width: cell.width + 6)
            .rotationEffect(.degrees(fall.tilt))
            .offset(x: o.x - 3 + drag.width + fall.dx, y: o.y + drag.height + fall.dy)
            .zIndex(dragging?.0 == item ? 50 : 0)
            .onTapGesture {
                selectedIcon = item
                Haptics.tap()
                switch item {
                case .app(let k): desk.open(k)
                case .folder(let id): desk.openFolder(id)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { g in
                        if dragging == nil { Haptics.pickUp() }
                        selectedIcon = item
                        dragging = (item, g.translation)
                    }
                    .onEnded { g in
                        dragging = nil
                        Haptics.drop()
                        let p = CGPoint(x: o.x + fall.dx + g.translation.width + cell.width / 2, y: o.y + fall.dy + g.translation.height + 30)
                        quake.pickUp(item.key)
                        // A program let go over a folder (its icon or its open window) goes inside.
                        if case .app(let k) = item, !Folders.pinned.contains(k), let id = folderTarget(at: p, skipping: item) {
                            var keep = pinned(slots)
                            keep[item.key] = nil
                            withAnimation(.easeOut(duration: 0.15)) {
                                folders.move(k, into: id)
                                prefs.iconSlots = keep
                            }
                            Sound.shared.play(.seek)
                            return
                        }
                        place(item, at: slotIndex(at: p))
                    }
            )
    }
}

/// Times a touch on the wallpaper: held still for 0.45 s it's a long press, else a tap. A class,
/// so following the finger doesn't redraw the desktop.
private final class TouchSpot {
    private var timer: DispatchWorkItem?
    private var down = false
    private var long = false

    /// Every move of the finger. The first starts the clock; wandering off stops it.
    func moved(from start: CGPoint, by distance: CGFloat, onLong: @escaping (CGPoint) -> Void) {
        if !down {
            down = true
            long = false
            let w = DispatchWorkItem { [weak self] in
                self?.long = true
                onLong(start)
            }
            timer = w
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: w)
        } else if distance > 10 {
            timer?.cancel()
        }
    }

    /// The finger lifted: true for a plain tap (not a long press, didn't wander).
    func ended(by distance: CGFloat) -> Bool {
        timer?.cancel()
        down = false
        return !long && distance <= 10
    }

    /// The touch went away without ending (cancelled): no long press, and the next touch starts fresh.
    func cancel() {
        timer?.cancel()
        down = false
    }
}

/// Long-press on the desktop: New Folder and Arrange Icons.
private struct DeskMenu: View {
    let newFolder: () -> Void
    let arrange: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row(T("New Folder"), newFolder)
            row(T("Arrange Icons"), arrange)
        }
        .padding(UI.px * 2)
        .frame(width: 180)
        .bevel(.raised)
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
    }

    private func row(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.halcyon())
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .frame(height: 31)
                .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowStyle())
    }
}

struct DesktopIcon: View {
    let title: String
    let sprite: [String]
    let selected: Bool
    var busyWallpaper = false
    /// Unread letters on the Mail icon.
    var badge = 0
    /// The pet peeking out of the Trash.
    var peek: PetDesign?

    var body: some View {
        VStack(spacing: 4) {
            Sprite(rows: sprite, pixel: UI.px * 2)
                .overlay { if selected { Dither(color: UI.teal.opacity(0.7)).mask(Sprite(rows: sprite, pixel: UI.px * 2)) } }
                .overlay(alignment: .top) {
                    if let d = peek {
                        TimelineView(.periodic(from: .now, by: 0.6)) { tl in
                            let up = Int(tl.date.timeIntervalSinceReferenceDate / 0.6) % 4 != 0
                            PetSprite(design: d, mood: up ? .happy : .blink, pixel: 1.5)
                                .frame(width: 24, height: 12, alignment: .top)
                                .clipped()
                                .offset(y: up ? -9 : -5)
                        }
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if badge > 0 {
                        Text("\(badge)")
                            .font(.halcyon(bold: true))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .fixedSize()
                            .background { Color(hex: 0xC8402E) }
                            .overlay(Rectangle().stroke(Color.white, lineWidth: UI.px))
                            .offset(x: 8, y: -6)
                    }
                }
            Text(title)
                .font(.halcyon())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 1)
                .padding(.vertical, 1)
                .shadow(color: selected ? .clear : .black, radius: 0, x: UI.px, y: UI.px)
                .background(selected ? UI.teal : busyWallpaper ? Color.black.opacity(0.55) : Color.clear)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(badge > 0 ? "\(title), \(T("{0} new letters", badge))" : title)
        .accessibilityAddTraits(.isButton)
    }
}

struct Wallpaper: View {
    let name: String
    @ObservedObject private var disk = Disk.shared

    static var choices: [(id: String, label: String)] {
        [("gray", T("Gray")), ("weave", T("Weave")), ("teal", T("Lagoon")), ("dusk", T("Dusk")), ("brick", T("Brick"))]
            + Catalog.items.filter { $0.kind == .wallpaper && Wallet.shared.has($0.id) }.map { ($0.id, $0.name.text) }
    }

    /// Wallpapers busy enough that icon labels need a dark backing.
    static func busy(_ name: String) -> Bool { name.hasPrefix("pic:") || ["brick", "wp-checkers", "wp-circuit", "wp-clouds"].contains(name) }

    var body: some View {
        switch name {
        case "weave":
            ZStack { UI.desktop; Dither(color: Color(hex: 0x6E726F)) }
        case "teal":
            Color(hex: 0x1F6F78)
        case "dusk":
            LinearGradient(colors: [Color(hex: 0x2B2350), Color(hex: 0x7A4AA8), Color(hex: 0xE8822C)], startPoint: .top, endPoint: .bottom)
        case "brick":
            Canvas { ctx, size in
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x8C4A3A)))
                let h: CGFloat = 16, w: CGFloat = 36
                var row = 0
                var y: CGFloat = 0
                while y < size.height {
                    ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: UI.px)), with: .color(Color(hex: 0x5E2E24)))
                    var x: CGFloat = row % 2 == 0 ? 0 : w / 2
                    while x < size.width {
                        ctx.fill(Path(CGRect(x: x, y: y, width: UI.px, height: h)), with: .color(Color(hex: 0x5E2E24)))
                        x += w
                    }
                    y += h; row += 1
                }
            }
        case "wp-sky", "wp-circuit", "wp-checkers", "wp-clouds":
            StoreWallpaper(name: name)
        default:
            if name.hasPrefix("pic:"), let id = UUID(uuidString: String(name.dropFirst(4))), let f = disk.file(id), !f.trashed {
                PictureTile(frames: f.allFrames, fps: f.fps ?? 4)
            } else {
                UI.desktop
            }
        }
    }
}

/// The four wallpapers from the Halcyon Store, drawn from a fixed seed so they never change.
struct StoreWallpaper: View {
    let name: String

    var body: some View {
        Canvas { ctx, size in
            var rng = SeededRNG(seed: 1996)
            func r(_ a: CGFloat, _ b: CGFloat) -> CGFloat { CGFloat.random(in: a...b, using: &rng) }
            let all = CGRect(origin: .zero, size: size)
            let p = UI.px
            switch name {
            case "wp-sky":
                ctx.fill(Path(all), with: .linearGradient(Gradient(colors: [Color(hex: 0x0B1030), Color(hex: 0x23305A), Color(hex: 0x3A3F7A)]),
                                                          startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                for _ in 0..<140 {
                    let s = r(0, 1) > 0.85 ? p * 2 : p
                    ctx.fill(Path(CGRect(x: UI.snap(r(0, size.width)), y: UI.snap(r(0, size.height * 0.9)), width: s, height: s)),
                             with: .color(.white.opacity(Double(r(0.4, 1)))))
                }
                drawSprite(["..kkkk..", ".kYYYYk.", "kYYYYk..", "kYYYk...", "kYYYk...", "kYYYYk..", ".kYYYYk.", "..kkkk.."], ctx,
                           CGPoint(x: size.width * 0.78, y: size.height * 0.16), p * 4)
            case "wp-circuit":
                ctx.fill(Path(all), with: .color(Color(hex: 0x1E5A3A)))
                for _ in 0..<60 {
                    var path = Path()
                    var pt = CGPoint(x: UI.snap(r(0, size.width)), y: UI.snap(r(0, size.height)))
                    path.move(to: pt)
                    for _ in 0..<3 {
                        if r(0, 1) > 0.5 { pt.x += r(-90, 90) } else { pt.y += r(-90, 90) }
                        path.addLine(to: CGPoint(x: UI.snap(pt.x), y: UI.snap(pt.y)))
                    }
                    ctx.stroke(path, with: .color(Color(hex: 0x6E9A3A)), lineWidth: p * 1.5)
                    ctx.fill(Path(ellipseIn: CGRect(x: pt.x - p * 3, y: pt.y - p * 3, width: p * 6, height: p * 6)), with: .color(Color(hex: 0xF2CF4A)))
                }
                for _ in 0..<8 {
                    // max(0, …): a small preview (the Store's 44 pt tile) is narrower than a chip.
                    let c = CGRect(x: UI.snap(r(0, max(0, size.width - 60))), y: UI.snap(r(0, max(0, size.height - 40))), width: 56, height: 34)
                    ctx.fill(Path(c), with: .color(Color(hex: 0x141414)))
                    for k in 0..<6 {
                        ctx.fill(Path(CGRect(x: c.minX + 4 + CGFloat(k) * 9, y: c.minY - 4, width: 3, height: 4)), with: .color(Color(hex: 0xC6C6BE)))
                        ctx.fill(Path(CGRect(x: c.minX + 4 + CGFloat(k) * 9, y: c.maxY, width: 3, height: 4)), with: .color(Color(hex: 0xC6C6BE)))
                    }
                }
            case "wp-checkers":
                let s: CGFloat = 32
                for y in 0..<Int(size.height / s) + 1 {
                    for x in 0..<Int(size.width / s) + 1 {
                        ctx.fill(Path(CGRect(x: CGFloat(x) * s, y: CGFloat(y) * s, width: s, height: s)),
                                 with: .color(Color(hex: (x + y) % 2 == 0 ? 0x2E8A92 : 0xD9893E)))
                    }
                }
            default:
                ctx.fill(Path(all), with: .linearGradient(Gradient(colors: [Color(hex: 0x6FA8E8), Color(hex: 0xB8DAF6)]),
                                                          startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                for _ in 0..<14 {
                    let cx = r(-20, size.width), cy = r(0, size.height * 0.85), w = r(60, 140)
                    for k in 0..<5 {
                        let bw = w * r(0.3, 0.6), bh = bw * 0.6
                        let rect = CGRect(x: UI.snap(cx + CGFloat(k) * w / 6), y: UI.snap(cy - bh / 2 + r(-6, 6)), width: UI.snap(bw), height: UI.snap(bh))
                        ctx.fill(Path(roundedRect: rect, cornerRadius: p * 3), with: .color(.white.opacity(0.92)))
                    }
                }
            }
        }
        .drawingGroup()
    }
}

/// A Paint picture repeated across the screen. A flipbook keeps moving.
struct PictureTile: View {
    let frames: [[UInt8]]
    var fps = 4

    init(pixels: [UInt8]) { frames = [pixels] }
    init(frames: [[UInt8]], fps: Int) { self.frames = frames; self.fps = max(1, fps) }

    var body: some View {
        if frames.count > 1 {
            TimelineView(.periodic(from: .now, by: 1 / Double(fps))) { tl in
                tile(frames[Int(tl.date.timeIntervalSinceReferenceDate * Double(fps)) % frames.count])
            }
        } else {
            tile(frames.first ?? [])
        }
    }

    private func tile(_ pixels: [UInt8]) -> some View {
        Canvas { ctx, size in
            let n = PicPalette.size
            let p = UI.px * 2
            let tile = CGFloat(n) * p
            guard pixels.count == n * n else { return }
            var paths = [Path](repeating: Path(), count: PicPalette.colors.count)
            for y in 0..<n {
                for x in 0..<n { paths[Int(pixels[y * n + x]) % PicPalette.count].addRect(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p, height: p)) }
            }
            var ty: CGFloat = 0
            while ty < size.height {
                var tx: CGFloat = 0
                while tx < size.width {
                    ctx.translateBy(x: tx, y: ty)
                    for (i, path) in paths.enumerated() { ctx.fill(path, with: .color(PicPalette.colors[i])) }
                    ctx.translateBy(x: -tx, y: -ty)
                    tx += tile
                }
                ty += tile
            }
        }
        .drawingGroup()
    }
}

// MARK: - taskbar

struct Taskbar: View {
    let screen: CGSize
    let insets: EdgeInsets
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var mail = MailBox.shared
    @ObservedObject private var wallet = Wallet.shared

    var body: some View {
        VStack(spacing: 0) {
            Color.white.frame(height: UI.px)
            HStack(spacing: 4) {
                Button {
                    desk.startOpen.toggle()
                    Sound.shared.play(.click)
                } label: {
                    HStack(spacing: 5) {
                        Sprite(rows: PixelArt.kingfisher, pixel: 1)
                        Text(T("Halcyon")).font(.halcyon(bold: true)).foregroundStyle(UI.ink)
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 32)
                    .offset(x: desk.startOpen ? UI.px : 0, y: desk.startOpen ? UI.px : 0)
                    .bevel(desk.startOpen ? .pressed : .raised)
                }
                .buttonStyle(.plain)

                UI.shadow.frame(width: UI.px, height: 30).overlay(alignment: .trailing) { Color.white.frame(width: UI.px).offset(x: UI.px) }
                    .padding(.horizontal, 2)

                // The window buttons share whatever room the Halcyon button and the tray leave.
                GeometryReader { geo in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 3) {
                            ForEach(desk.windows) { w in
                                TaskButton(win: w, width: TaskButton.width(count: desk.windows.count, room: geo.size.width))
                            }
                        }
                    }
                }
                .frame(height: 32)

                tray
            }
            .padding(.horizontal, 3)
            .frame(height: UI.taskbarHeight - UI.px)
            Spacer(minLength: 0)
        }
        .frame(width: screen.width, height: UI.taskbarHeight + insets.bottom, alignment: .top)
        .background(UI.face)
    }

    private var tray: some View {
        HStack(spacing: 6) {
            if wallet.has("turbo") {
                // Like the TURBO button on a 1996 tower: faster games, double bits.
                Button {
                    wallet.turbo.toggle()
                    Sound.shared.play(.click)
                    Haptics.tap()
                } label: {
                    VStack(spacing: 2) {
                        Rectangle().fill(wallet.turbo ? Color(hex: 0x5CF06A) : Color(hex: 0x2A4A2E))
                            .frame(width: 16, height: 5)
                            .overlay(Rectangle().stroke(UI.ink, lineWidth: 1))
                        Text(T("TURBO")).font(.halcyon(0.75, bold: true)).foregroundStyle(wallet.turbo ? UI.ink : UI.shadow)
                    }
                    .frame(height: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(wallet.turbo ? T("On") : T("Off"))
            }
            if mail.unread > 0 {
                Button { desk.open(.mail) } label: {
                    Sprite(rows: PixelArt.envelope, pixel: 1)
                        .frame(width: 20, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(T("{0} new letters", mail.unread))
            }
            Button {
                prefs.soundOn.toggle()
                if prefs.soundOn { Sound.shared.play(.click) } else { Sound.shared.stopAll() }
            } label: {
                Sprite(rows: prefs.soundOn ? PixelArt.speaker : PixelArt.speakerOff, pixel: 1)
                    .frame(width: 22, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(T("Sound"))
            .accessibilityValue(prefs.soundOn ? T("On") : T("Off"))
            TimelineView(.everyMinute) { tl in
                Text(Self.clock(tl.date, h24: prefs.clock24)).font(.halcyon()).foregroundStyle(UI.ink).fixedSize()
            }
        }
        .padding(.horizontal, 6)
        .frame(height: 30)
        .bevel(.thinSunken)
        .onTapGesture(count: 2) { desk.open(.control) }
    }

    static func clock(_ d: Date, h24: Bool) -> String {
        formatDate(d, h24 ? "Hmm" : "hmma")
    }
}

struct TaskButton: View {
    @ObservedObject var win: WindowModel
    let width: CGFloat
    @EnvironmentObject var desk: DesktopModel

    /// Like a 1996 taskbar: wide buttons with names for a few windows, narrower ones as more
    /// open, and just the icon once there's no room for a short name ("Juegos").
    static func width(count: Int, room: CGFloat) -> CGFloat {
        let n = CGFloat(max(count, 1))
        return max(34, min(130, ((room - 3 * (n - 1)) / n).rounded(.down)))
    }

    var body: some View {
        let down = win.isActive && !win.minimized
        Button { desk.taskbarTap(win) } label: {
            HStack(spacing: 4) {
                if width >= 76 {
                    Sprite(rows: win.icon, pixel: 1)
                    Text(win.title).font(.halcyon(bold: down)).foregroundStyle(UI.ink).lineLimit(1)
                    Spacer(minLength: 0)
                } else {
                    Spacer(minLength: 0)
                    Sprite(rows: win.icon, pixel: 1)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 5)
            .frame(width: width, height: 32)
            .offset(x: down ? UI.px : 0, y: down ? UI.px : 0)
            .background(down ? AnyView(ZStack { UI.face; Dither(color: .white.opacity(0.8)) }) : AnyView(UI.face))
            .overlay(BevelBorder(style: down ? .pressed : .raised))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(win.title)
        .accessibilityAddTraits(down ? .isSelected : [])
    }
}

// MARK: - Halcyon menu

/// The two menus that pop out of the Halcyon menu.
enum MenuGroup: String {
    case create, games

    var title: String { self == .games ? T("Games") : T("Create") }
    var icon: [String] { self == .games ? PixelArt.folderGames : PixelArt.folderCreate }
    var kinds: [AppKind] {
        self == .games ? [.defrag, .bugs, .dialup, .sectors, .snake, .pinball, .pet, .fame] : [.paint, .camera, .tunes, .icons, .quest]
    }
}

/// Games or Create, popped out beside the Halcyon menu.
struct PopoutMenu: View {
    static let rowHeight: CGFloat = 30
    /// Wide enough for the longest row in the language. On a narrow screen the menu then slides
    /// left over the Halcyon menu instead of cutting names short.
    static func width(_ g: MenuGroup) -> CGFloat {
        let widest = g.kinds.map { k in CGFloat(k.icon.map(\.count).max() ?? 16) * 1.5 + UI.textWidth(k.title) }.max() ?? 0
        // Row padding, the two 8 pt gaps (after the icon and before the spacer), the menu's edges.
        return max(196, (widest + 6 + 8 + 8 + 6 + UI.px * 4 + 2).rounded(.up))
    }
    let group: MenuGroup
    @EnvironmentObject var desk: DesktopModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(group.kinds, id: \.self) { k in
                Button { desk.open(k) } label: {
                    HStack(spacing: 8) {
                        Sprite(rows: k.icon, pixel: 1.5)
                        Text(k.title).font(.halcyon()).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 6)
                    .frame(height: Self.rowHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MenuRowStyle())
            }
        }
        .padding(.vertical, 2)
        .padding(UI.px * 2)
        .frame(width: Self.width(group))
        .bevel(.raised)
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
    }
}

struct StartMenu: View {
    static let width: CGFloat = 228
    /// 31 on tall screens; DesktopView picks shorter rows until the menu fits below the camera.
    var rowHeight: CGFloat = 31
    /// For keeping a popped-out menu on the screen.
    var screenWidth: CGFloat = 390
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var wallet = Wallet.shared
    /// Where the Games and Create rows are, so their menus pop out beside them.
    @State private var groupRows: [MenuGroup: CGFloat] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            row(.mail); row(.navigator); row(.store); row(.notepad); row(.calculator); row(.disk)
            if prefs.secrets.contains("prompt") { row(.prompt) }
            divider
            group(.create); group(.games)
            divider
            row(.control); row(.about)
            Button { desk.open(.store) } label: {
                item(PixelArt.coin, T("{0} bits", wallet.bits.formatted()))
            }
            .buttonStyle(MenuRowStyle())
            divider
            Button {
                desk.startOpen = false
                desk.shutdownAsked = true
            } label: {
                item(PixelArt.shutdown, T("Shut Down\u{2026}"))
            }
            .buttonStyle(MenuRowStyle())
        }
        .padding(.vertical, 3)
        .padding(.leading, MenuSpine.width)
        // The side bar is a background, so it is always exactly as tall as the items.
        .background(alignment: .leading) { MenuSpine() }
        .padding(UI.px * 2)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .bevel(.raised)
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
        .coordinateSpace(name: "startmenu")
        .overlay(alignment: .topLeading) { popout }
    }

    /// Games or Create, beside its row; moved left or up when it would leave the screen.
    @ViewBuilder private var popout: some View {
        if let g = desk.popout, let y = groupRows[g] {
            GeometryReader { geo in
                let h = CGFloat(g.kinds.count) * PopoutMenu.rowHeight + 4 + UI.px * 4
                PopoutMenu(group: g)
                    .offset(x: min(Self.width - UI.px * 3, screenWidth - 6 - PopoutMenu.width(g)),
                            y: max(0, min(y - UI.px * 2 - 2, geo.size.height - h)))
            }
        }
    }

    private func group(_ g: MenuGroup) -> some View {
        let open = desk.popout == g
        return Button {
            desk.popout = open ? nil : g
            Sound.shared.play(.click, volume: 0.6)
        } label: {
            HStack(spacing: 8) {
                Sprite(rows: g.icon, pixel: 1.5)
                Text(g.title).font(.halcyon())
                Spacer()
                MenuArrow().fill(.foreground).frame(width: UI.px * 4, height: UI.px * 7)
            }
            .padding(.horizontal, 6)
            .frame(height: rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowStyle(lit: open))
        .background(GeometryReader { geo in
            Color.clear
                .onAppear { groupRows[g] = geo.frame(in: .named("startmenu")).minY }
                .onChange(of: geo.frame(in: .named("startmenu")).minY) { _, y in groupRows[g] = y }
        })
    }

    private var divider: some View {
        VStack(spacing: 0) { UI.shadow.frame(height: UI.px); Color.white.frame(height: UI.px) }
            .padding(.vertical, 3).padding(.horizontal, 4)
    }

    private func row(_ k: AppKind) -> some View {
        Button { desk.open(k) } label: { item(k.icon, k.title) }
            .buttonStyle(MenuRowStyle())
    }

    private func item(_ sprite: [String], _ title: String) -> some View {
        HStack(spacing: 8) {
            Sprite(rows: sprite, pixel: 1.5)
            Text(title).font(.halcyon())
            Spacer()
        }
        .padding(.horizontal, 6)
        .frame(height: rowHeight)
        .contentShape(Rectangle())
    }
}

struct ShutdownDialog: View {
    @EnvironmentObject var desk: DesktopModel
    @State private var restart = false

    var body: some View {
        ZStack {
            Dither(color: .black.opacity(0.6))
                .contentShape(Rectangle())
            VStack(spacing: 0) {
                HStack {
                    Text(T("Shut Down Halcyon")).font(.halcyon(bold: true)).foregroundStyle(.white)
                    Spacer()
                }
                .padding(.horizontal, 6).frame(height: 24).background(UI.teal)
                HStack(alignment: .top, spacing: 12) {
                    Sprite(rows: PixelArt.shutdown, pixel: 2.5)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(T("What do you want the computer to do?")).font(.halcyon()).foregroundStyle(UI.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        RetroRadio(label: T("Shut down"), selected: !restart) { restart = false }
                        RetroRadio(label: T("Restart"), selected: restart) { restart = true }
                    }
                }
                .padding(12)
                HStack(spacing: 8) {
                    Button(T("OK")) {
                        desk.shutdownAsked = false
                        desk.requestPower(restart ? .restart : .shutDown)
                    }
                    .buttonStyle(.retro(bold: true, minWidth: 70))
                    Button(T("Cancel")) { desk.shutdownAsked = false }
                        .buttonStyle(.retro(minWidth: 70))
                }
                .padding(.bottom, 12)
            }
            .padding(UI.px * 3)
            .frame(width: 290)
            .bevel(.raised)
        }
        .onAppear { Sound.shared.play(.ding) }
    }
}

/// "You have a new letter" and friends, just above the taskbar. Tap to open.
struct ToastView: View {
    let toast: Toasts.Toast
    @EnvironmentObject var desk: DesktopModel

    var body: some View {
        HStack(spacing: 8) {
            Sprite(rows: toast.icon, pixel: 1.5)
            Text(toast.text).font(.halcyon()).foregroundStyle(UI.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: 260, alignment: .leading)
        .background { Color(hex: 0xFFFBE6) }
        .overlay(Rectangle().stroke(UI.ink, lineWidth: UI.px))
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
        .contentShape(Rectangle())
        .onTapGesture {
            if let k = toast.open { desk.open(k, file: toast.file) }
            Toasts.shared.dismiss()
        }
    }
}

/// The egg on a new desktop. It wobbles and asks to be tapped.
struct DesktopEgg: View {
    var body: some View {
        // It wobbles for 0.8 s in every 3 and its bubble bobs twice a second: draw only for those.
        TimelineView(PacedSchedule {
            let t = Date().timeIntervalSinceReferenceDate, k = t.truncatingRemainder(dividingBy: 3)
            return k < 0.8 ? 1.0 / 15 : min(3 - k, 0.5 - t.truncatingRemainder(dividingBy: 0.5)) + 0.01
        }) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let wob = (t.truncatingRemainder(dividingBy: 3)) < 0.8 ? sin(t * 18) * 0.12 : 0
            HStack(alignment: .top, spacing: 4) {
                Sprite(rows: PixelArt.egg, pixel: 3)
                    .rotationEffect(.radians(wob), anchor: .bottom)
                Text(T("Tap me!"))
                    .font(.halcyon(bold: true))
                    .foregroundStyle(UI.ink)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.white)
                    .overlay(Rectangle().stroke(UI.ink, lineWidth: UI.px))
                    .offset(y: CGFloat(Int(t * 2) % 2) * -3)
            }
        }
        .contentShape(Rectangle())
    }
}
