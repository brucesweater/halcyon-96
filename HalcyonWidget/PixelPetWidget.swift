import WidgetKit
import SwiftUI
import AppIntents
import CoreText

/// The Pixel Pet on the Home Screen. Its needs keep changing on the widget, and the
/// Feed and Play buttons work without opening Halcyon.
@main
struct HalcyonWidgets: WidgetBundle {
    var body: some Widget { PixelPetWidget() }
}

struct PixelPetWidget: Widget {
    var body: some WidgetConfiguration {
        WidgetSetup.prepare()
        return StaticConfiguration(kind: "PixelPet", provider: PetProvider()) { entry in
            PetWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetRoom(asleep: entry.pet?.asleep == true) }
                .widgetURL(URL(string: "halcyon96://pet"))
        }
        .configurationDisplayName(T("Pixel Pet"))
        .description(T("Your pet on the Home Screen. Feed it and play with it right here."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

struct PetEntry: TimelineEntry {
    let date: Date
    let pet: Pet?
}

struct PetProvider: TimelineProvider {
    func placeholder(in context: Context) -> PetEntry { PetEntry(date: Date(), pet: Pet(design: PetDesign())) }

    func getSnapshot(in context: Context, completion: @escaping (PetEntry) -> Void) {
        WidgetSetup.prepare()
        let pet = aged(PetVault.load(), Date()) ?? (context.isPreview ? Pet(design: PetDesign()) : nil)
        completion(PetEntry(date: Date(), pet: pet))
    }

    /// Half-hourly entries for the next six hours, so the bars go down even while Halcyon is closed.
    func getTimeline(in context: Context, completion: @escaping (Timeline<PetEntry>) -> Void) {
        WidgetSetup.prepare()
        let now = Date()
        let pet = PetVault.load()
        let entries = (0..<12).map { i in
            let t = now.addingTimeInterval(Double(i) * 1800)
            return PetEntry(date: t, pet: aged(pet, t))
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(6 * 3600))))
    }

    private func aged(_ p: Pet?, _ t: Date) -> Pet? {
        guard var p else { return nil }
        Pet.age(&p, to: t, pace: PetVault.pace)
        return p
    }
}

// MARK: - buttons that work right on the Home Screen

struct FeedPetIntent: AppIntent {
    static var title: LocalizedStringResource = "Feed Pet"

    func perform() async throws -> some IntentResult {
        // A Rice Ball, by the same rules as feeding in the pet's room.
        WidgetCare.apply { _ = $0.feed(2) }
        return .result()
    }
}

struct PlayPetIntent: AppIntent {
    static var title: LocalizedStringResource = "Play with Pet"

    func perform() async throws -> some IntentResult {
        WidgetCare.apply { _ = $0.play() }
        return .result()
    }
}

enum WidgetCare {
    /// Ages the shared pet to now, applies the change and saves it with a fresh timestamp
    /// (so Halcyon knows this copy is newer than its own), then moves the daily reminder.
    static func apply(_ change: (inout Pet) -> Void) {
        WidgetSetup.prepare()
        guard var p = PetVault.load() else { return }
        let now = Date()
        // Off visiting a friend: nobody here to feed.
        if let away = PetVault.defaults.object(forKey: "visitUntil") as? Date, away > now { return }
        Pet.age(&p, to: now, pace: PetVault.pace)
        change(&p)
        p.last = now
        PetVault.save(p)
        Reminders.schedule(pet: p, pace: PetVault.pace)
    }
}

// MARK: - looks

enum WidgetSetup {
    private static var fontsReady = false

    /// The language Halcyon last used, and its pixel fonts (shared through the App Group).
    static func prepare() {
        Lang.current = PetVault.language
        guard !fontsReady else { return }
        fontsReady = true
        // Only the small Latin pixel fonts: with the big Chinese pixel font the Home Screen drew
        // every Chinese word as "…", so Chinese falls back to the system font here.
        if let dir = PetVault.fontFolder, let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
            for u in files where u.pathExtension == "ttf" && !u.lastPathComponent.contains("CJK") {
                CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil)
            }
        }
    }

    static func font(_ scale: CGFloat = 1, bold: Bool = false) -> Font {
        let size = 40.0 / 3.0 * scale
        return Font(UIFont(name: bold ? "HalcyonSans-Bold" : "HalcyonSans", size: size) ?? .systemFont(ofSize: size))
    }
}

private let ink = Color(hex: 0x141414)
private let teal = Color(hex: 0x0E6E7A)
private let face = Color(hex: 0xC6C6BE)

/// Striped wall, a wooden floor: a smaller copy of the pet's room.
struct WidgetRoom: View {
    let asleep: Bool

    var body: some View {
        Canvas { ctx, size in
            let floorY = (size.height * 0.72).rounded()
            ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: floorY)), with: .color(Color(hex: asleep ? 0x9FC2BE : 0xD7EEE9)))
            var x: CGFloat = 0
            while x < size.width {
                ctx.fill(Path(CGRect(x: x, y: 0, width: 8, height: floorY)), with: .color(Color(hex: asleep ? 0x93B6B2 : 0xC6E4DE)))
                x += 20
            }
            ctx.fill(Path(CGRect(x: 0, y: floorY, width: size.width, height: size.height - floorY)), with: .color(Color(hex: 0xC89A6A)))
            var y = floorY + 12
            while y < size.height {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 2)), with: .color(Color(hex: 0xA87A4E)))
                y += 14
            }
            ctx.fill(Path(CGRect(x: 0, y: floorY, width: size.width, height: 3)), with: .color(Color(hex: 0x8A5A2B)))
            if asleep { ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x0B1030).opacity(0.35))) }
        }
    }
}

struct PetWidgetView: View {
    let entry: PetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        if let pet = entry.pet, away, family == .systemSmall || family == .systemMedium {
            VStack(spacing: 6) {
                Text("\u{2708}").font(.system(size: 30)).foregroundStyle(ink)
                Text(status(pet)).font(WidgetSetup.font(bold: true)).foregroundStyle(ink).multilineTextAlignment(.center)
            }
            .padding(12)
        } else if let pet = entry.pet {
            switch family {
            case .systemMedium: medium(pet)
            case .accessoryCircular: circular(pet)
            case .accessoryRectangular: rectangular(pet)
            case .accessoryInline: Text(status(pet))
            default: small(pet)
            }
        } else if [.accessoryCircular, .accessoryRectangular, .accessoryInline].contains(family) {
            Text(T("Hatch your egg")).font(WidgetSetup.font())
        } else {
            VStack(spacing: 8) {
                Sprite(rows: PixelArt.egg, pixel: 3)
                Text(T("Open Pixel Pet in Halcyon to hatch your egg.")).font(WidgetSetup.font()).foregroundStyle(ink)
                    .multilineTextAlignment(.center)
            }
            .padding(12)
        }
    }

    private func mood(_ p: Pet) -> PetMood { p.asleep ? .sleep : p.need != nil ? .sad : .happy }

    /// Off visiting a friend's iPhone (sent from Pixel Pet).
    private var away: Bool { (PetVault.defaults.object(forKey: "visitUntil") as? Date).map { $0 > entry.date } ?? false }

    /// One line about how the pet is doing, for the Lock Screen.
    private func status(_ p: Pet) -> String {
        let n = p.design.name
        if away { return T("{0} is visiting a friend", n) }
        if p.asleep { return T("{0} is asleep", n) }
        switch p.need {
        case 0: return T("{0} is hungry", n)
        case 1: return T("{0} is bored", n)
        case 2: return T("{0} is sleepy", n)
        case 3: return T("{0} needs a bath", n)
        default: return T("{0} is happy", n)
        }
    }

    // MARK: Lock Screen

    private func circular(_ p: Pet) -> some View {
        let low = min(p.food, p.fun, p.energy, p.clean)
        return ZStack {
            AccessoryWidgetBackground()
            if away {
                Text("\u{2708}").font(.system(size: 24))
            } else {
                // The ring shows the lowest need: it empties as the pet needs you.
                Gauge(value: low / 100) {
                    EmptyView()
                } currentValueLabel: {
                    PetSprite(design: p.design, mood: mood(p), pixel: 1.7 * p.pixelScale)
                }
                .gaugeStyle(.accessoryCircularCapacity)
            }
        }
    }

    private func rectangular(_ p: Pet) -> some View {
        HStack(spacing: 8) {
            PetSprite(design: p.design, mood: mood(p), pixel: 2.4 * p.pixelScale)
                .opacity(away ? 0.4 : 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(p.design.name).font(WidgetSetup.font(1.1, bold: true)).lineLimit(1)
                Text(status(p)).font(WidgetSetup.font()).lineLimit(2)
                HStack(spacing: 1.5) {
                    ForEach(0..<10, id: \.self) { k in
                        Rectangle().opacity(Double(k) < (p.food / 10).rounded(.up) ? 1 : 0.25)
                    }
                }
                .frame(height: 5)
            }
            Spacer(minLength: 0)
        }
    }

    private func small(_ p: Pet) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(p.design.name).font(WidgetSetup.font(bold: true)).lineLimit(1)
                Spacer(minLength: 2)
                Text(T("Lv {0}", p.level)).font(WidgetSetup.font())
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .padding(.top, 10)
            Spacer(minLength: 0)
            ZStack(alignment: .topTrailing) {
                PetSprite(design: p.design, mood: mood(p), pixel: 3.5 * p.pixelScale)
                bubble(p).offset(x: 22, y: -6)
            }
            Spacer(minLength: 0)
            if p.asleep {
                Text(T("Zzz\u{2026}")).font(WidgetSetup.font(bold: true)).foregroundStyle(.white).padding(.bottom, 12)
            } else {
                Button(intent: FeedPetIntent()) { retro(T("Feed")) }
                    .buttonStyle(.plain)
                    .padding(.bottom, 10)
            }
        }
    }

    private func medium(_ p: Pet) -> some View {
        HStack(spacing: 0) {
            VStack {
                Spacer(minLength: 0)
                ZStack(alignment: .topTrailing) {
                    PetSprite(design: p.design, mood: mood(p), pixel: 4 * p.pixelScale)
                    bubble(p).offset(x: 24, y: -8)
                }
                .padding(.bottom, 14)
            }
            .frame(width: 140)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(p.design.name).font(WidgetSetup.font(1.1, bold: true)).lineLimit(1)
                    Spacer(minLength: 2)
                    Text(T("Lv {0}", p.level)).font(WidgetSetup.font())
                }
                bar(T("Food"), p.food)
                bar(T("Fun"), p.fun)
                bar(T("Energy"), p.energy)
                bar(T("Clean"), p.clean)
                if p.asleep {
                    Text(T("Zzz\u{2026}")).font(WidgetSetup.font(bold: true))
                } else {
                    HStack(spacing: 6) {
                        Button(intent: FeedPetIntent()) { retro(T("Feed")) }.buttonStyle(.plain)
                        Button(intent: PlayPetIntent()) { retro(T("Play")) }.buttonStyle(.plain)
                    }
                    .padding(.top, 2)
                }
            }
            .foregroundStyle(ink)
            .padding(10)
            .background(face.opacity(0.92))
            .overlay(Rectangle().stroke(ink, lineWidth: 1.5))
            .padding(.vertical, 10)
            .padding(.trailing, 10)
        }
    }

    @ViewBuilder
    private func bubble(_ p: Pet) -> some View {
        if !p.asleep, let need = p.need {
            Sprite(rows: PetArt.statIcons[need], pixel: 2)
                .padding(4)
                .background(Color.white)
                .overlay(Rectangle().stroke(ink, lineWidth: 1.5))
        }
    }

    private func bar(_ label: String, _ v: Double) -> some View {
        HStack(spacing: 4) {
            Text(label).font(WidgetSetup.font()).frame(width: 56, alignment: .leading).lineLimit(1)
            HStack(spacing: 1.5) {
                ForEach(0..<10, id: \.self) { k in
                    Rectangle().fill(Double(k) < (v / 10).rounded(.up) ? (v < 30 ? Color(hex: 0xC8402E) : teal) : Color.white)
                }
            }
            .frame(height: 8)
            .padding(1.5)
            .background(Color.white)
            .overlay(Rectangle().stroke(Color(hex: 0x7C7E78), lineWidth: 1))
        }
    }

    private func retro(_ s: String) -> some View {
        Text(s)
            .font(WidgetSetup.font(bold: true))
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(face)
            .overlay(alignment: .topLeading) { Rectangle().fill(.white).frame(height: 1.5) }
            .overlay(alignment: .leading) { Rectangle().fill(.white).frame(width: 1.5) }
            .overlay(alignment: .bottom) { Rectangle().fill(ink).frame(height: 1.5) }
            .overlay(alignment: .trailing) { Rectangle().fill(ink).frame(width: 1.5) }
    }
}
