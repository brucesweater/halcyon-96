import SwiftUI
import WidgetKit

/// Most people never find Home Screen widgets, and the pet widget is the best reason to come back each day.
/// So once, from the second day of use (and only when a pet has hatched), Halcyon asks WidgetKit whether a
/// Halcyon widget is already on the Home Screen or Lock Screen and, when there is none, says how to add one.
/// Pixel Pet > Pet > Put on Home Screen… shows the same steps at any time.
enum WidgetTip {
    private static let doneKey = "widgetTipDone"
    private static var checking = false
    private static var shownThisLaunch = false

    /// What the widget is for and how to add it (the menu item shows only this).
    static func message(pet: String?) -> String {
        let intro = pet.map { T("{0} can live on your Home Screen too: feed it and play with it there without opening Halcyon.", $0) }
            ?? T("Your pet can live on your Home Screen too: feed it and play with it there without opening Halcyon.")
        return intro + "\n\n" + T("Touch and hold an empty spot on your Home Screen until the apps jiggle. Tap Edit (or +), then Add Widget. Search for Halcyon 96, pick a size and tap Add Widget.")
    }

    /// Called when the desktop comes up and whenever Halcyon comes back to the front. Shows the tip at most once
    /// in the app's life; a failed WidgetKit check just tries again next time.
    static func offerOnce() {
        #if DEBUG
        let forced = Prefs.flag("widgetTip")   // -widgetTip YES: show it now, whatever the day or the Home Screen
        #else
        let forced = false
        #endif
        guard !checking, !shownThisLaunch, forced || (!UserDefaults.standard.bool(forKey: doneKey) && Daily.shared.visits >= 2),
              let name = PetStore.shared.pet?.design.name else { return }
        checking = true
        WidgetCenter.shared.getCurrentConfigurations { result in
            DispatchQueue.main.async {
                checking = false
                guard case .success(let widgets) = result else { return }
                UserDefaults.standard.set(true, forKey: doneKey)
                // A widget already there means they know where widgets live: no tip, now or later.
                guard widgets.isEmpty || forced, !shownThisLaunch else { return }
                shownThisLaunch = true
                Notices.shared.show(DialogSpec(title: T("Pixel Pet"),
                                               message: message(pet: name) + "\n\n" + T("You can find these steps again in Pixel Pet: Pet > Put on Home Screen\u{2026}"),
                                               icon: PixelArt.pet), whenFree: true)
            }
        }
    }
}
