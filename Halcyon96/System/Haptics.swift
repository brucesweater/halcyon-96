import UIKit

/// Little taps you can feel: buttons, picking up and dropping windows, wins and lost lives.
/// Control Panel > Sound turns them off. Main thread only.
enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private static let soft = UIImpactFeedbackGenerator(style: .soft)
    private static let note = UINotificationFeedbackGenerator()

    private static var on: Bool { Prefs.shared.haptics }

    /// A button going down.
    static func tap() { if on { light.impactOccurred(intensity: 0.7) } }
    /// A window or icon lifted off the desk.
    static func pickUp() { if on { rigid.impactOccurred(intensity: 0.8) } }
    /// …and put down again.
    static func drop() { if on { soft.impactOccurred(intensity: 0.9) } }
    /// A lost life or a wrong code.
    static func buzz() { if on { note.notificationOccurred(.error) } }
    static func success() { if on { note.notificationOccurred(.success) } }
}

/// Things games report, so haptics, the pet and Getting Started can react in one place.
enum Events {
    /// Posted when any game is won; the pet on the taskbar cheers.
    static let won = Notification.Name("HalcyonGameWon")

    /// `game` is the AppKind raw value.
    static func win(_ game: String) {
        DispatchQueue.main.async {
            Haptics.success()
            NotificationCenter.default.post(name: won, object: game)
            if game == "defrag" { Goals.done("defrag") }
        }
    }

    static func ouch() { DispatchQueue.main.async { Haptics.buzz() } }
}

/// The Getting Started list in Welcome. Finishing it brings a gift in the mail.
enum Goals {
    static let steps: [(id: String, title: String, app: AppKind)] = [
        ("pet", "Hatch your pet", .pet),
        ("paint", "Paint a picture and save it", .paint),
        ("wallpaper", "Make a picture your wallpaper", .control),
        ("defrag", "Beat a Defrag puzzle", .defrag),
        ("mail", "Read a letter in Halcyon Mail", .mail),
    ]

    static func isDone(_ id: String) -> Bool { Prefs.shared.goals.contains(id) }

    /// Steps already done before Getting Started existed (an older pet, a picture wallpaper).
    static func catchUp() {
        if PetStore.shared.pet != nil { done("pet") }
        if Prefs.shared.wallpaper.hasPrefix("pic:") { done("wallpaper") }
    }
    static var allDone: Bool { steps.allSatisfy { isDone($0.id) } }

    static func done(_ id: String) {
        let p = Prefs.shared
        guard !p.goals.contains(id) else { return }
        p.goals.append(id)
        if allDone { MailBox.shared.deliverSpecial("starter") }
    }
}
