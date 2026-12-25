import SwiftUI

/// Halcyon Mail: the inbox, and one letter at a time with its attachments.
struct MailView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var box = MailBox.shared
    @ObservedObject private var daily = Daily.shared
    @State private var reading: String?
    @State private var dialog: DialogSpec?

    var body: some View {
        MenuHost(menus: menus) {
            Group {
                if let id = reading, let item = box.item(id), let letter = Letters.find(id) {
                    LetterView(item: item, letter: letter, back: { reading = nil }, ask: { dialog = $0 })
                } else {
                    inbox
                }
            }
            .padding(4)
        }
        .dialog($dialog)
    }

    private var menus: [MenuSpec] {
        [
            MenuSpec(title: T("File"), items: [
                MenuItem(title: T("Check Mail")) { checkMail() },
                MenuItem(title: T("Inbox"), enabled: reading != nil) { reading = nil },
                .divider,
                MenuItem(title: T("Close")) { desk.requestClose(win) },
            ]),
            MenuSpec(title: T("Help"), items: [
                MenuItem(title: T("About Mail")) {
                    dialog = DialogSpec(title: T("Halcyon Mail"), message: T("A new letter arrives every day you turn on Halcyon. Some letters have gifts: pictures, songs, levels and hats for your pet.\n\nUptime counts the days in a row. Keep it going for free system updates."), icon: PixelArt.mail)
                },
            ]),
        ]
    }

    private var inbox: some View {
        VStack(spacing: 6) {
            // On a narrow screen the count matters more than the word "Inbox".
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    Sprite(rows: PixelArt.mail, pixel: 1)
                    Text(T("Inbox")).font(.halcyon(bold: true))
                    Spacer(minLength: 6)
                    Text(inboxCount).font(.halcyon())
                }
                HStack(spacing: 6) {
                    Sprite(rows: PixelArt.mail, pixel: 1)
                    Spacer(minLength: 0)
                    Text(inboxCount).font(.halcyon()).lineLimit(1)
                }
            }
            .foregroundStyle(UI.ink)
            .padding(.horizontal, 6)
            .frame(height: 24)
            .bevel(.thinSunken)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(box.items) { item in
                        if let l = Letters.find(item.id) { row(item, l) }
                    }
                    if box.items.isEmpty {
                        Text(T("No mail yet.")).font(.halcyon()).foregroundStyle(UI.shadow).padding(20)
                    }
                }
                .padding(3)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .bevel(.sunken, fill: UI.paper)

            HStack(spacing: 8) {
                Sprite(rows: PixelArt.uptime, pixel: 1)
                VStack(alignment: .leading, spacing: 1) {
                    Text(T("Uptime: {0}", dayCount(daily.uptime))).font(.halcyon(bold: true))
                    Text(nextUpdateText).font(.halcyon()).foregroundStyle(UI.shadow)
                }
                Spacer(minLength: 0)
                Button(T("Check Mail")) { checkMail() }.buttonStyle(.retro)
            }
            .foregroundStyle(UI.ink)
            .padding(6)
            .bevel(.thinSunken)
        }
    }

    private var inboxCount: String {
        let n = box.items.count
        if n == 1 { return box.unread == 0 ? T("1 letter") : T("1 letter, 1 new") }
        return box.unread == 0 ? T("{0} letters", n) : T("{0} letters, {1} new", n, box.unread)
    }

    private var nextUpdateText: String {
        if let e = Edition.allCases.first(where: { $0.rawValue > prefs.editionsOwned }) {
            let left = e.uptimeNeeded - daily.uptime
            if left == 1 { return T("1 more day for {0}", e.fullName) }
            if left > 0 { return T("{0} more days for {1}", left, e.fullName) }
        }
        return T("Best: {0}", dayCount(daily.best))
    }

    private func row(_ item: MailItem, _ l: Letter) -> some View {
        let unread = !item.read
        let clip = !l.gifts.isEmpty && item.taken.count < l.gifts.count && (l.code == nil || item.unlocked)
        return Button {
            box.markRead(item.id)
            reading = item.id
            Sound.shared.play(.click)
        } label: {
            HStack(spacing: 6) {
                Sprite(rows: unread ? PixelArt.envelope : PixelArt.envelopeOpen, pixel: 1)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(l.sender).font(.halcyon(bold: unread)).lineLimit(1)
                        Spacer(minLength: 4)
                        if l.code != nil && !item.unlocked { Sprite(rows: PixelArt.lock, pixel: 1) }
                        if clip { Sprite(rows: PixelArt.paperclip, pixel: 1) }
                        Text(formatDate(item.date, "MMMd")).font(.halcyon())
                    }
                    Text(l.subject.text).font(.halcyon(bold: unread)).lineLimit(1)
                        .foregroundStyle(unread ? UI.ink : UI.shadow)
                }
            }
            .foregroundStyle(UI.ink)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuRowStyle())
        .overlay(alignment: .bottom) { Color(hex: 0xE6E6DE).frame(height: 1) }
    }

    /// Dials in for effect. Letters only come once a day, so usually there's nothing new.
    private func checkMail() {
        DayRoutine.run()
        // This dialog is the announcement, so the desktop won't repeat it later.
        let n = DayRoutine.takePending()
        Sound.shared.play(n > 0 ? .mail : .dialIn)
        dialog = DialogSpec(title: T("Halcyon Mail"),
                            message: n == 0 ? T("No new mail. The next letter comes tomorrow.")
                                : n == 1 ? T("You have a new letter.") : T("You have {0} new letters.", n),
                            icon: PixelArt.mail)
    }
}

/// One open letter.
struct LetterView: View {
    let item: MailItem
    let letter: Letter
    let back: () -> Void
    let ask: (DialogSpec) -> Void
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var box = MailBox.shared
    @ObservedObject private var store = PetStore.shared
    @State private var code = ""
    @State private var shake: CGFloat = 0

    private var locked: Bool { letter.code != nil && !item.unlocked }

    var body: some View {
        VStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                field(T("From:"), letter.sender)
                field(T("Date:"), formatDate(item.date, "yyyyMMMd"))
                field(T("Subject:"), letter.subject.text)
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .bevel(.thinSunken)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(locked ? letter.body.text : (letter.secret ?? letter.body).text)
                        .font(.halcyon())
                        .foregroundStyle(UI.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if locked { keypad } else if !letter.gifts.isEmpty { gifts }
                }
                .padding(8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .bevel(.sunken, fill: Color(hex: 0xFFFBE6))

            HStack {
                Button(T("\u{2190} Inbox")) { back() }
                Spacer()
            }
            .buttonStyle(.retro)
        }
    }

    private func field(_ a: String, _ b: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text(a).font(.halcyon()).foregroundStyle(UI.shadow).frame(width: 62, alignment: .leading)
            Text(b).font(.halcyon(bold: true)).foregroundStyle(UI.ink).fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: the code lock

    private var keypad: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Sprite(rows: PixelArt.lock, pixel: 2)
                ForEach(0..<4, id: \.self) { i in
                    Text(i < code.count ? String(Array(code)[i]) : "_")
                        .font(.halcyon(1.6, bold: true))
                        .foregroundStyle(UI.ink)
                        .frame(width: 30, height: 34)
                        .bevel(.sunken, fill: UI.paper)
                }
            }
            .modifier(Shake(amount: shake))
            ForEach(0..<2, id: \.self) { r in
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { c in
                        let d = r == 0 ? c + 1 : (c + 6) % 10
                        Button("\(d)") { press(d) }.buttonStyle(.retro(bold: true, minWidth: 40))
                    }
                }
            }
            Button(T("Clear")) { code = ""; Sound.shared.play(.click) }.buttonStyle(.retro)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private func press(_ d: Int) {
        guard code.count < 4 else { return }
        code.append(String(d))
        Sound.shared.play(.dtmf(Character(String(d))), volume: 0.6)
        guard code.count == 4 else { return }
        if code == letter.code {
            box.unlock(item.id)
            Sound.shared.play(.unlock)
            Events.win("mail")
            Awards.earn("code")
        } else {
            Sound.shared.play(.error)
            Events.ouch()
            withAnimation(.linear(duration: 0.4)) { shake += 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { code = "" }
        }
    }

    // MARK: attachments

    private var gifts: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                Sprite(rows: PixelArt.paperclip, pixel: 1)
                Text(letter.gifts.count == 1 ? T("Attachment") : T("Attachments")).font(.halcyon(bold: true))
            }
            ForEach(letter.gifts.indices, id: \.self) { i in giftRow(i) }
        }
        .foregroundStyle(UI.ink)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bevel(.raised)
    }

    @ViewBuilder
    private func giftRow(_ i: Int) -> some View {
        let taken = item.taken.contains(i)
        let g = letter.gifts[i]
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Sprite(rows: icon(g), pixel: 1)
                Text(label(g)).font(.halcyon())
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 6) {
                switch g {
                case .picture(let name, let make):
                    if taken, let f = savedFile(i, name) {
                        Button(T("Open")) { desk.open(.paint, file: f.id) }
                        Button(T("Use as Wallpaper")) { prefs.wallpaper = "pic:\(f.id.uuidString)"; Sound.shared.play(.click) }
                    } else {
                        Button(T("Save to My Disk")) { save(i, name, .picture, pixels: make()) }
                        Button(T("Use as Wallpaper")) {
                            if let id = save(i, name, .picture, pixels: make()) { prefs.wallpaper = "pic:\(id.uuidString)" }
                        }
                    }
                case .tune(let name, let make):
                    if taken, let f = savedFile(i, name) {
                        Button(T("Open")) { desk.open(.tunes, file: f.id) }
                    } else {
                        Button(T("Save to My Disk")) { save(i, name, .tune, pixels: make().bytes) }
                    }
                case .level(let name, let make):
                    if taken, let f = savedFile(i, name) {
                        Button(T("Open")) { desk.open(.quest, file: f.id) }
                    } else {
                        Button(T("Save to My Disk")) { save(i, name, .level, pixels: make().tiles) }
                    }
                case .hat(let h):
                    if let pet = store.pet {
                        Button(taken ? T("Wear It Again") : T("Give to {0}", pet.design.name)) { giveHat(i, h) }
                    } else {
                        Text(T("Hatch a pet first, then come back.")).font(.halcyon()).foregroundStyle(UI.shadow)
                    }
                case .edition(let e):
                    Button(prefs.editionsOwned >= e.rawValue && prefs.edition == e.rawValue ? T("Installed") : T("Install")) { install(i, e) }
                        .disabled(prefs.editionsOwned >= e.rawValue && prefs.edition == e.rawValue)
                case .snack:
                    if store.pet == nil {
                        Text(T("Hatch a pet first, then come back.")).font(.halcyon()).foregroundStyle(UI.shadow)
                    } else {
                        Button(taken ? T("Eaten!") : T("Give Snack")) { snack(i) }.disabled(taken)
                    }
                case .text(let name, let body):
                    if taken, let f = savedFile(i, name) {
                        Button(T("Open")) { desk.open(.notepad, file: f.id) }
                    } else {
                        Button(T("Save to My Disk")) { saveText(i, name, body.text) }
                    }
                case .bits(let n):
                    Button(taken ? T("Collected") : T("Collect {0} bits", n)) {
                        box.take(item.id, gift: i)
                        Wallet.shared.earn(n)
                        Sound.shared.play(.coin)
                    }
                    .disabled(taken)
                }
            }
            .buttonStyle(.retro)
        }
    }

    private func icon(_ g: Gift) -> [String] {
        switch g {
        case .picture: PixelArt.pictureFile
        case .tune: PixelArt.tuneFile
        case .level: PixelArt.levelFile
        case .hat, .snack: PixelArt.pet
        case .edition: PixelArt.floppyDisk
        case .text: PixelArt.textFile
        case .bits: PixelArt.coin
        }
    }

    private func label(_ g: Gift) -> String {
        switch g {
        case .picture(let n, _): T("Picture: {0}", n)
        case .tune(let n, _): T("Song: {0}", n)
        case .level(let n, _): T("Level: {0}", n)
        case .hat(let h): T("Pet hat: {0}", T(PetArt.hats[h].name))
        case .edition(let e): T("System update: {0}", e.fullName)
        case .snack: T("Halcyon Snack")
        case .text(let n, _): T("Text file: {0}", n)
        case .bits(let n): T("{0} bits", n)
        }
    }

    /// The file this attachment was saved as, if it is still on the disk (not in the Trash).
    private func savedFile(_ i: Int, _ name: String) -> DiskFile? {
        guard let id = item.files[i] else { return Disk.shared.named(name) }   // saved before files were remembered
        guard let f = Disk.shared.file(id), !f.trashed else { return nil }
        return f
    }

    /// Saves an attachment to drive C:. A file with the same name is reused if it's the same, else a new name.
    @discardableResult
    private func save(_ i: Int, _ name: String, _ kind: DiskFile.Kind, pixels: [UInt8]) -> UUID? {
        let disk = Disk.shared
        if let same = disk.named(name), same.kind == kind, same.pixels == pixels {
            box.take(item.id, gift: i, file: same.id)
            return same.id
        }
        let n = disk.named(name) == nil ? name : disk.uniqueName(name)
        let f = DiskFile(name: n, kind: kind, pixels: pixels)
        disk.write(f)
        box.take(item.id, gift: i, file: f.id)
        Sound.shared.play(.seek)
        Toasts.shared.show(T("Saved {0} to My Disk.", n), icon: kind.icon, open: kind.app, file: f.id)
        return f.id
    }

    private func saveText(_ i: Int, _ name: String, _ text: String) {
        let disk = Disk.shared
        let n = disk.named(name) == nil ? name : disk.uniqueName(name)
        let f = DiskFile(name: n, kind: .text, text: text)
        disk.write(f)
        box.take(item.id, gift: i, file: f.id)
        Sound.shared.play(.seek)
        Toasts.shared.show(T("Saved {0} to My Disk.", n), icon: PixelArt.textFile, open: .notepad, file: f.id)
    }

    private func giveHat(_ i: Int, _ h: Int) {
        if !prefs.hats.contains(h) { prefs.hats.append(h) }
        store.wear(hat: h)
        box.take(item.id, gift: i)
        Sound.shared.play(.pickup)
        Haptics.success()
        PetAntics.shared.speak(T("I love it!"))
    }

    private func snack(_ i: Int) {
        store.treat()
        box.take(item.id, gift: i)
        Sound.shared.play(.coin)
        PetAntics.shared.speak(T("Yum!"))
    }

    private func install(_ i: Int, _ e: Edition) {
        prefs.editionsOwned = max(prefs.editionsOwned, e.rawValue)
        prefs.edition = e.rawValue
        box.take(item.id, gift: i)
        Sound.shared.play(.seek)
        ask(DialogSpec(title: T("System Update"), message: T("{0} is installed. Restart now to start using it?", e.fullName),
                       icon: PixelArt.floppyDisk, buttons: [T("Restart Now"), T("Later")]) { b, _ in
            if b == 0 { desk.requestPower(.restart) }
        })
    }
}

/// Shakes side to side while `amount` animates from n to n + 1 (a wrong code).
private struct Shake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: sin(amount * .pi * 6) * 6, y: 0))
    }
}
