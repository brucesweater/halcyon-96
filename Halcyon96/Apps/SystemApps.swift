import SwiftUI
import UIKit

// MARK: - My Disk and Trash

struct DiskView: View {
    let win: WindowModel
    let showTrash: Bool
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var disk = Disk.shared
    @ObservedObject private var antics = PetAntics.shared
    @ObservedObject private var petStore = PetStore.shared
    @State private var selected: UUID?
    @State private var dialog: DialogSpec?

    private var files: [DiskFile] { showTrash ? disk.trashed : disk.live }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Sprite(rows: showTrash ? PixelArt.trash : PixelArt.computer, pixel: 1)
                Text(showTrash ? T("Trash") : "C:\\").font(.halcyon(bold: true))
                Spacer()
                Text(files.count == 1 ? T("1 file") : T("{0} files", files.count)).font(.halcyon())
            }
            .foregroundStyle(UI.ink)
            .padding(.horizontal, 6)
            .frame(height: 24)
            .bevel(.thinSunken)

            ScrollView {
                VStack(spacing: 0) {
                    if showTrash && antics.inTrash, let pet = petStore.pet { hidingPet(pet) }
                    ForEach(files) { f in row(f) }
                    if files.isEmpty && !(showTrash && antics.inTrash) {
                        Text(showTrash ? T("The Trash is empty.") : T("No files."))
                            .font(.halcyon()).foregroundStyle(UI.shadow).padding(20)
                    }
                }
                .padding(3)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .bevel(.sunken, fill: UI.paper)
            .onTapGesture { selected = nil }

            HStack(spacing: 6) {
                if showTrash {
                    Button(T("Restore")) { if let id = selected { disk.restore(id); selected = nil; Sound.shared.play(.seek) } }
                        .disabled(selected == nil)
                    Spacer()
                    Button(T("Empty Trash")) { confirmEmpty() }.disabled(files.isEmpty)
                } else {
                    Button(T("Open")) { if let id = selected { open(id) } }.disabled(selected == nil)
                    Button(T("Share")) { if let id = selected, let f = disk.file(id) { Share.any(f) } }.disabled(selected == nil)
                    Button(T("Rename")) { rename() }.disabled(selected == nil)
                    Button(T("Delete")) { if let id = selected { disk.trash(id); selected = nil; Sound.shared.play(.close) } }
                        .disabled(selected == nil)
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.retro)

            if !showTrash {
                Text(T("{0} KB free of 1,457 KB", disk.freeKB.formatted()))
                    .font(.halcyon()).foregroundStyle(UI.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4).frame(height: 20).bevel(.thinSunken)
            }
        }
        .padding(4)
        .dialog($dialog)
    }

    private func row(_ f: DiskFile) -> some View {
        let sel = selected == f.id
        return HStack(spacing: 8) {
            Sprite(rows: f.kind.icon, pixel: 1)
            Text(f.name).font(.halcyon())
            Spacer()
            Text("\(max(1, f.bytes / 1024)) KB").font(.halcyon())
            Text(Self.date(f.modified)).font(.halcyon()).frame(width: 64, alignment: .trailing)
        }
        .foregroundStyle(sel ? Color.white : UI.ink)
        .padding(.horizontal, 4)
        .frame(height: 28)
        .background(sel ? UI.teal : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            if sel && !showTrash { open(f.id) } else { selected = f.id }
        }
    }

    static func date(_ d: Date) -> String {
        formatDate(d, "yyMMdd")
    }

    /// Hide and seek: the pet curled up among the deleted files.
    private func hidingPet(_ pet: Pet) -> some View {
        HStack(spacing: 8) {
            PetSprite(design: pet.design, mood: .blink, pixel: 1)
                .frame(width: 16, height: 20)
            Text((Disk.dosName(pet.design.name, ext: "PET") ?? "PET.PET")).font(.halcyon(bold: true))
            Spacer()
            Text(T("(hiding)")).font(.halcyon()).foregroundStyle(UI.shadow)
        }
        .foregroundStyle(UI.ink)
        .padding(.horizontal, 4)
        .frame(height: 28)
        .contentShape(Rectangle())
        .onTapGesture { antics.findInTrash() }
    }

    private func open(_ id: UUID) {
        guard let f = disk.file(id) else { return }
        desk.open(f.kind.app, file: id)
    }

    private func rename() {
        guard let id = selected, let f = disk.file(id) else { return }
        let ext = f.kind.ext
        dialog = DialogSpec(title: T("Rename"), message: T("New name for {0}:", f.name), icon: f.kind.icon,
                            field: String(f.name.prefix { $0 != "." }), buttons: [T("OK"), T("Cancel")]) { i, raw in
            guard i == 0, let n = Disk.dosName(raw, ext: ext), n != f.name else { return }
            if disk.named(n) != nil {
                DispatchQueue.main.async { dialog = DialogSpec(title: T("Rename"), message: T("There is already a file named {0}.", n)) }
                return
            }
            disk.rename(id, to: n)
        }
    }

    private func confirmEmpty() {
        dialog = DialogSpec(title: T("Empty Trash"), message: files.count == 1 ? T("Delete this file for good?") : T("Delete these {0} files for good?", files.count),
                            icon: PixelArt.trashFull, buttons: [T("Yes"), T("No")]) { i, _ in
            if i == 0 { disk.emptyTrash(); Sound.shared.play(.squash) }
        }
    }
}

// MARK: - Control Panel

struct ControlPanelView: View {
    @EnvironmentObject var prefs: Prefs
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var disk = Disk.shared
    @State private var dialog: DialogSpec?
    @State private var soundCheck = false
    @State private var appIcon = UIApplication.shared.alternateIconName

    /// Home Screen icons (asset catalog AppIcon-<id>; nil = the primary icon). Drawn by Tools/make-icons.py.
    static let appIcons: [(id: String, alt: String?)] = [
        ("Classic", nil), ("Night", "AppIcon-Night"), ("Sunset", "AppIcon-Sunset"),
        ("Floppy", "AppIcon-Floppy"), ("Terminal", "AppIcon-Terminal"), ("Bug", "AppIcon-Bug"),
        ("Snake", "AppIcon-Snake"), ("Pet", "AppIcon-Pet"), ("Beige", "AppIcon-Beige"),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                GroupBox(title: T("Wallpaper")) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Wallpaper.choices, id: \.id) { c in swatch(c.id, c.label) { Wallpaper(name: c.id) } }
                            ForEach(disk.live.filter { $0.kind == .picture }) { f in
                                swatch("pic:\(f.id.uuidString)", String(f.name.prefix { $0 != "." })) { PictureTile(pixels: f.pixels) }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    Text(T("Paint a picture and save it to add it here.")).font(.halcyon()).foregroundStyle(UI.shadow)
                }
                GroupBox(title: T("App Icon")) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 10) {
                        ForEach(Self.appIcons, id: \.id) { icon in iconChoice(icon) }
                    }
                    Text(T("Changes the Halcyon 96 icon on your Home Screen.")).font(.halcyon()).foregroundStyle(UI.shadow)
                }
                GroupBox(title: T("Sound")) {
                    RetroCheckbox(label: T("Play sounds"), on: $prefs.soundOn)
                    RetroCheckbox(label: T("Vibration"), on: $prefs.haptics)
                    Text(T("Startup sound: {0}", startupName)).font(.halcyon()).foregroundStyle(UI.ink)
                    HStack {
                        Button(T("Play It")) { playStartup() }
                            .disabled(!prefs.soundOn)
                        if !prefs.startupTune.isEmpty {
                            Button(T("Use Chime")) { prefs.startupTune = "" }
                        }
                        Button(T("Tune Box")) { desk.open(.tunes) }
                    }
                    .buttonStyle(.retro)
                    Button(T("Sound Check\u{2026}")) { soundCheck = true }
                        .buttonStyle(.retro)
                        .disabled(!prefs.soundOn)
                }
                GroupBox(title: T("Reminders")) {
                    RetroCheckbox(label: T("One reminder a day"), on: Binding(get: { prefs.reminders }, set: { on in
                        if on {
                            Reminders.ask { ok in
                                prefs.reminders = ok
                                if !ok { dialog = DialogSpec(title: T("Reminders"), message: T("Halcyon isn't allowed to send notifications. You can allow them in the iPhone's Settings app.")) }
                            }
                        }
                        else { prefs.reminders = false; Reminders.cancel() }
                    }))
                    Text(T("Only when your pet gets hungry or a letter is waiting. Never at night.")).font(.halcyon()).foregroundStyle(UI.shadow)
                        .fixedSize(horizontal: false, vertical: true)
                }
                GroupBox(title: T("Seasons")) {
                    RetroCheckbox(label: T("Holiday decorations"), on: $prefs.seasonal)
                    Text(T("Bats at Halloween, snow in December, fireworks at New Year, lanterns for Lunar New Year.")).font(.halcyon()).foregroundStyle(UI.shadow)
                        .fixedSize(horizontal: false, vertical: true)
                    birthday
                }
                GroupBox(title: T("System")) {
                    ForEach(Edition.allCases, id: \.self) { e in
                        if e.rawValue <= prefs.editionsOwned {
                            RetroRadio(label: e.fullName, selected: prefs.edition == e.rawValue) { switchEdition(e) }
                        } else {
                            Text(T("{0}: after {1} days of Uptime in a row", e.fullName, e.uptimeNeeded)).font(.halcyon()).foregroundStyle(UI.shadow)
                        }
                    }
                }
                GroupBox(title: T("Screen Saver")) {
                    let savers = IdleWatch.savers
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                        ForEach(0..<(savers.count + 1) / 2, id: \.self) { r in
                            GridRow {
                                radio(savers[r * 2])
                                if r * 2 + 1 < savers.count { radio(savers[r * 2 + 1]) }
                            }
                        }
                    }
                    HStack {
                        Button(T("Wait: {0}", Self.delayName(prefs.saverDelay))) {
                            let d = IdleWatch.delays
                            prefs.saverDelay = d[((d.firstIndex(of: prefs.saverDelay) ?? 0) + 1) % d.count]
                            Sound.shared.play(.click)
                        }
                        .disabled(prefs.saver == "none")
                        Button(T("Preview")) { IdleWatch.shared.show(prefs.saver == "none" ? "pond" : prefs.saver) }
                    }
                    .buttonStyle(.retro)
                }
                GroupBox(title: T("Display")) {
                    RetroCheckbox(label: T("CRT screen"), on: $prefs.crt)
                    Text(T("Scan lines, a soft glow and a rolling band, like a 1996 monitor.")).font(.halcyon()).foregroundStyle(UI.shadow)
                        .fixedSize(horizontal: false, vertical: true)
                }
                GroupBox(title: T("Language")) {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                        GridRow { language("auto", T("Automatic")); language("en", Lang.en.name) }
                        GridRow { language("zh", Lang.zh.name); language("es", Lang.es.name) }
                    }
                }
                GroupBox(title: T("Clock")) {
                    HStack(spacing: 18) {
                        RetroRadio(label: T("12-hour"), selected: !prefs.clock24) { prefs.clock24 = false }
                        RetroRadio(label: T("24-hour"), selected: prefs.clock24) { prefs.clock24 = true }
                    }
                }
                GroupBox(title: T("Desktop")) {
                    RetroCheckbox(label: T("Show Welcome at startup"), on: $prefs.showWelcome)
                    HStack {
                        Button(T("Line Up Icons")) { withAnimation { prefs.iconSlots = [:] } }
                        Button(T("Icon Studio")) { desk.open(.icons) }
                    }
                    .buttonStyle(.retro)
                    HStack {
                        Button(T("Original Icons")) { prefs.customIcons = [:]; Sound.shared.play(.click) }
                            .disabled(prefs.customIcons.isEmpty)
                        Button(T("Restart\u{2026}")) { desk.shutdownAsked = true }
                    }
                    .buttonStyle(.retro)
                }
            }
            .padding(8)
        }
        .dialog($dialog)
        .overlay { if soundCheck { SoundCheckView { soundCheck = false } } }
    }

    private var birthday: some View {
        let parts = prefs.birthday.split(separator: "-").compactMap { Int($0) }
        let m = parts.count == 2 ? parts[0] : 0, d = parts.count == 2 ? parts[1] : 0
        let days = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        func set(_ m: Int, _ d: Int) { prefs.birthday = String(format: "%02d-%02d", m, min(d, days[m - 1])); Sound.shared.play(.click) }
        return VStack(alignment: .leading, spacing: 6) {
            if m == 0 {
                HStack {
                    Text(T("Your birthday: not set")).font(.halcyon()).foregroundStyle(UI.ink)
                    Spacer()
                    Button(T("Set\u{2026}")) { set(1, 1) }.buttonStyle(.retro)
                }
            } else {
                Text(T("Your birthday (your pet will wear a party hat):")).font(.halcyon()).foregroundStyle(UI.ink)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 4) {
                    Button(T("\u{2190}")) { set(m == 1 ? 12 : m - 1, d) }
                    Text(Self.monthName(m)).font(.halcyon(bold: true)).foregroundStyle(UI.ink).frame(width: 52).frame(height: 26).bevel(.sunken, fill: UI.paper)
                    Button(T("\u{2192}")) { set(m % 12 + 1, d) }
                    Spacer(minLength: 6)
                    Button(T("\u{2190}")) { set(m, d == 1 ? days[m - 1] : d - 1) }
                    Text("\(d)").font(.halcyon(bold: true)).foregroundStyle(UI.ink).frame(width: 30).frame(height: 26).bevel(.sunken, fill: UI.paper)
                    Button(T("\u{2192}")) { set(m, d % days[m - 1] + 1) }
                }
                .buttonStyle(.retro)
                Button(T("Clear Birthday")) { prefs.birthday = "" }.buttonStyle(.retro)
            }
        }
    }

    static func monthName(_ m: Int) -> String {
        formatDate(Calendar.current.date(from: DateComponents(year: 2001, month: m, day: 1))!, "MMM")
    }

    private func switchEdition(_ e: Edition) {
        guard prefs.edition != e.rawValue else { return }
        prefs.edition = e.rawValue
        guard e != Edition.current else { return }
        dialog = DialogSpec(title: T("System"), message: T("Restart now to switch to {0}?", e.fullName),
                            icon: PixelArt.floppyDisk, buttons: [T("Restart Now"), T("Later")]) { i, _ in
            if i == 0 { desk.requestPower(.restart) }
        }
    }

    /// Like 1996: a new language needs a restart.
    private func language(_ id: String, _ label: String) -> some View {
        RetroRadio(label: label, selected: prefs.language == id) {
            guard prefs.language != id else { return }
            prefs.language = id
            guard Lang.resolve(id) != Lang.current else { return }
            dialog = DialogSpec(title: T("Language"), message: T("You must restart Halcyon for the new language to take effect. Restart now?"),
                                icon: PixelArt.about, buttons: [T("Restart Now"), T("Later")]) { i, _ in
                if i == 0 { desk.requestPower(.restart) }
            }
        }
    }

    private func iconChoice(_ icon: (id: String, alt: String?)) -> some View {
        let on = appIcon == icon.alt
        return VStack(spacing: 4) {
            Image("IconPreview-\(icon.id)")
                .resizable()
                .interpolation(.none)
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(on ? UI.teal : UI.shadow, lineWidth: on ? 3 : 1))
                .padding(3)
            Text(T(icon.id)).font(.halcyon(bold: on)).foregroundStyle(on ? UI.teal : UI.ink).lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !on, UIApplication.shared.supportsAlternateIcons else { return }
            Sound.shared.play(.click)
            UIApplication.shared.setAlternateIconName(icon.alt) { error in
                if error == nil { appIcon = icon.alt }
            }
        }
    }

    private var startupName: String {
        if let id = UUID(uuidString: prefs.startupTune), let f = disk.file(id), !f.trashed { return f.name }
        return T("Classic chime")
    }

    private func playStartup() {
        if let id = UUID(uuidString: prefs.startupTune), let f = disk.file(id), !f.trashed {
            let t = Tune(bytes: f.pixels)
            Sound.shared.playSamples { Sound.shared.renderTune(t, times: 2, loop: false) }
        } else {
            Sound.shared.play(.chime)
        }
    }

    private func radio(_ s: (id: String, label: String)) -> some View {
        RetroRadio(label: s.label, selected: prefs.saver == s.id) { prefs.saver = s.id }
    }

    static func delayName(_ s: Int) -> String { s < 60 ? T("{0} sec", s) : T("{0} min", s / 60) }

    private func swatch<V: View>(_ id: String, _ label: String, @ViewBuilder preview: () -> V) -> some View {
        let on = prefs.wallpaper == id
        return VStack(spacing: 3) {
            preview()
                .frame(width: 52, height: 38)
                .clipped()
                .overlay(BevelBorder(style: .sunken))
                .padding(UI.px * 2)
                .overlay { if on { Rectangle().stroke(UI.teal, lineWidth: UI.px * 2) } }
            Text(label).font(.halcyon()).foregroundStyle(on ? UI.teal : UI.ink).lineLimit(1)
        }
        .frame(width: 62)
        .contentShape(Rectangle())
        .onTapGesture { prefs.wallpaper = id; Sound.shared.play(.click) }
    }
}

// MARK: - About

struct AboutView: View {
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @State private var taps = 0
    @State private var lastTap = Date.distantPast

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Sprite(rows: PixelArt.kingfisher, pixel: 4)
                    .contentShape(Rectangle())
                    .onTapGesture { kingfisherTapped() }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(T("Halcyon")).font(.halcyon(1.5, bold: true))
                        Text(Edition.current.number).font(.halcyon(1.5, bold: true)).foregroundStyle(UI.orange)
                    }
                    Text(T("Version 3.1 (Build 1031)")).font(.halcyon())
                    Text(Edition.current.tagline).font(.halcyon()).foregroundStyle(UI.teal)
                }
                .foregroundStyle(UI.ink)
                Spacer(minLength: 0)
            }
            VStack(spacing: 0) { UI.shadow.frame(height: UI.px); Color.white.frame(height: UI.px) }
            VStack(alignment: .leading, spacing: 6) {
                line(T("Licensed to:"), "Bruce")
                line(T("Processor:"), "Kingfisher 486DX2-66")
                line(T("Memory:"), "16,384 KB RAM")
                line(T("Drive C:"), "1,207 MB")
                TimelineView(.periodic(from: .now, by: 1)) { tl in
                    line(T("Up time:"), Self.uptime(tl.date.timeIntervalSince(desk.booted)))
                }
                line(T("Days in a row:"), "\(Daily.shared.uptime)")
            }
            Spacer(minLength: 0)
            Text(T("\u{00a9} 1996 Halcyon Systems, Des Moines.\nA made-up company and a made-up OS."))
                .font(.halcyon()).foregroundStyle(UI.shadow).multilineTextAlignment(.center)
        }
        .padding(12)
    }

    /// Wren's secret: five quick taps on the kingfisher find Halcyon Prompt.
    private func kingfisherTapped() {
        let now = Date()
        taps = now.timeIntervalSince(lastTap) < 2 ? taps + 1 : 1
        lastTap = now
        Sound.shared.play(.click, volume: 0.4 + 0.12 * Float(taps))
        Haptics.tap()
        guard taps >= 5 else { return }
        taps = 0
        Awards.earn("prompt")
        if !prefs.secrets.contains("prompt") {
            prefs.secrets.append("prompt")
            Sound.shared.play(.unlock)
            Haptics.success()
            Toasts.shared.show(T("You found a secret: Halcyon Prompt!"), icon: PixelArt.prompt, open: .prompt)
        }
        desk.open(.prompt)
    }

    private func line(_ a: String, _ b: String) -> some View {
        HStack {
            Text(a).font(.halcyon()).foregroundStyle(UI.shadow).frame(width: 96, alignment: .leading)
            Text(b).font(.halcyon(bold: true)).foregroundStyle(UI.ink)
        }
    }

    static func uptime(_ t: TimeInterval) -> String {
        let s = Int(t)
        return String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60)
    }
}

// MARK: - Welcome

struct WelcomeView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @State private var tip = Int.random(in: 0..<Self.tips.count)

    static var tips: [String] { tipsEnglish.map { T($0) } }

    static let tipsEnglish = [
        "Drag a window by its title bar. Windows stack on top of each other, just like paper on a desk.",
        "Drag the striped grip in the corner of Notepad or My Disk to make the window bigger.",
        "Double-tap a title bar to fill the screen. Double-tap again to put it back.",
        "Hold an icon and drag it to tidy up your desktop.",
        "Paint a picture, then pick File > Set as Wallpaper.",
        "Midnight is coming. Squash the Y2K bugs before the clock reaches 12:00.",
        "Defrag puts each file's scattered pieces back together. Fewer moves earn more stars.",
        "Dial-Up plays a phone number. Tap it back to get online at 56k.",
        "Tap the speaker on the taskbar to turn the sound off.",
        "In Byte Snake, a golden floppy is worth 50 points, but only for a few seconds.",
        "Quest Maker lets you build your own adventure. Paint walls, coins, keys and slimes, then press Play.",
        "Write a song in Tune Box, then choose File > Set as Startup Sound. Halcyon will play it every time it starts.",
        "Don't like an icon? Redraw it in Icon Studio and apply it to the desktop.",
        "Leave Halcyon alone for a minute and the kingfishers come out. Pick a screen saver in Control Panel.",
        "The _ button in a title bar tucks the window into the taskbar. Tap its taskbar button to bring it back.",
        "Every game pays bits. Spend them in the Halcyon Store on hardware upgrades, hats and toys.",
        "Shake your iPhone for an earthquake. Tap Arrange Icons to tidy up afterwards.",
        "Pixel Camera turns any photo into pixel art you can edit in Paint.",
        "Dial up with Navigator and explore the web of 1996. Some pages hide secrets.",
        "Beat Wren's 1999 scores in the Hall of Fame and Wren will write to you.",
        "Send your pet to visit a friend: Pixel Pet > Pet > Send on a Visit.",
        "In Paint, tap + to add frames and make a little animation.",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Sprite(rows: PixelArt.kingfisher, pixel: 3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(T("Welcome to")).font(.halcyon(1.2))
                    HStack(spacing: 6) {
                        Text(T("Halcyon")).font(.halcyon(2, bold: true))
                        Text(Edition.current.number).font(.halcyon(2, bold: true)).foregroundStyle(UI.orange)
                    }
                }
                .foregroundStyle(UI.ink)
            }
            // After the first five steps, the day's challenges take their place.
            if Goals.steps.allSatisfy({ prefs.goals.contains($0.id) }) { ChallengesPanel() } else { starter }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Sprite(rows: PixelArt.about, pixel: 1)
                    Text(T("Did you know\u{2026}")).font(.halcyon(bold: true))
                }
                Text(Self.tips[tip]).font(.halcyon()).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .foregroundStyle(UI.ink)
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .bevel(.sunken, fill: Color(hex: 0xFFFBE6))
            HStack {
                RetroCheckbox(label: T("Show at startup"), on: $prefs.showWelcome)
                Spacer()
            }
            HStack(spacing: 8) {
                Button(T("Next Tip")) { tip = (tip + 1) % Self.tips.count; Sound.shared.play(.click) }
                Button(T("Read Me")) { if let f = Disk.shared.named("README.TXT") { desk.open(.notepad, file: f.id) } }
                Spacer()
                Button(T("Close")) { desk.close(win) }.buttonStyle(.retro(bold: true))
            }
            .buttonStyle(.retro)
        }
        .padding(10)
    }

    /// Getting Started: five first steps, each a tap away. Finishing them brings a gift in the mail.
    private var starter: some View {
        let done = Goals.steps.filter { prefs.goals.contains($0.id) }.count
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(T("Getting Started")).font(.halcyon(bold: true))
                Spacer()
                Text("\(done)/\(Goals.steps.count)").font(.halcyon(bold: true)).foregroundStyle(done == Goals.steps.count ? Color(hex: 0x2E7A38) : UI.ink)
            }
            .padding(.bottom, 2)
            ForEach(Goals.steps, id: \.id) { step in
                let ok = prefs.goals.contains(step.id)
                Button { desk.open(step.app) } label: {
                    HStack(spacing: 8) {
                        ZStack {
                            Rectangle().fill(UI.paper)
                            if ok { Sprite(rows: ["......k", ".....kk", "k...kk.", "kk.kk..", ".kkk...", "..k...."], pixel: UI.px * 1.25) }
                        }
                        .frame(width: 18, height: 18)
                        .overlay(BevelBorder(style: .sunken))
                        // Two lines when a long name needs them (Spanish on an iPhone SE).
                        Text(T(step.title)).font(.halcyon()).foregroundStyle(ok ? UI.shadow : UI.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if !ok { Text(T("\u{2192}")).font(.halcyon()) }
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 3)
                    .frame(minHeight: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MenuRowStyle())
            }
            Text(done == Goals.steps.count ? T("All done! Your gift is in Halcyon Mail.") : T("Finish all five for a gift in the mail."))
                .font(.halcyon()).foregroundStyle(UI.shadow)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .foregroundStyle(UI.ink)
        .padding(8)
        .bevel(.sunken, fill: UI.paper)
    }
}

/// Every sound in Halcyon, one tap each. Handy for checking they all sound right.
struct SoundCheckView: View {
    let close: () -> Void

    static let sounds: [(String, Sound.Effect)] = [
        ("Startup chime", .chime), ("BIOS beep", .post), ("Shut down", .shutdown), ("Click", .click), ("Window opens", .open),
        ("Window closes", .close), ("Minimize", .minimize), ("Message box", .ding), ("Error", .error), ("Hard disk", .seek),
        ("Puzzle solved", .solved), ("Bug squashed", .squash), ("Hit", .hit), ("Life lost", .lifeLost), ("Patch", .patch),
        ("Fanfare", .fanfare), ("Firework", .firework), ("Busy signal", .busy), ("Modem", .handshake), ("Connected", .connect),
        ("Coin", .coin), ("Pick up", .pickup), ("Door", .door), ("Push", .push), ("Splash", .splash), ("Step", .step),
        ("Ouch", .ouch), ("New letter", .mail), ("Dial-in", .dialIn), ("Lock opens", .unlock), ("Hiccup", .hiccup), ("Bit caught", .bit),
        ("Earthquake", .rumble), ("Pinball bumper", .pop),
    ]

    var body: some View {
        ZStack {
            Dither(color: .black.opacity(0.35)).contentShape(Rectangle()).onTapGesture { close() }
            VStack(spacing: 0) {
                HStack {
                    Text(T("Sound Check")).font(.halcyon(bold: true)).foregroundStyle(.white)
                    Spacer()
                }
                .padding(.horizontal, 6).frame(height: 24).background(UI.teal)
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Self.sounds.indices, id: \.self) { i in
                            HStack {
                                Text(T(Self.sounds[i].0)).font(.halcyon()).foregroundStyle(UI.ink)
                                Spacer()
                                Button(T("Play It")) { Sound.shared.play(Self.sounds[i].1) }.buttonStyle(.retro)
                            }
                        }
                    }
                    .padding(8)
                }
                .frame(height: 300)
                .bevel(.sunken, fill: UI.paper)
                .padding(8)
                Button(T("Close")) { close() }.buttonStyle(.retro(bold: true, minWidth: 70)).padding(.bottom, 8)
            }
            .padding(UI.px * 3)
            .frame(width: 270)
            .bevel(.raised)
        }
    }
}
