import SwiftUI
import WidgetKit

/// A pet that lives in Halcyon 96. Its needs drift slowly in real time, even while the
/// app is closed, but it never gets sick or goes away: Halcyon is the calm OS.
struct Pet: Codable {
    var design: PetDesign
    var born = Date()
    var food = 80.0, fun = 80.0, energy = 90.0, clean = 90.0
    var xp = 0
    var asleep = false
    var last = Date()

    var level: Int { 1 + xp / 40 }
    var stage: String { level >= 6 ? T("Grown-up") : level >= 3 ? T("Kid") : T("Baby") }
    var pixelScale: CGFloat { level >= 6 ? 1.15 : level >= 3 ? 1.0 : 0.85 }
    var days: Int { max(0, Calendar.current.dateComponents([.day], from: born, to: Date()).day ?? 0) }

    /// Lets time pass: needs drift per hour, sleep restores energy. Paced so that one or
    /// two visits a day keep a pet happy on Medium (food lasts about a day and a half).
    /// Care level: needs drop at half speed on Easy, 1.6× on Hard.
    static func age(_ p: inout Pet, to now: Date, pace: Double) {
        let h = max(0, now.timeIntervalSince(p.last) / 3600)
        guard h > 0.001 else { return }
        if p.asleep {
            p.energy += 25 * h
            p.food -= 1.2 * h * pace
            p.clean -= 0.5 * h * pace
            if p.energy >= 100 { p.asleep = false }
        } else {
            p.food -= 2.6 * h * pace
            p.fun -= 2.2 * h * pace * (PetVault.defaults.bool(forKey: "yarn") ? 0.75 : 1)
            p.energy -= 1.8 * h * pace
            p.clean -= 1.5 * h * pace
        }
        p.food = min(100, max(0, p.food)); p.fun = min(100, max(0, p.fun))
        p.energy = min(100, max(0, p.energy)); p.clean = min(100, max(0, p.clean))
        p.last = now
    }

    /// When food will first drop below 30 if nobody feeds it, for the daily reminder.
    func hungryAt(pace: Double) -> Date {
        var p = self
        var t = Date()
        Pet.age(&p, to: t, pace: pace)
        for _ in 0..<96 {
            if p.food < 30 { return t }
            t = t.addingTimeInterval(1800)
            Pet.age(&p, to: t, pace: pace)
        }
        return t
    }

    /// The most pressing need, if any.
    var need: Int? {
        let vals = [food, fun, energy, clean]
        guard let low = vals.min(), low < 30 else { return nil }
        return vals.firstIndex(of: low)
    }
}

/// What happened when you tried to look after the pet.
enum PetCare { case ok, full, sleepy, asleep }

/// The care rules, shared by the pet's room and the widget's buttons so they always agree.
extension Pet {
    mutating func feed(_ which: Int) -> PetCare {
        if asleep { return .asleep }
        if food > 94 { return .full }
        let f = PetArt.foods[which % PetArt.foods.count]
        food += f.food; fun += f.fun; energy += f.energy; clean += f.clean
        xp += 4
        clampNeeds()
        return .ok
    }

    mutating func play() -> PetCare {
        if asleep { return .asleep }
        if energy < 15 { return .sleepy }
        fun += 22; energy -= 12; food -= 5; clean -= 6
        xp += 6
        clampNeeds()
        return .ok
    }

    mutating func clampNeeds() {
        food = min(100, max(0, food)); fun = min(100, max(0, fun))
        energy = min(100, max(0, energy)); clean = min(100, max(0, clean))
    }
}

/// Where the pet lives: an App Group both Halcyon and its Home Screen widget can read.
enum PetVault {
    static let group = "group.com.brucegao.halcyon96"
    static var defaults: UserDefaults { UserDefaults(suiteName: group) ?? .standard }

    static func load() -> Pet? {
        guard let data = defaults.data(forKey: "pet") else { return nil }
        return try? JSONDecoder().decode(Pet.self, from: data)
    }

    /// Pets from before the widget lived in the app's own settings. Move one over once and delete
    /// the old copy, so a later New Egg can't bring it back. Called by the app at launch.
    static func migrateFromAppSettings() {
        let old = UserDefaults.standard
        guard let data = old.data(forKey: "pet") else { return }
        if defaults.data(forKey: "pet") == nil { defaults.set(data, forKey: "pet") }
        old.removeObject(forKey: "pet")
    }

    /// Saves the pet and tells the widget to redraw.
    static func save(_ pet: Pet?, pace: Double? = nil) {
        let d = defaults
        if let p = pet, let data = try? JSONEncoder().encode(p) { d.set(data, forKey: "pet") } else { d.removeObject(forKey: "pet") }
        if let pace { d.set(pace, forKey: "pace") }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// How fast needs drop (Pixel Pet > Care), for the widget.
    static var pace: Double { defaults.object(forKey: "pace") == nil ? 1 : defaults.double(forKey: "pace") }

    static var fontFolder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("Fonts", isDirectory: true)
    }

    /// Copies Halcyon's pixel fonts where the widget can find them (refreshed when a font changes).
    static func shareFonts() {
        guard let dir = fontFolder else { return }
        let fm = FileManager.default
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        for u in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            let dest = dir.appendingPathComponent(u.lastPathComponent)
            let size = { (url: URL) in (try? fm.attributesOfItem(atPath: url.path)[.size] as? Int) ?? -1 }
            if size(dest) != size(u) {
                try? fm.removeItem(at: dest)
                try? fm.copyItem(at: u, to: dest)
            }
        }
    }

    /// The language Halcyon was last started in, for the widget's words.
    static var language: Lang {
        get { Lang(rawValue: defaults.string(forKey: "lang") ?? "") ?? .en }
        set { defaults.set(newValue.rawValue, forKey: "lang") }
    }
}
