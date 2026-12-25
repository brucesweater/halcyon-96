import SwiftUI

/// One letter in the inbox. The words live in Letters.swift; this is just its state.
struct MailItem: Codable, Identifiable, Equatable {
    var id: String
    var date: Date
    var read = false
    /// Attachments (by index) that were saved, worn or installed.
    var taken: [Int] = []
    var unlocked = false
    /// Where each saved attachment went on drive C: (attachment index -> file id). It may have
    /// been saved as NAME~1 when the user already had a file with the gift's name.
    var files: [Int: UUID] = [:]

    init(id: String, date: Date) {
        self.id = id
        self.date = date
    }

    /// Missing keys (from older inboxes) fall back to their defaults instead of failing.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        date = try c.decode(Date.self, forKey: .date)
        read = try c.decodeIfPresent(Bool.self, forKey: .read) ?? false
        taken = try c.decodeIfPresent([Int].self, forKey: .taken) ?? []
        unlocked = try c.decodeIfPresent(Bool.self, forKey: .unlocked) ?? false
        files = try c.decodeIfPresent([Int: UUID].self, forKey: .files) ?? [:]
    }
}

/// Halcyon Mail's inbox. One letter arrives on the first visit of each day: Wren's story
/// and Halcyon Systems first, then a postcard every day after that. Uptime milestones,
/// holidays and Getting Started bring extra letters.
final class MailBox: ObservableObject {
    static let shared = MailBox()
    /// Newest first.
    @Published private(set) var items: [MailItem] = []
    /// How far along Letters.script the mail has come.
    @Published private(set) var next = 0
    private let d = UserDefaults.standard

    private init() {
        if let data = d.data(forKey: "mail"), let list = try? JSONDecoder().decode([MailItem].self, from: data) { items = list }
        next = d.integer(forKey: "mailNext")
        #if DEBUG
        // -mailDays 14 pretends 14 days of letters have already arrived.
        if let s = Prefs.arg("mailDays"), let n = Int(s), n > next {
            for i in next..<min(n, Letters.script.count) { add(Letters.script[i].id, daysAgo: n - 1 - i) }
            next = min(n, Letters.script.count)
            save()
        }
        #endif
    }

    var unread: Int { items.filter { !$0.read }.count }
    func has(_ id: String) -> Bool { items.contains { $0.id == id } }
    func item(_ id: String) -> MailItem? { items.first { $0.id == id } }

    /// Delivers today's letters. Returns how many arrived.
    func deliverDaily() -> Int {
        var count = 0
        // Uptime milestones bring free system updates, once each.
        for e in Edition.allCases.dropFirst() where Daily.shared.uptime >= e.uptimeNeeded
            && Prefs.shared.editionsOwned < e.rawValue && !has("update-\(e.rawValue)") {
            add("update-\(e.rawValue)")
            count += 1
        }
        // Each holiday writes once a year.
        if let h = Holiday.today() {
            let id = "holiday-\(h.rawValue)-\(Holiday.seasonYear(h))"
            if !has(id) { add(id); count += 1 }
        }
        // The day's own letter goes on top of the inbox.
        if next < Letters.script.count {
            add(Letters.script[next].id)
            next += 1
            count += 1
        } else if !has("post-\(Daily.shared.today)") {
            add("post-\(Daily.shared.today)")
            count += 1
        }
        save()
        return count
    }

    /// Halcyon Weekly: one newsletter a week, from the second day Halcyon is used.
    func deliverWeekly() -> Int {
        let id = "weekly-\(Weekly.week())"
        guard Daily.shared.visits >= 2, !has(id) else { return 0 }
        add(id)
        save()
        return 1
    }

    /// A one-off letter, such as the Getting Started diploma.
    func deliverSpecial(_ id: String) {
        guard !has(id) else { return }
        add(id)
        save()
        Sound.shared.play(.mail)
        Toasts.shared.show(T("You have a new letter."), icon: PixelArt.mail, open: .mail)
    }

    func markRead(_ id: String) {
        let first = item(id)?.read == false
        change(id) { $0.read = true }
        Goals.done("mail")
        Season2.opened(id, first: first)
    }
    func take(_ id: String, gift: Int, file: UUID? = nil) {
        change(id) {
            if !$0.taken.contains(gift) { $0.taken.append(gift) }
            if let file { $0.files[gift] = file }
        }
    }
    func unlock(_ id: String) { change(id) { $0.unlocked = true } }

    private func add(_ id: String, daysAgo: Int = 0) {
        guard !has(id) else { return }
        Season2.delivered(id)
        items.insert(MailItem(id: id, date: Daily.now().addingTimeInterval(-Double(daysAgo) * 86_400)), at: 0)
    }

    private func change(_ id: String, _ f: (inout MailItem) -> Void) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        f(&items[i])
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) { d.set(data, forKey: "mail") }
        d.set(next, forKey: "mailNext")
    }
}

/// Little messages that pop up above the taskbar for a few seconds ("You have a new letter").
final class Toasts: ObservableObject {
    static let shared = Toasts()
    struct Toast: Equatable {
        let id = UUID()
        let text: String
        let icon: [String]
        let open: AppKind?
        var file: UUID?
    }
    @Published private(set) var current: Toast?
    private var queue: [Toast] = []
    /// Toasts wait until the desktop is showing (not during the boot screens).
    var ready = false { didSet { if ready { advance() } } }

    func show(_ text: String, icon: [String], open: AppKind? = nil, file: UUID? = nil) {
        queue.append(Toast(text: text, icon: icon, open: open, file: file))
        if current == nil { advance() }
    }

    func dismiss() {
        withAnimation(.easeIn(duration: 0.2)) { current = nil }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.advance() }
    }

    private func advance() {
        guard ready, current == nil, !queue.isEmpty else { return }
        let t = queue.removeFirst()
        withAnimation(.spring(duration: 0.35, bounce: 0.3)) { current = t }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { if self.current?.id == t.id { self.dismiss() } }
    }
}
