import SwiftUI

/// A Tune Box pattern: 8 pitches of a pentatonic scale plus 3 drums, over 16 steps.
struct Tune: Equatable {
    static let steps = 16, notes = 8, drums = 3
    static let rows = notes + drums
    /// Top row is highest. Pentatonic, so any pattern sounds friendly.
    static let freqs: [Double] = [659.25, 587.33, 523.25, 440.00, 392.00, 329.63, 293.66, 261.63]
    static let labels = ["E", "D", "C", "A", "G", "E", "D", "C", "BD", "SN", "HH"]
    static let voices = ["Bell", "Chip", "Organ", "Pluck", "Synth"]
    /// Pluck and Synth come with the SoundWave 16 sound card from the Halcyon Store.
    static var unlockedVoices: Int { Wallet.shared.has("sound") ? voices.count : 3 }

    var cells = [Bool](repeating: false, count: rows * steps)
    var bpm = 112
    var voice = 0

    init() {}

    init(bytes: [UInt8]) {
        let n = Self.rows * Self.steps
        guard bytes.count >= n else { return }
        cells = bytes.prefix(n).map { $0 != 0 }
        if bytes.count > n { bpm = min(200, max(60, Int(bytes[n]))) }
        if bytes.count > n + 1 { voice = min(Self.voices.count - 1, Int(bytes[n + 1])) }
    }

    var bytes: [UInt8] { cells.map { $0 ? 1 : 0 } + [UInt8(bpm), UInt8(voice)] }

    subscript(row: Int, step: Int) -> Bool {
        get { cells[row * Self.steps + step] }
        set { cells[row * Self.steps + step] = newValue }
    }

    var isEmpty: Bool { !cells.contains(true) }

    static var sunrise: Tune {
        var t = Tune()
        t.bpm = 104
        for (step, row) in [(0, 7), (2, 5), (4, 4), (6, 3), (8, 2), (10, 3), (11, 2), (12, 1), (14, 0)] { t[row, step] = true }
        for s in [0, 8] { t[8, s] = true }
        for s in [4, 12] { t[9, s] = true }
        for s in stride(from: 0, to: 16, by: 2) { t[10, s] = true }
        return t
    }
}

struct TuneBoxView: View {
    @ObservedObject var win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var disk = Disk.shared
    @State private var tune = Tune()
    @State private var playing = false
    @State private var startedAt = Date()
    @State private var fileID: UUID?
    @State private var name = "UNTITLED.TUN"
    @State private var dirty = false
    @State private var paintValue: Bool?
    @State private var lastCell: Int?
    @State private var dialog: DialogSpec?
    @State private var picker: PickerSpec?
    /// Identifies this window's song to the shared loop player.
    @State private var loopID = UUID()

    var body: some View {
        MenuHost(menus: menus) {
            VStack(spacing: 8) {
                controls
                GeometryReader { geo in
                    let label: CGFloat = 26
                    let cw = floor((geo.size.width - label) / CGFloat(Tune.steps) * 3) / 3
                    let ch = floor(min(cw * 1.15, geo.size.height / CGFloat(Tune.rows)) * 3) / 3
                    HStack(alignment: .top, spacing: 0) {
                        VStack(spacing: 0) {
                            ForEach(0..<Tune.rows, id: \.self) { r in
                                Text(Tune.labels[r]).font(.halcyon(r >= Tune.notes ? 0.75 : 1)).foregroundStyle(UI.ink)
                                    .frame(width: label, height: ch)
                            }
                        }
                        TimelineView(.animation(paused: !playing)) { tl in
                            TuneGrid(tune: tune, playStep: playing ? currentStep(tl.date) : nil, cw: cw, ch: ch)
                        }
                        .frame(width: cw * CGFloat(Tune.steps), height: ch * CGFloat(Tune.rows))
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0)
                            .onChanged { g in paint(at: g.location, cw: cw, ch: ch) }
                            .onEnded { _ in paintValue = nil; lastCell = nil })
                    }
                    .padding(UI.px * 2)
                    .bevel(.sunken, fill: UI.paper)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
                Text(prefs.startupTune == fileID?.uuidString && fileID != nil ? T("\u{2605} This is your startup sound") : T("Tap squares to add notes. Drag to paint."))
                    .font(.halcyon()).foregroundStyle(UI.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6).frame(height: 22).bevel(.thinSunken)
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 4)
        }
        .dialog($dialog)
        .filePicker($picker)
        .onAppear(perform: load)
        .onChange(of: disk.file(fileID)?.name) { _, renamed in
            if let n = renamed, n != name { name = n; updateTitle() }
        }
        .onDisappear { Sound.shared.stopLoop(owner: loopID) }
        // Another Tune Box window took the speaker, or a call stopped the sound.
        .onReceive(NotificationCenter.default.publisher(for: Sound.loopOwnerChanged)) { n in
            if playing, n.object as? UUID != loopID { playing = false }
        }
        .onChange(of: win.minimized) { if win.minimized { stop() } }
        // The pet dances to whatever is playing.
        .onChange(of: playing) { if playing { TuneBeat.start(bpm: tune.bpm, at: startedAt, owner: loopID) } else { TuneBeat.stop(owner: loopID) } }
        .onChange(of: startedAt) { if playing { TuneBeat.start(bpm: tune.bpm, at: startedAt, owner: loopID) } }
        .onDisappear { if playing { TuneBeat.stop(owner: loopID) } }
    }

    private var controls: some View {
        HStack(spacing: 6) {
            Button { playing ? stop() : start() } label: {
                Text(playing ? T("\u{25a0} Stop") : T("\u{25b6} Play")).frame(width: 66)
            }
            .buttonStyle(.retro(bold: true))
            Button(T("\u{2212}")) { setTempo(tune.bpm - 8) }.buttonStyle(.retro)
            Text("\(tune.bpm)").font(.halcyon(bold: true)).foregroundStyle(UI.ink).frame(width: 30)
                .overlay(alignment: .bottom) { Text(T("BPM")).font(.halcyon(0.75)).foregroundStyle(UI.shadow).offset(y: 12) }
            Button(T("+")) { setTempo(tune.bpm + 8) }.buttonStyle(.retro)
            Spacer(minLength: 2)
            // Tapping cycles the instrument, like a knob with three clicks.
            Button {
                tune.voice = (tune.voice + 1) % Tune.unlockedVoices
                changed()
                if !playing { Sound.shared.play(.note(2, tune.voice)) }
            } label: {
                Text("\(T(Tune.voices[tune.voice])) \u{25bc}").frame(width: 62)
            }
            .buttonStyle(.retro)
        }
        .padding(.top, 2)
    }

    // MARK: editing

    private func paint(at p: CGPoint, cw: CGFloat, ch: CGFloat) {
        let c = Int(p.x / cw), r = Int(p.y / ch)
        guard c >= 0, r >= 0, c < Tune.steps, r < Tune.rows else { return }
        let i = r * Tune.steps + c
        guard i != lastCell else { return }
        lastCell = i
        let v = paintValue ?? !tune[r, c]
        paintValue = v
        guard tune[r, c] != v else { return }
        tune[r, c] = v
        if v { Sound.shared.play(.note(r, tune.voice), volume: 0.8) }
        changed()
    }

    private func changed() {
        if !dirty { dirty = true; updateTitle() }
        if playing { let t = tune; Sound.shared.playLoop(owner: loopID) { Sound.shared.renderTune(t, loop: true) } }
    }

    private func setTempo(_ b: Int) {
        tune.bpm = min(200, max(60, b))
        Sound.shared.play(.click, volume: 0.5)
        if playing { stop(); start() }
        changed()
    }

    // MARK: playback

    private func start() {
        let t = tune
        playing = true
        startedAt = Date()
        Sound.shared.playLoop(owner: loopID, { Sound.shared.renderTune(t, loop: true) }) { d in startedAt = d }
    }

    private func stop() {
        playing = false
        Sound.shared.stopLoop(owner: loopID)
    }

    private func currentStep(_ now: Date) -> Int {
        let step = 60.0 / Double(tune.bpm) / 4
        return Int(max(0, now.timeIntervalSince(startedAt)) / step) % Tune.steps
    }

    // MARK: menus and files

    private var menus: [MenuSpec] {
        [
            MenuSpec(title: T("File"), items: [
                MenuItem(title: T("New")) { askToSave { replace(Tune(), id: nil, name: "UNTITLED.TUN") } },
                MenuItem(title: T("Open\u{2026}")) { askToSave { openPicker() } },
                MenuItem(title: T("Save")) { save() },
                MenuItem(title: T("Save As\u{2026}")) { saveAs() },
                .divider,
                MenuItem(title: T("Set as Startup Sound")) {
                    save { if let id = fileID { prefs.startupTune = id.uuidString; Sound.shared.play(.ding); Awards.earn("composer") } }
                },
                MenuItem(title: T("Use Classic Chime"), enabled: !prefs.startupTune.isEmpty) { prefs.startupTune = "" },
                .divider,
                MenuItem(title: T("Share as Audio\u{2026}"), enabled: !tune.isEmpty) {
                    Share.tune(DiskFile(name: name, kind: .tune, pixels: tune.bytes))
                },
                .divider,
                MenuItem(title: T("Close")) { desk.requestClose(win) },
            ]),
            MenuSpec(title: T("Pattern"), items: [
                MenuItem(title: T("Clear Notes")) { for r in 0..<Tune.notes { for c in 0..<Tune.steps { tune[r, c] = false } }; changed() },
                MenuItem(title: T("Clear Drums")) { for r in Tune.notes..<Tune.rows { for c in 0..<Tune.steps { tune[r, c] = false } }; changed() },
                .divider,
                MenuItem(title: T("Surprise Melody")) { surprise() },
                MenuItem(title: T("Basic Beat")) {
                    for c in 0..<Tune.steps { tune[8, c] = c % 8 == 0; tune[9, c] = c % 8 == 4; tune[10, c] = c % 2 == 0 }
                    changed()
                },
            ]),
        ]
    }

    /// A random walk up and down the scale, so it always sounds like a tune.
    private func surprise() {
        for r in 0..<Tune.notes { for c in 0..<Tune.steps { tune[r, c] = false } }
        var row = Int.random(in: 3...6)
        for c in 0..<Tune.steps where c % 2 == 0 || Int.random(in: 0..<4) == 0 {
            tune[row, c] = true
            row = min(Tune.notes - 1, max(0, row + [-2, -1, -1, 0, 1, 1, 2].randomElement()!))
        }
        tune[Tune.notes - 1, Tune.steps - 2] = true
        changed()
    }

    private func updateTitle() { win.unsaved = dirty; win.title = "\(name)\(dirty ? "*" : "") - \(T("Tune Box"))" }

    private func load() {
        win.onCloseRequest = { askToSave { stop(); desk.close(win) } }
        if let f = disk.file(win.fileID), f.kind == .tune {
            replace(Tune(bytes: f.pixels), id: f.id, name: f.name)
        } else {
            replace(Tune.sunrise, id: nil, name: "UNTITLED.TUN")
        }
    }

    private func replace(_ t: Tune, id: UUID?, name n: String) {
        stop()
        tune = t
        fileID = id
        win.fileID = id
        name = n
        dirty = false
        updateTitle()
    }

    private func openPicker() {
        picker = PickerSpec(title: T("Open Tune"), kind: .tune) { id in
            if let f = disk.file(id) { replace(Tune(bytes: f.pixels), id: f.id, name: f.name) }
        }
    }

    private func askToSave(then: @escaping () -> Void) {
        guard dirty else { then(); return }
        dialog = DialogSpec(title: T("Tune Box"), message: T("Save changes to {0}?", name), buttons: [T("Yes"), T("No"), T("Cancel")]) { i, _ in
            if i == 0 { save(then: then) } else if i == 1 { then() }
        }
    }

    private func save(then: (() -> Void)? = nil) {
        guard let id = fileID, var f = disk.file(id), !f.trashed else { saveAs(then: then); return }
        f.pixels = tune.bytes
        disk.write(f)
        dirty = false
        updateTitle()
        Sound.shared.play(.seek)
        then?()
    }

    private func saveAs(then: (() -> Void)? = nil) {
        dialog = DialogSpec(title: T("Save Tune"), message: T("Tune name (8 letters or fewer):"), icon: PixelArt.tuneFile,
                            field: name == "UNTITLED.TUN" ? "" : String(name.prefix { $0 != "." }),
                            buttons: [T("Save"), T("Cancel")]) { i, raw in
            guard i == 0 else { return }
            guard let n = Disk.dosName(raw, ext: "TUN") else {
                DispatchQueue.main.async { dialog = DialogSpec(title: T("Tune Box"), message: T("Please type a name using letters and numbers.")) }
                return
            }
            DispatchQueue.main.async {
                disk.confirmSave(n, current: fileID, window: win, in: desk, ask: { dialog = $0 }) {
                    var f = DiskFile.saving(n, kind: .tune, on: disk)
                    f.pixels = tune.bytes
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
}

struct TuneGrid: View {
    let tune: Tune
    let playStep: Int?
    let cw: CGFloat
    let ch: CGFloat

    var body: some View {
        Canvas { ctx, size in
            for c in 0..<Tune.steps where (c / 4) % 2 == 1 {
                ctx.fill(Path(CGRect(x: CGFloat(c) * cw, y: 0, width: cw, height: size.height)), with: .color(Color(hex: 0xEFEFE8)))
            }
            ctx.fill(Path(CGRect(x: 0, y: CGFloat(Tune.notes) * ch, width: size.width, height: CGFloat(Tune.drums) * ch)), with: .color(Color(hex: 0xF6EEE2).opacity(0.7)))
            if let s = playStep {
                ctx.fill(Path(CGRect(x: CGFloat(s) * cw, y: 0, width: cw, height: size.height)), with: .color(UI.orange.opacity(0.25)))
            }
            for r in 0..<Tune.rows {
                for c in 0..<Tune.steps {
                    let cell = CGRect(x: CGFloat(c) * cw, y: CGFloat(r) * ch, width: cw, height: ch).insetBy(dx: 1.5, dy: 1.5)
                    if tune[r, c] {
                        let color = r >= Tune.notes ? UI.orange : UI.teal
                        let hit = playStep == c
                        ctx.fill(Path(cell), with: .color(hit ? .white : color))
                        ctx.fill(Path(CGRect(x: cell.minX, y: cell.minY, width: cell.width, height: UI.px)), with: .color(.white.opacity(0.5)))
                        ctx.stroke(Path(cell), with: .color(UI.ink), lineWidth: 1)
                    } else {
                        ctx.stroke(Path(cell), with: .color(Color(hex: 0xD6D6CE)), lineWidth: 0.75)
                    }
                }
            }
            ctx.fill(Path(CGRect(x: 0, y: CGFloat(Tune.notes) * ch - 0.75, width: size.width, height: 1.5)), with: .color(UI.shadow))
        }
    }
}
