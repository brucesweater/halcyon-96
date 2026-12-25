import SwiftUI

/// Calendar days in Halcyon: Uptime (days in a row the computer was turned on), and
/// everything that happens once a day — the new letter, the pet's notes, holidays.
final class Daily: ObservableObject {
    static let shared = Daily()
    private let d = UserDefaults.standard

    /// Days in a row Halcyon has been opened, like a computer's uptime.
    @Published private(set) var uptime: Int
    @Published private(set) var best: Int
    /// Different days Halcyon has ever been opened on.
    @Published private(set) var visits: Int
    /// True for the day the backup battery kept Uptime going over a missed day.
    @Published private(set) var batterySaved = false
    private var lastDay: Int?
    private var batteryDay: Int

    private init() {
        uptime = d.integer(forKey: "uptime")
        best = d.integer(forKey: "bestUptime")
        visits = d.integer(forKey: "visits")
        lastDay = d.object(forKey: "lastDay") == nil ? nil : d.integer(forKey: "lastDay")
        batteryDay = d.object(forKey: "batteryDay") == nil ? -100 : d.integer(forKey: "batteryDay")
        batterySaved = d.integer(forKey: "batterySavedDay") == Self.dayNumber() && batteryDay == Self.dayNumber()
    }

    /// The date Halcyon thinks it is. Debug builds can pretend with `-today 2026-12-24`.
    static func now() -> Date {
        #if DEBUG
        if let s = Prefs.arg("today") {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd"
            if let day = f.date(from: s) {
                let cal = calendar
                let t = Date().timeIntervalSince(cal.startOfDay(for: Date()))
                return cal.startOfDay(for: day).addingTimeInterval(t)
            }
        }
        #endif
        return Date()
    }

    /// Day maths always use the Gregorian calendar in the iPhone's time zone, whichever calendar
    /// (Japanese, Buddhist, Islamic…) the user picked, so everyone counts days and holidays alike.
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent
        return c
    }()

    /// Days since 1 January 2026 (negative before it).
    static func dayNumber(_ date: Date = now()) -> Int {
        let ref = calendar.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        return calendar.dateComponents([.day], from: ref, to: calendar.startOfDay(for: date)).day ?? 0
    }

    /// The day number of a Gregorian date, e.g. day(2026, 10, 27).
    static func day(_ year: Int, _ month: Int, _ day: Int) -> Int {
        dayNumber(calendar.date(from: DateComponents(year: year, month: month, day: day))!)
    }

    var today: Int { Self.dayNumber() }
    /// The backup battery can cover one missed day a week.
    var batteryReady: Bool { today - batteryDay >= 7 }

    /// Call at boot and whenever Halcyon comes back to the front. True on the first visit of a new day.
    @discardableResult
    func checkIn() -> Bool {
        let t = today
        if let last = lastDay, t <= last {
            // The clock went back. A real build waits for the date to catch up, so turning the clock
            // forward and back can't hand out a new day each time; a test that pretended a later
            // date carries on from here.
            #if DEBUG
            if t < last { lastDay = t; d.set(t, forKey: "lastDay") }
            #endif
            return false
        }
        batterySaved = false
        if let last = lastDay {
            let gap = t - last
            let missed = gap - 1
            let spares = Wallet.shared.count("battery")
            if gap == 1 {
                uptime += 1
            } else if uptime > 0 && missed <= (batteryReady ? 1 : 0) + spares {
                // The weekly backup battery goes first, then spare batteries from the Store.
                var left = missed
                if batteryReady { batteryDay = t; left -= 1 }
                for _ in 0..<max(0, left) { Wallet.shared.use("battery") }
                uptime += 1
                batterySaved = true
                d.set(t, forKey: "batterySavedDay")
            } else {
                uptime = 1
            }
        } else {
            uptime = 1
        }
        best = max(best, uptime)
        visits += 1
        lastDay = t
        d.set(uptime, forKey: "uptime")
        d.set(best, forKey: "bestUptime")
        d.set(visits, forKey: "visits")
        d.set(t, forKey: "lastDay")
        d.set(batteryDay, forKey: "batteryDay")
        return true
    }
}

/// What happens on the first visit of each day, at boot or when Halcyon comes back to the front.
enum DayRoutine {
    /// Letters that arrived but haven't been announced on the desktop yet.
    private(set) static var pending = 0

    /// Returns how many new letters arrived.
    @discardableResult
    static func run() -> Int {
        guard Daily.shared.checkIn() else {
            // Not a new day, but it may be the first visit since this week's Weekly came out.
            let weekly = MailBox.shared.deliverWeekly()
            pending += weekly
            return weekly
        }
        let up = Daily.shared.uptime
        Wallet.shared.earn(5 + min(up, 10) * 2, for: T("daily bonus"))
        if up >= 7 { Awards.earn("uptime-7") }
        if up >= 30 { Awards.earn("uptime-30") }
        Surprises.shared.newDay()
        // The Weekly first, so today's letter lands on top of the inbox.
        let weekly = MailBox.shared.deliverWeekly()
        let letters = MailBox.shared.deliverDaily() + weekly
        pending += letters
        PetAntics.shared.newDay()
        return letters
    }

    /// Letters not announced yet, which now count as announced.
    static func takePending() -> Int {
        defer { pending = 0 }
        return pending
    }

    /// "You have 1 new letter", with the mail sound, once the desktop is up.
    static func announce() {
        let n = takePending()
        guard n > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            Sound.shared.play(.mail)
            Toasts.shared.show(n == 1 ? T("You have a new letter.") : T("You have {0} new letters.", n), icon: PixelArt.mail, open: .mail)
        }
    }
}

/// SplitMix64: the same seed gives the same numbers on every iPhone, so everyone
/// in the world gets the same Daily Defrag.
struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
