import SwiftUI
import UIKit

/// Shake the iPhone and Halcyon has an earthquake: the screen rattles, every icon and window
/// tumbles down into a pile, and the pet panics. Arrange Icons puts everything back.
final class Quake: ObservableObject {
    static let shared = Quake()
    /// Posted by the window when the iPhone is shaken.
    static let shook = Notification.Name("HalcyonShook")

    struct Fall: Equatable {
        var dx: CGFloat
        var dy: CGFloat
        var tilt: Double
    }

    /// Where each icon (by DeskItem key) landed, relative to its grid spot. Empty when nothing has fallen.
    @Published private(set) var icons: [String: Fall] = [:]
    /// How crooked each fallen window is.
    @Published private(set) var tilts: [UUID: Double] = [:]
    /// Counts up once per quake; the desktop rattles while it animates.
    @Published var rattle: CGFloat = 0
    private var saved: [UUID: CGRect] = [:]
    /// Maximized windows fall like the rest (un-maximized, so they can be dragged back up)
    /// and Arrange Icons maximizes them again.
    private var wasMaximized: Set<UUID> = []

    var isDown: Bool { !icons.isEmpty || !tilts.isEmpty }

    /// `spots` is every icon's top-left corner, by DeskItem key; `floor` is the top of the taskbar.
    func shake(_ desk: DesktopModel, spots: [String: CGPoint], cell: CGSize, floor: CGFloat) {
        Sound.shared.play(.rumble)
        Haptics.buzz()
        withAnimation(.linear(duration: 0.9)) { rattle += 1 }
        PetAntics.shared.panic()
        Awards.earn("quake")

        // Icons stack up in their own column: the lowest one lands first.
        var columns: [Int: [(String, CGPoint)]] = [:]
        for (k, p) in spots { columns[Int((p.x + cell.width / 2) / max(cell.width, 1)), default: []].append((k, p)) }
        var falls: [String: Fall] = [:]
        for (_, list) in columns {
            for (i, (k, p)) in list.sorted(by: { $0.1.y > $1.1.y }).enumerated() {
                let landY = floor - 64 - CGFloat(i) * 40
                falls[k] = Fall(dx: .random(in: -14...14), dy: landY - p.y, tilt: .random(in: -32...32))
            }
        }
        // Windows slide down until only their title bars peek over the taskbar.
        var tilts: [UUID: Double] = [:]
        let open = desk.windows.filter { !$0.minimized }.sorted { $0.z < $1.z }
        for (i, w) in open.enumerated() {
            if saved[w.id] == nil { saved[w.id] = w.frame }
            if w.maximized {
                w.maximized = false
                wasMaximized.insert(w.id)
            }
            var r = w.frame
            r.origin.y = floor - 60 - CGFloat(open.count - 1 - i) * 22
            r.origin.x = min(max(r.minX + .random(in: -20...20), desk.bounds.minX - r.width + 90), desk.bounds.maxX - 90)
            withAnimation(.interpolatingSpring(stiffness: 60, damping: 8).delay(0.1 + Double(i) * 0.08)) { w.frame = r }
            tilts[w.id] = .random(in: -7...7)
        }
        withAnimation(.interpolatingSpring(stiffness: 70, damping: 7)) {
            icons = falls
            self.tilts = tilts
        }
    }

    /// Back to the grid, and windows back where they were.
    func arrange(_ desk: DesktopModel) {
        Sound.shared.play(.seek)
        withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
            icons = [:]
            tilts = [:]
            for w in desk.windows {
                if let r = saved[w.id] { w.frame = r }
                if wasMaximized.contains(w.id) { w.maximized = true }
            }
        }
        saved = [:]
        wasMaximized = []
    }

    /// Picking up a fallen window straightens it.
    func straighten(_ id: UUID) {
        guard tilts[id] != nil else { return }
        withAnimation(.easeOut(duration: 0.2)) { tilts[id] = nil }
        saved[id] = nil
    }

    /// Dragging a fallen icon somewhere takes it out of the pile.
    func pickUp(_ key: String) { if icons[key] != nil { icons[key] = nil } }

    /// A window closed: it's no longer part of the pile.
    func forget(_ id: UUID) {
        if tilts[id] != nil { tilts[id] = nil }
        saved[id] = nil
        wasMaximized.remove(id)
    }

    /// A fresh start (Restart): nothing has fallen.
    func reset() {
        icons = [:]
        tilts = [:]
        saved = [:]
        wasMaximized = []
    }
}

/// Rattles the whole desktop while `amount` animates from n to n + 1.
struct QuakeRattle: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let k = amount - amount.rounded(.down)
        let fade = 1 - k
        return ProjectionTransform(CGAffineTransform(translationX: sin(amount * .pi * 22) * 10 * fade, y: cos(amount * .pi * 17) * 6 * fade))
    }
}

extension UIWindow {
    /// The shake gesture reaches the window; Halcyon turns it into a notification.
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake { NotificationCenter.default.post(name: Quake.shook, object: nil) }
        super.motionEnded(motion, with: event)
    }
}
