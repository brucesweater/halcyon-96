import SwiftUI

/// Free system updates that arrive in the mail as Uptime grows: Halcyon 97 at 7 days,
/// 98 at 14 and 2000 at 30. Each has its own title-bar colours and boot screen.
/// Like the language, the edition is read once per boot.
enum Edition: Int, CaseIterable {
    case e96, e97, e98, e2000

    static var current: Edition = .e96

    static func resolve() -> Edition {
        let p = Prefs.shared
        return Edition(rawValue: min(p.edition, p.editionsOwned)) ?? .e96
    }

    /// "96", "97", "98", "2000".
    var number: String { ["96", "97", "98", "2000"][rawValue] }
    var fullName: String { "Halcyon " + number }
    /// Days of Uptime that unlock it.
    var uptimeNeeded: Int { [0, 7, 14, 30][rawValue] }

    var main: Color { Color(hex: [0x0E6E7A, 0x2E6B3A, 0x6A3D7A, 0x23305A][rawValue]) }
    var light: Color { Color(hex: [0x2E9AA4, 0x5FA06A, 0x9A6AAE, 0x4A64A8][rawValue]) }
    var accent: Color { Color(hex: [0xE8822C, 0xF2CF4A, 0xF2A6BE, 0x4FC3C9][rawValue]) }
    /// Darkest colour of the boot screen.
    var deep: Color { Color(hex: [0x063C44, 0x15361C, 0x351C3E, 0x0E1430][rawValue]) }
    var tagline: String {
        [T("the calm operating system"), T("now with more calm"), T("calm, but faster"), T("ready for the year 2000")][rawValue]
    }
}
