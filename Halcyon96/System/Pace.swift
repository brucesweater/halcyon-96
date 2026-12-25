import SwiftUI

/// How often the always-on decorations redraw: the pet on the taskbar, a visiting pet, the
/// season's bats and snow, the CRT's rolling band. Every frame costs battery, so each draws only
/// as often as it needs to, and hardly at all in Low Power Mode or with Reduce Motion.
enum Pace {
    /// Low Power Mode or Reduce Motion: decorations barely move.
    static var calm: Bool { ProcessInfo.processInfo.isLowPowerModeEnabled || UIAccessibility.isReduceMotionEnabled }

    /// A game or a maximized window is in front, so the decorations behind it can rest.
    static var covered: Bool {
        guard let w = DeskActions.desk?.active else { return false }
        return w.kind.isGame || w.maximized
    }
}

/// A timeline that asks before each frame how long to wait for the next one, so a view can draw
/// often while something moves and seldom while it rests. Paused, it draws once and stops.
struct PacedSchedule: TimelineSchedule {
    var paused = false
    let interval: () -> Double

    func entries(from start: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var next: Date? = start
        return AnyIterator {
            guard let now = next else { return nil }
            let wait = interval()
            next = paused ? nil : now.addingTimeInterval(mode == .lowFrequency ? max(1, wait) : wait)
            return now
        }
    }
}
