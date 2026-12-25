import SwiftUI

/// The pet's mischief on the desktop: it naps on title bars, hides in the Trash,
/// leaves notes in Notepad, cheers when you win and says hello when you come back.
final class PetAntics: ObservableObject {
    static let shared = PetAntics()

    /// Hiding in the Trash. Opening the Trash finds it.
    @Published private(set) var inTrash = false
    /// A speech bubble over the walking pet.
    @Published private(set) var say: (text: String, until: Date)?
    /// When the last game was won, so the walker can jump for joy.
    @Published private(set) var cheered = Date.distantPast
    private var hideToken = 0
    private var lastActive = Date()
    /// Running around in circles after an earthquake.
    private(set) var panicUntil = Date.distantPast

    private init() {
        NotificationCenter.default.addObserver(forName: Events.won, object: nil, queue: .main) { [weak self] _ in
            guard let self, PetStore.shared.pet.map({ !$0.asleep }) == true else { return }
            if inTrash { inTrash = false }
            cheered = Date()
            speak([T("Yay!"), T("You did it!"), T("Woohoo!")].randomElement()!)
        }
    }

    func speak(_ text: String, for seconds: Double = 2.6) {
        say = (text, Date().addingTimeInterval(seconds))
    }

    func panic() {
        guard PetStore.shared.pet.map({ !$0.asleep }) == true else { return }
        if inTrash { inTrash = false }
        panicUntil = Date().addingTimeInterval(3.5)
        speak(T("EARTHQUAKE!!"), for: 3)
    }

    // MARK: hiding in the Trash

    func hide() {
        guard !inTrash else { return }
        inTrash = true
        hideToken += 1
        let token = hideToken
        // Comes back by itself if nobody looks for it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 180) { [weak self] in
            guard let self, self.inTrash, self.hideToken == token else { return }
            self.inTrash = false
            self.speak(T("I'm back!"))
        }
    }

    /// Opening the Trash (or tapping the pet's row in it).
    func findInTrash() {
        guard inTrash else { return }
        inTrash = false
        speak(T("You found me!"))
        PetStore.shared.pat()
        Sound.shared.play(.pickup)
        Haptics.success()
    }

    /// A new egg: nobody is hiding and nothing is being said.
    func reset() {
        inTrash = false
        hideToken += 1
        say = nil
    }

    // MARK: once a day

    /// The first visit of a new day: maybe leave a note in Notepad.
    func newDay() {
        guard let pet = PetStore.shared.pet, pet.days >= 1 else { return }
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: Daily.shared.today) &* 31)
        guard Int.random(in: 0..<10, using: &rng) < 4 else { return }
        let note = Letters.petNotes[Int.random(in: 0..<Letters.petNotes.count, using: &rng)].text
        writeNote(note, from: pet.design.name)
    }

    /// Adds a dated note to the pet's own text file, e.g. KIKINOTE.TXT.
    private func writeNote(_ text: String, from name: String) {
        let disk = Disk.shared
        let file = Disk.dosName(String(name.prefix(4)) + "NOTE", ext: "TXT") ?? "PETNOTE.TXT"
        var f = DiskFile.saving(file, kind: .text, on: disk)
        let entry = "--- \(formatDate(Daily.now(), "MMMd")) ---\n\(text)\n\(T("love, {0}", name))\n"
        f.text = f.text.isEmpty ? entry : f.text + "\n" + entry
        disk.write(f)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            Toasts.shared.show(T("{0} left you a note!", name), icon: PixelArt.notepad, open: .notepad, file: f.id)
            self.speak(T("I wrote you something!"), for: 3)
        }
    }

    /// Back after a few hours away: the pet is glad to see you.
    func cameBack() {
        defer { lastActive = Date() }
        guard Date().timeIntervalSince(lastActive) > 4 * 3600, let pet = PetStore.shared.pet, !pet.asleep else { return }
        speak(T("You're back!"), for: 3)
    }

    func wentAway() { lastActive = Date() }
}
