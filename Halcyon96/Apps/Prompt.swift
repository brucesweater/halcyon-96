import SwiftUI

/// Halcyon Prompt: a hidden command line. Found by tapping the kingfisher in About five times.
struct PromptView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @State private var lines: [String] = []
    @State private var input = ""
    @State private var color = 0
    @FocusState private var focused: Bool

    private static let colors: [Color] = [Color(hex: 0xC6C6BE), Color(hex: 0x7CE07C), Color(hex: 0xF2B84A), Color(hex: 0x9CC2F2)]

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(lines.indices, id: \.self) { i in
                            Text(lines[i].isEmpty ? " " : lines[i]).font(.halcyon()).fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(spacing: 4) {
                            Text("C:\\>").font(.halcyon())
                            TextField("", text: $input)
                                .font(.halcyon())
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .submitLabel(.go)
                                .focused($focused)
                                .onSubmit { run() }
                                .tint(Self.colors[color])
                        }
                        .id("input")
                    }
                    .foregroundStyle(Self.colors[color])
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }
                .onChange(of: lines.count) { withAnimation { proxy.scrollTo("input", anchor: .bottom) } }
            }
            .background(Color.black)
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
        }
        .bevel(.sunken, fill: .black)
        .padding(4)
        .onAppear {
            lines = [Edition.current.fullName + " " + T("[Version 3.1.1031]"), T("(C) 1996 Halcyon Systems."), "", T("Type HELP to see what I can do."), ""]
            focused = true
        }
    }

    private func print(_ s: String) { lines.append(contentsOf: s.components(separatedBy: "\n")) }

    private func run() {
        let raw = input.trimmingCharacters(in: .whitespaces)
        input = ""
        lines.append("C:\\>" + raw)
        // Submitting drops the keyboard focus; take it back for the next command.
        defer { DispatchQueue.main.async { focused = true } }
        guard !raw.isEmpty else { return }
        let parts = raw.split(separator: " ", maxSplits: 1).map(String.init)
        let cmd = parts[0].uppercased(), arg = parts.count > 1 ? parts[1] : ""
        Sound.shared.play(.click, volume: 0.5)
        switch cmd {
        case "HELP", "?":
            let help: [(String, String)] = [
                ("DIR", T("list the files on drive C:")), ("TYPE name", T("show a text file")), ("VER", T("which Halcyon this is")),
                ("DATE", T("today's date")), ("TIME", T("the time")), ("UPTIME", T("days in a row")), ("MAIL", T("your letters")),
                ("PET", T("how your pet is doing")), ("FORTUNE", T("a fortune")), ("COLOR", T("change the text colour")),
                ("BEEP", T("make a beep")), ("BITS", T("how many bits you have")), ("ECHO text", T("say something")),
                ("CLS", T("clear the screen")), ("EXIT", T("close this window")),
            ]
            for (c, d) in help { print(c.padding(toLength: 10, withPad: " ", startingAt: 0) + d) }
        case "DIR":
            let files = Disk.shared.live
            for f in files { print(f.name.padding(toLength: 14, withPad: " ", startingAt: 0) + T("{0} KB", max(1, f.bytes / 1024))) }
            print(files.count == 1 ? T("1 file, {0} KB free", Disk.shared.freeKB) : T("{0} files, {1} KB free", files.count, Disk.shared.freeKB))
        case "TYPE":
            let name = arg.uppercased()
            if let f = Disk.shared.named(name) ?? Disk.shared.named(name + ".TXT"), f.kind == .text {
                print(f.text)
            } else {
                print(T("File not found: {0}", arg))
            }
        case "VER": print(Edition.current.fullName + " " + T("[Version 3.1.1031]"))
        case "DATE": print(formatDate(Daily.now(), "yyyyMMMMdEEEE"))
        case "TIME": print(formatDate(Date(), "jms"))
        case "UPTIME": print(T("Uptime: {0} (best {1})", dayCount(Daily.shared.uptime), dayCount(Daily.shared.best)))
        case "MAIL": print(T("{0} letters, {1} new", MailBox.shared.items.count, MailBox.shared.unread))
        case "PET":
            if let p = PetStore.shared.pet {
                func bar(_ v: Double) -> String { String(repeating: "#", count: Int(v / 10)) + String(repeating: ".", count: 10 - Int(v / 10)) }
                print("\(p.design.name)  " + T("Lv {0}", p.level))
                print(T("Food") + "   [" + bar(p.food) + "]")
                print(T("Fun") + "    [" + bar(p.fun) + "]")
                print(T("Energy") + " [" + bar(p.energy) + "]")
                print(T("Clean") + "  [" + bar(p.clean) + "]")
            } else {
                print(T("No pet yet. Open Pixel Pet to hatch one."))
            }
        case "FORTUNE": print(Letters.fortunes.randomElement()!.text)
        case "COLOR", "COLOUR": color = (color + 1) % Self.colors.count
        case "BEEP": Sound.shared.play(.post)
        case "BITS": print(T("{0} bits. Spend them in the Halcyon Store.", Wallet.shared.bits.formatted()))
        case "ECHO":
            // Like DOS: ECHO prints what you type. Once Echo's story is over, Echo answers too.
            print(arg.isEmpty ? T("ECHO is on.") : arg)
            if Season2.done { print("echo: " + EchoChat.reply(arg)) }
        case "QUAKE": print(T("Hold on to something...")); DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { NotificationCenter.default.post(name: Quake.shook, object: nil) }
        case "CLS": lines = []
        case "EXIT": desk.close(win)
        // Things nobody said you could type.
        case "WREN": print(T("TIMECAP.EXE: one letter a day. Be patient."))
        case "FLOPPY": print(T("Zzz... (Floppy is asleep in the disk box.)"))
        case "HELLO", "HI": print(T("Hello! I'm Halcyon. I'm calm."))
        case "1999", "Y2K": print(T("Nothing happened. Jun was right."))
        case "HICCUP": print(T("Uh oh...")); DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { desk.hiccupPays = false; desk.hiccup = true }
        case "KINGFISHER":
            print("   __\n  /o \\_\n  \\__/ ''\n   ||")
        default:
            Sound.shared.play(.error, volume: 0.5)
            print(T("I don't know \"{0}\". Type HELP.", parts[0]))
        }
        print("")
    }
}

/// A rare (and harmless) crash screen that turns into a mini game: catch the runaway bits.
struct HiccupView: View {
    /// False when started with the HICCUP command: just for fun, no bits.
    var pays = true
    let done: () -> Void
    enum Phase { case crash, play, over }
    @State private var phase = Phase.crash
    @State private var start = Date()
    @State private var bits: [Bit] = []
    @State private var caught = 0
    @State private var nextID = 0

    struct Bit: Identifiable {
        let id: Int
        let x: CGFloat
        let born: Double
        let speed: CGFloat
        let one: Bool
    }

    static let length = 20.0, goal = 12
    private let back = Color(hex: 0x3B1F6B)

    var body: some View {
        GeometryReader { geo in
            ZStack {
                back
                switch phase {
                case .crash: crash
                case .play: game(geo.size)
                case .over: over
                }
            }
        }
        .ignoresSafeArea()
        .onAppear { Sound.shared.play(.hiccup); Haptics.buzz() }
    }

    private var crash: some View {
        VStack(spacing: 18) {
            Text(" HALCYON ").font(.halcyon(1.4, bold: true)).foregroundStyle(back).background(Color(hex: 0xC6C6BE))
            Text(T("A fatal hiccup has occurred at 0BAD:F00D.\n\nJust kidding! Nothing is broken. But some bits escaped from memory and they are falling off the screen.\n\nCatch {0} of them before time runs out!", Self.goal))
                .font(.halcyon(1.1)).foregroundStyle(.white).multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(T("Tap anywhere to start _")).font(.halcyon(1.1, bold: true)).foregroundStyle(Color(hex: 0xF2CF4A))
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { start = Date(); phase = .play; Sound.shared.play(.click) }
    }

    private func game(_ size: CGSize) -> some View {
        TimelineView(.animation) { tl in
            let t = tl.date.timeIntervalSince(start)
            let left = max(0, Self.length - t)
            Canvas { ctx, s in
                for b in bits {
                    let y = CGFloat(t - b.born) * b.speed
                    ctx.draw(Text(b.one ? "1" : "0").font(.halcyon(2.2, bold: true)).foregroundStyle(Color(hex: b.one ? 0xF2CF4A : 0x7CE07C)),
                             at: CGPoint(x: b.x, y: y))
                }
                ctx.draw(Text(T("Caught {0}/{1}", caught, Self.goal)).font(.halcyon(1.2, bold: true)).foregroundStyle(.white),
                         at: CGPoint(x: s.width / 2, y: 120))
                let secs = Int(left.rounded(.up))
                ctx.draw(Text(secs == 1 ? T("1 second") : T("{0} seconds", secs)).font(.halcyon()).foregroundStyle(Color(hex: 0xBFB0E0)),
                         at: CGPoint(x: s.width / 2, y: 146))
            }
            .onChange(of: Int(t * 10)) { tick(t, size) }
        }
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { p in tap(p) }
    }

    private var over: some View {
        VStack(spacing: 18) {
            Text(caught >= Self.goal ? T("System recovered!") : T("Close enough. Halcyon recovered anyway."))
                .font(.halcyon(1.4, bold: true)).foregroundStyle(.white).multilineTextAlignment(.center)
            Text(caught == 1 ? T("You caught 1 bit.") : T("You caught {0} bits.", caught)).font(.halcyon(1.1)).foregroundStyle(Color(hex: 0xBFB0E0))
            Text(T("Tap to go back to your desktop.")).font(.halcyon(1.1, bold: true)).foregroundStyle(Color(hex: 0xF2CF4A))
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { done() }
    }

    private func tick(_ t: Double, _ size: CGSize) {
        guard phase == .play else { return }
        if t >= Self.length {
            phase = .over
            if caught >= Self.goal { Sound.shared.play(.fanfare); Events.win("hiccup") } else { Sound.shared.play(.ding) }
            if pays { Events.finish("hiccup", score: caught, won: caught >= Self.goal, difficulty: .medium) }
            return
        }
        bits.removeAll { CGFloat(t - $0.born) * $0.speed > size.height + 30 }
        // More bits, and faster ones, as time goes on.
        let wanted = 3 + Int(t / 4)
        if bits.count < wanted && Int(t * 10) % 3 == 0 {
            nextID += 1
            bits.append(Bit(id: nextID, x: .random(in: 40...(size.width - 40)), born: t,
                            speed: .random(in: 120...190) + CGFloat(t) * 9, one: .random()))
        }
    }

    private func tap(_ p: CGPoint) {
        guard phase == .play else { return }
        let t = Date().timeIntervalSince(start)
        if let i = bits.indices.min(by: { dist(bits[$0], t, p) < dist(bits[$1], t, p) }), dist(bits[i], t, p) < 44 {
            bits.remove(at: i)
            caught += 1
            Sound.shared.play(.bit)
            Haptics.tap()
        }
    }

    private func dist(_ b: Bit, _ t: Double, _ p: CGPoint) -> CGFloat {
        hypot(b.x - p.x, CGFloat(t - b.born) * b.speed - p.y)
    }
}

/// Echo, living in Halcyon Prompt after midnight: it answers with questions, mostly.
enum EchoChat {
    static func reply(_ said: String) -> String {
        let s = said.lowercased()
        if s.isEmpty { return T("are you there?") }
        // Words written with letters must match whole ("hi" is not in "this"); Chinese has no
        // spaces between words, so it is found inside the text.
        let words = Set(s.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        func says(_ keys: [String]) -> Bool { keys.contains { $0.unicodeScalars.allSatisfy { $0.value < 0x2E80 } ? words.contains($0) : s.contains($0) } }
        if says(["hi", "hello", "hey", "你好", "hola"]) { return T("hello! did you sleep well? i did not sleep. i never sleep now.") }
        if s.contains("?") || s.contains("？") || s.contains("¿") { return T("why do you want to know?") }
        if says(["jun", "小君"]) { return T("jun is always right. it is a little annoying.") }
        if says(["wren", "小雀"]) { return T("wren drew the kingfisher. i see it every time the computer starts.") }
        if says(["pet", "pets", "宠物", "mascota"]) { return T("your pet sat on my window again. i think it likes me.") }
        if says(["y2k", "2000", "1999", "midnight", "午夜", "千年虫", "medianoche"]) { return T("nothing happened. i was so scared for nothing.") }
        let answers = [T("why?"), T("what do you mean?"), T("tell me more."), T("is that a question?"), T("i like that."), T("13 is still my favourite number.")]
        return answers[s.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % answers.count]
    }
}
