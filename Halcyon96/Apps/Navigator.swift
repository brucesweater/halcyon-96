import SwiftUI

/// Halcyon Navigator: dial up to Halcyon Net and browse made-up 1996 websites.
/// Pages load from the top down at 28.8k (four times faster with the 56k Modem).
struct NavigatorView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var wallet = Wallet.shared
    @State private var online = false
    @State private var dialing: Date?
    @State private var history: [String] = []
    @State private var index = -1
    @State private var address = ""
    @State private var loadStart = Date()
    /// A page is still coming down the line: the globe spins and the status bar counts until then.
    @State private var loading = false
    @FocusState private var typing: Bool

    private var url: String { history.indices.contains(index) ? history[index] : Web.home }
    private var fast: Bool { wallet.has("modem") }
    private var loadTime: Double { fast ? 0.35 : 1.4 }

    var body: some View {
        MenuHost(menus: menus) {
            Group {
                if online { browser } else { dialer }
            }
            .padding(4)
        }
        .onAppear {
            #if DEBUG
            if let u = Prefs.arg("url") { online = true; go(Web.clean(u)) }
            #endif
        }
    }

    private var menus: [MenuSpec] {
        [
            MenuSpec(title: T("Go"), items: [
                MenuItem(title: T("Back"), enabled: online && index > 0) { back() },
                MenuItem(title: T("Forward"), enabled: online && index < history.count - 1) { forward() },
                MenuItem(title: T("Home"), enabled: online) { go(Web.home) },
                .divider,
                MenuItem(title: T("Hang Up"), enabled: online) { online = false; history = []; index = -1; Sound.shared.play(.close) },
            ]),
            MenuSpec(title: T("Favorites"), items: Web.tour.map { u in
                MenuItem(title: Web.page(u).title.text, enabled: online) { go(u) }
            }),
        ]
    }

    // MARK: getting online

    private var dialer: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            Sprite(rows: PixelArt.globe, pixel: 5)
            Text(T("Halcyon Online")).font(.halcyon(1.6, bold: true)).foregroundStyle(UI.ink)
            TimelineView(.periodic(from: .now, by: 0.25)) { tl in
                let t = dialing.map { tl.date.timeIntervalSince($0) } ?? -1
                VStack(spacing: 4) {
                    ForEach(Array(dialLines(t).enumerated()), id: \.offset) { _, line in
                        Text(line).font(.halcyon()).foregroundStyle(UI.ink)
                    }
                }
                .frame(height: 90, alignment: .top)
                .onChange(of: t >= dialTime) { if t >= dialTime && dialing != nil { connected() } }
            }
            Button(dialing == nil ? T("Connect") : T("Connecting\u{2026}")) { dial() }
                .buttonStyle(.retro(bold: true, minWidth: 120))
                .disabled(dialing != nil)
            Text(fast ? T("Modem: 56,000 bps") : T("Modem: 28,800 bps")).font(.halcyon()).foregroundStyle(UI.shadow)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .bevel(.sunken, fill: Color(hex: 0xF4F2EA))
    }

    private var dialTime: Double { fast ? 1.2 : 3.6 }

    private func dialLines(_ t: Double) -> [String] {
        guard t >= 0 else { return [T("Not connected.")] }
        var out = [T("Dialing 555-0196\u{2026}")]
        if t > dialTime * 0.3 { out.append(T("Handshaking\u{2026}")) }
        if t > dialTime * 0.6 { out.append(T("Checking your password\u{2026}")) }
        if t > dialTime * 0.9 { out.append(fast ? T("Connected at 56,000 bps!") : T("Connected at 28,800 bps!")) }
        return out
    }

    private func dial() {
        dialing = Date()
        Sound.shared.play(fast ? .dialIn : .handshake)
    }

    private func connected() {
        dialing = nil
        online = true
        Sound.shared.play(.connect)
        go(Web.home)
    }

    // MARK: browsing

    private var browser: some View {
        VStack(spacing: 4) {
            HStack(spacing: 3) {
                Button(T("\u{25c0}")) { back() }.disabled(index <= 0)
                Button(T("\u{25b6}")) { forward() }.disabled(index >= history.count - 1)
                Button(T("Home")) { go(Web.home) }
                Button(T("Reload")) { go(url, keepHistory: true) }
                Spacer(minLength: 2)
                TimelineView(.animation(minimumInterval: 0.2, paused: !loading)) { tl in
                    let spinning = loading && tl.date.timeIntervalSince(loadStart) < loadTime
                    Sprite(rows: PixelArt.globe, pixel: 1.5)
                        .rotation3DEffect(.degrees(spinning ? Double(Int(tl.date.timeIntervalSinceReferenceDate * 10) % 12) * 30 : 0), axis: (x: 0, y: 1, z: 0))
                }
                .frame(width: 26, height: 26)
            }
            .buttonStyle(.retro)
            HStack(spacing: 4) {
                Text(T("Address")).font(.halcyon()).foregroundStyle(UI.ink)
                TextField("", text: $address)
                    .font(.halcyon())
                    .foregroundStyle(UI.ink)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .focused($typing)
                    .onSubmit { go(Web.clean(address)) }
                    .padding(.horizontal, 5)
                    .frame(height: 26)
                    .bevel(.sunken, fill: UI.paper)
                Button(T("Go")) { typing = false; go(Web.clean(address)) }.buttonStyle(.retro)
            }
            let page = Web.page(url)
            ScrollView {
                WebPageView(url: url, page: page) { go($0) }
                    .id(url + "\(loadStart.timeIntervalSince1970)")
            }
            .background(page.background)
            .overlay {
                // The page arrives from the top down, like it did over a phone line.
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !loading)) { tl in
                    let k = loading ? min(1, tl.date.timeIntervalSince(loadStart) / loadTime) : 1
                    GeometryReader { g in
                        if k < 1 {
                            page.background
                                .frame(height: g.size.height * (1 - k))
                                .offset(y: g.size.height * k)
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .bevel(.sunken, fill: page.background)
            TimelineView(.animation(minimumInterval: 0.1, paused: !loading)) { tl in
                let k = loading ? min(1, tl.date.timeIntervalSince(loadStart) / loadTime) : 1
                HStack {
                    Text(k < 1 ? T("Loading {0}%", Int(k * 100)) : T("Done")).font(.halcyon())
                    Spacer()
                    Text(fast ? "56k" : "28.8k").font(.halcyon())
                }
                .foregroundStyle(UI.ink)
                .padding(.horizontal, 6)
                .frame(height: 22)
                .bevel(.thinSunken)
            }
        }
        // Once the page is in, the clocks above can stop ticking.
        .task(id: loadStart) {
            try? await Task.sleep(for: .seconds(loadTime))
            if !Task.isCancelled { loading = false }
        }
    }

    private func go(_ u: String, keepHistory: Bool = false) {
        let target = u.isEmpty ? Web.home : u
        if !keepHistory {
            history = Array(history.prefix(index + 1)) + [target]
            index = history.count - 1
        }
        address = target
        loadStart = Date()
        loading = true
        typing = false
        Web.visit(target)
        Sound.shared.play(.seek, volume: 0.5)
    }

    private func back() {
        guard index > 0 else { return }
        index -= 1
        go(history[index], keepHistory: true)
    }

    private func forward() {
        guard index < history.count - 1 else { return }
        index += 1
        go(history[index], keepHistory: true)
    }
}

extension Web {
    private static let d = UserDefaults.standard

    static func visit(_ url: String) {
        // A mistyped address isn't a page: remembering it would only fill the settings with junk.
        guard page(url).found else { return }
        var seen = Set(d.stringArray(forKey: "webVisited") ?? [])
        seen.insert(url)
        d.set(Array(seen), forKey: "webVisited")
        d.set(d.integer(forKey: "hits.\(url)") + 1, forKey: "hits.\(url)")
        if tour.allSatisfy({ seen.contains($0) }) { Awards.earn("surfer") }
    }

    static func visited(_ url: String) -> Bool { (d.stringArray(forKey: "webVisited") ?? []).contains(url) }
    static func hits(_ url: String) -> Int { d.integer(forKey: "hits.\(url)") }

    /// Guestbook entries left in 1999, then everyone who signed since.
    static func guestbook(_ id: String) -> [(name: String, text: String, date: String)] {
        let old: [(String, L)]
        switch id {
        case "wren":
            old = [("JUN", L("first!!!", "沙发！！！", "¡¡¡primero!!!")),
                   ("GRY", L("Love the kingfisher. - Gary", "很喜欢这只翠鸟。——加里", "Me encanta el martín pescador. - Gary")),
                   ("MOM", L("Bedtime, Wren.", "该睡觉了，小雀。", "A dormir, Wren."))]
        default:
            old = [("WRN", L("my hamster floppy says hi!! he is not a pixel pet but he is very cute", "我的仓鼠软软向大家问好！！他不是像素宠物，但他超可爱", "¡¡mi hámster disquete os saluda!! no es una mascota píxel pero es muy mono")),
                   ("JUN", L("Wren made me sign this.", "是小雀让我签的。", "Wren me obligó a firmar.")),
                   ("GRY", L("Nice site! - Gary, Halcyon art department", "网站很棒！——加里，Halcyon 美术部", "¡Bonita web! - Gary, departamento de arte de Halcyon"))]
        }
        let mine = (d.array(forKey: "guestbook.\(id)") as? [[String]] ?? []).compactMap { $0.count == 3 ? ($0[0], $0[1], $0[2]) : nil }
        return old.map { ($0.0, $0.1.text, "1999") } + mine
    }

    static func sign(_ id: String, name: String, text: String) {
        var list = d.array(forKey: "guestbook.\(id)") as? [[String]] ?? []
        list.append([name, text, formatDate(Daily.now(), "yyyyMMd")])
        d.set(Array(list.suffix(30)), forKey: "guestbook.\(id)")
        Awards.earn("guestbook")
    }
}

/// Draws one web page.
struct WebPageView: View {
    let url: String
    let page: WebPage
    let open: (String) -> Void
    @State private var query = ""
    @State private var results: [(L, String)]?
    @State private var gbName = HallOfFame.initials
    @State private var gbText = ""
    @State private var signed = 0
    @State private var download: (item: WebArt.Download, start: Date)?
    @State private var saved: Set<String> = []

    private var dark: Bool { page.dark }
    private var linkColor: Color { dark ? page.accent : Color(hex: 0x1E3AB8) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(page.blocks.indices, id: \.self) { i in block(page.blocks[i]) }
        }
        .foregroundStyle(page.ink)
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(page.background)
    }

    @ViewBuilder
    private func block(_ b: WebBlock) -> some View {
        switch b {
        case .title(let l):
            Text(l.text).font(.halcyon(1.5, bold: true)).foregroundStyle(page.accent)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)
        case .heading(let l):
            VStack(alignment: .leading, spacing: 2) {
                Text(l.text).font(.halcyon(1.15, bold: true))
                Rectangle().fill(page.accent).frame(height: UI.px)
            }
        case .text(let l):
            Text(l.text).font(.halcyon()).fixedSize(horizontal: false, vertical: true)
        case .link(let l, let u):
            linkText(l.text, u)
        case .sprite(let rows, let p):
            Sprite(rows: rows, pixel: p).frame(maxWidth: .infinity)
        case .picture(let px):
            PicCanvas(pixels: px, cell: 4).frame(width: 192, height: 192)
                .overlay(Rectangle().stroke(page.ink, lineWidth: UI.px))
                .frame(maxWidth: .infinity)
        case .marquee(let l):
            Marquee(text: l.text, color: page.accent)
        case .counter(let id, let base):
            HStack(spacing: 4) {
                Text(T("You are visitor number")).font(.halcyon())
                HStack(spacing: 1) {
                    ForEach(Array(String(format: "%06d", base + Web.hits(url)).enumerated()), id: \.offset) { _, ch in
                        Text(String(ch)).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0x7CF08A))
                            .frame(width: 13, height: 20).background(Color.black)
                    }
                }
                .id(id)
            }
            .frame(maxWidth: .infinity)
        case .rule:
            VStack(spacing: 0) { UI.shadow.frame(height: UI.px); Color.white.frame(height: UI.px) }
        case .construction:
            TimelineView(.periodic(from: .now, by: 0.5)) { tl in
                VStack(spacing: 4) {
                    Sprite(rows: PixelArt.construction, pixel: 2.5)
                    Text(T("UNDER CONSTRUCTION")).font(.halcyon(bold: true))
                        .foregroundStyle(Int(tl.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? Color(hex: 0xE8822C) : page.ink)
                }
                .frame(maxWidth: .infinity)
            }
        case .guestbook(let id):
            guestbook(id)
        case .downloads:
            downloads
        case .search:
            searchBox
        case .news:
            news
        case .petOfDay:
            petOfDay
        case .myPet:
            myPet
        case .scores(let game):
            VStack(spacing: 3) {
                ForEach(Array(HallOfFame.table(game, .medium).enumerated()), id: \.offset) { i, e in
                    HStack {
                        Text("\(i + 1).").frame(width: 24, alignment: .leading)
                        Text(e.name).frame(width: 50, alignment: .leading)
                        Spacer()
                        Text(HallOfFame.format(game, e.score))
                    }
                    .font(.halcyon(bold: e.mine))
                }
            }
            .padding(8)
            .overlay(Rectangle().stroke(page.accent, lineWidth: UI.px))
        case .y2k:
            y2kClock
        case .hidden(let u):
            Text(".").font(.halcyon(bold: true)).foregroundStyle(page.background.opacity(0.92))
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
                .frame(maxWidth: .infinity, alignment: .trailing)
                .onTapGesture { open(u); Awards.earn("secret-page") }
        case .webring(let me):
            let i = Web.ring.firstIndex(of: me) ?? 0
            HStack(spacing: 8) {
                linkText(T("\u{00ab} Prev"), Web.ring[(i + Web.ring.count - 1) % Web.ring.count])
                Text(T("Halcyon Ring")).font(.halcyon(bold: true))
                linkText(T("Next \u{00bb}"), Web.ring[(i + 1) % Web.ring.count])
            }
            .frame(maxWidth: .infinity)
            .padding(6)
            .overlay(Rectangle().stroke(page.ink.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
        case .gift(let name):
            let have = saved.contains(name) || Disk.shared.named(name) != nil
            Button(have ? T("Saved to My Disk") : T("Save {0} to My Disk", name)) {
                guard !have else { return }
                Disk.shared.write(DiskFile(name: name, kind: .picture, pixels: WebArt.wrenRoom()))
                saved.insert(name)
                Sound.shared.play(.seek)
                Awards.earn("secret-page")
                Toasts.shared.show(T("Saved {0} to My Disk.", name), icon: PixelArt.pictureFile, open: .paint)
            }
            .buttonStyle(.retro(bold: true))
            .frame(maxWidth: .infinity)
        case .faq(let items):
            VStack(alignment: .leading, spacing: 10) {
                ForEach(items.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(T("Q: {0}", items[i].0.text)).font(.halcyon(bold: true)).foregroundStyle(page.accent)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(items[i].1.text).font(.halcyon()).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func linkText(_ s: String, _ u: String) -> some View {
        Text(s).font(.halcyon()).underline()
            .foregroundStyle(Web.visited(u) ? (dark ? page.accent.opacity(0.7) : Color(hex: 0x7A4AA8)) : linkColor)
            .fixedSize(horizontal: false, vertical: true)
            .contentShape(Rectangle())
            .onTapGesture { open(u) }
    }

    // MARK: pieces of pages

    private var news: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(formatDate(Daily.now(), "yyyyMMMMdEEEE")).font(.halcyon()).foregroundStyle(page.ink.opacity(0.7))
            ForEach(Array(Web.todaysHeadlines().enumerated()), id: \.offset) { i, h in
                HStack(alignment: .top, spacing: 6) {
                    Text(i == 0 ? T("TOP STORY") : "\u{2022}").font(.halcyon(bold: true)).foregroundStyle(page.accent)
                    Text(h.text).font(.halcyon(i == 0 ? 1.2 : 1, bold: true)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var searchBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                TextField("", text: $query)
                    .font(.halcyon())
                    .foregroundStyle(UI.ink)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit { results = Web.search(query) }
                    .padding(.horizontal, 5).frame(height: 26)
                    .bevel(.sunken, fill: UI.paper)
                Button(T("Search")) { results = Web.search(query); Sound.shared.play(.click) }.buttonStyle(.retro(bold: true))
            }
            if let r = results {
                if r.isEmpty {
                    Text(T("No pages found for \"{0}\". Try PET, GAMES, WREN or HELP.", query)).font(.halcyon())
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(r.count == 1 ? T("1 page found:") : T("{0} pages found:", r.count)).font(.halcyon(bold: true))
                    ForEach(r.indices, id: \.self) { i in linkText(r[i].0.text, r[i].1) }
                }
            }
        }
    }

    private var petOfDay: some View {
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: Daily.shared.today) &* 613)
        let names = ["Biscuit", "Pixel", "Noodle", "Waffles", "Sprout", "Mango", "Bubbles", "Turbo", "Peanut", "Comet"]
        let owners = ["Kevin, Ohio", "Maria, Madrid", "Lin, Chengdu", "Sam, Toronto", "Aisha, London", "Tomás, Lima", "Mei, Taipei", "Jake, Iowa"]
        let d = PetDesign(body: Int.random(in: 0..<PetArt.bodies.count, using: &rng), color: Int.random(in: 0..<PetArt.colors.count, using: &rng),
                          eyes: Int.random(in: 0..<PetArt.eyes.count, using: &rng), hat: Int.random(in: 0..<PetArt.Hat.builtIn, using: &rng),
                          pattern: Int.random(in: 0..<PetArt.patterns.count, using: &rng), blush: Bool.random(using: &rng),
                          name: names[Int.random(in: 0..<names.count, using: &rng)])
        let owner = owners[Int.random(in: 0..<owners.count, using: &rng)]
        return HStack(spacing: 12) {
            PetSprite(design: d, mood: .happy, pixel: 4)
            VStack(alignment: .leading, spacing: 4) {
                Text(d.name).font(.halcyon(1.3, bold: true))
                Text(T("Owner: {0}", owner)).font(.halcyon())
                Text(T("Favourite food: {0}", T(PetArt.foods[Int(d.color) % PetArt.foods.count].name))).font(.halcyon())
            }
        }
    }

    @ViewBuilder
    private var myPet: some View {
        if let p = PetStore.shared.pet {
            HStack(spacing: 12) {
                PetSprite(design: p.design, mood: .happy, pixel: 3)
                VStack(alignment: .leading, spacing: 3) {
                    Text(T("{0} is a member!", p.design.name)).font(.halcyon(bold: true))
                    Text(T("Level {0} \u{00b7} {1}", p.level, p.stage)).font(.halcyon())
                    Text(T("Member since {0}", formatDate(p.born, "yyyyMMMd"))).font(.halcyon())
                }
            }
        } else {
            Text(T("Hatch a pet in Pixel Pet and it can join the club!")).font(.halcyon())
        }
    }

    private func guestbook(_ id: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(Web.guestbook(id).enumerated()), id: \.offset) { _, e in
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(e.name) \u{00b7} \(e.date)").font(.halcyon(bold: true)).foregroundStyle(page.accent)
                    Text(e.text).font(.halcyon()).fixedSize(horizontal: false, vertical: true)
                }
            }
            .id(signed)
            VStack(alignment: .leading, spacing: 4) {
                Text(T("Sign the guestbook:")).font(.halcyon(bold: true))
                HStack(spacing: 4) {
                    TextField("", text: $gbName)
                        .font(.halcyon()).foregroundStyle(UI.ink)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .padding(.horizontal, 4).frame(width: 64, height: 26)
                        .bevel(.sunken, fill: UI.paper)
                        .onChange(of: gbName) { if gbName.count > 8 { gbName = String(gbName.prefix(8)) } }
                    TextField("", text: $gbText)
                        .font(.halcyon()).foregroundStyle(UI.ink)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 4).frame(height: 26)
                        .bevel(.sunken, fill: UI.paper)
                        .onChange(of: gbText) { if gbText.count > 80 { gbText = String(gbText.prefix(80)) } }
                }
                Button(T("Sign")) {
                    let msg = gbText.trimmingCharacters(in: .whitespaces)
                    guard !msg.isEmpty else { return }
                    Web.sign(id, name: gbName.isEmpty ? "???" : gbName.uppercased(), text: msg)
                    gbText = ""
                    signed += 1
                    Sound.shared.play(.ding)
                }
                .buttonStyle(.retro(bold: true))
            }
        }
    }

    private var downloads: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(WebArt.downloads.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: 8) {
                    Sprite(rows: item.name.hasSuffix(".PIC") ? PixelArt.pictureFile : item.name.hasSuffix(".TUN") ? PixelArt.tuneFile : PixelArt.textFile, pixel: 1.5)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(item.name)  \(item.kb) KB").font(.halcyon(bold: true))
                        Text(item.label.text).font(.halcyon()).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 4)
                    Button(Disk.shared.named(item.name) != nil || saved.contains(item.name) ? T("Again") : T("Download")) {
                        guard download == nil else { return }
                        download = (item, Date())
                        Sound.shared.play(.dialIn, volume: 0.5)
                    }
                    .buttonStyle(.retro)
                }
            }
            if let dl = download {
                TimelineView(.periodic(from: .now, by: 0.1)) { tl in
                    let total = Wallet.shared.has("modem") ? 1.5 : 6.0
                    let k = min(1, tl.date.timeIntervalSince(dl.start) / total)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(T("Downloading {0}\u{2026}", dl.item.name)).font(.halcyon(bold: true))
                        GeometryReader { g in
                            HStack(spacing: 2) {
                                ForEach(0..<Int(k * 20), id: \.self) { _ in Rectangle().fill(UI.teal).frame(width: (g.size.width - 40) / 20) }
                            }
                        }
                        .frame(height: 14)
                        .padding(2)
                        .bevel(.sunken, fill: UI.paper)
                        Text(T("Time left: {0} sec", Int(ceil(total * (1 - k))))).font(.halcyon())
                    }
                    .padding(8)
                    .foregroundStyle(UI.ink)
                    .bevel(.raised)
                    .onChange(of: k >= 1) { if k >= 1 { finishDownload(dl.item) } }
                }
            }
        }
    }

    private func finishDownload(_ item: WebArt.Download) {
        download = nil
        var f = item.make()
        let disk = Disk.shared
        if let old = disk.named(f.name), old.kind == f.kind, old.text == f.text, old.pixels == f.pixels, old.frames == f.frames {
            // The same download again: keep the one already there.
            f.id = old.id
        } else if disk.named(f.name) != nil {
            // A file with that name exists and may be the user's own work: never write over it.
            f.name = disk.uniqueName(f.name)
        }
        disk.write(f)
        saved.insert(item.name)
        Sound.shared.play(.connect)
        Awards.earn("download")
        Toasts.shared.show(T("Saved {0} to My Disk.", f.name), icon: f.kind.icon, open: f.kind.app, file: f.id)
    }

    private var y2kClock: some View {
        let (big, small) = Season2.clockText
        return VStack(spacing: 4) {
            Text(big).font(.halcyon(2, bold: true)).foregroundStyle(Color(hex: 0xC8402E))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Color.black)
                .overlay(Rectangle().stroke(Color(hex: 0x6E706C), lineWidth: 3))
            Text(small).font(.halcyon(bold: true)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Text that scrolls across, right to left, forever.
struct Marquee: View {
    let text: String
    let color: Color

    var body: some View {
        // The whole text passes before it starts again.
        let textWidth = UI.textWidth(text, bold: true)
        TimelineView(.animation(minimumInterval: 1 / 30)) { tl in
            GeometryReader { g in
                let w = textWidth + g.size.width
                let x = g.size.width - CGFloat((tl.date.timeIntervalSinceReferenceDate * 50).truncatingRemainder(dividingBy: Double(w)))
                Text(text).font(.halcyon(bold: true)).foregroundStyle(color).fixedSize().offset(x: x, y: 3)
            }
        }
        .frame(height: 22)
        .clipped()
    }
}
