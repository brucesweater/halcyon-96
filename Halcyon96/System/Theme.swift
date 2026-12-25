import SwiftUI
import CoreText
import UIKit

/// Look of Halcyon 96: warm gray chrome, kingfisher-teal title bars, orange accents.
enum UI {
    /// One "screen pixel". 4 device pixels on a 3x iPhone, so lines and the font stay crisp.
    static let px: CGFloat = 4.0 / 3.0

    static let face = Color(hex: 0xC6C6BE)
    static let hilite = Color(hex: 0xE6E6DE)
    static let light = Color.white
    static let shadow = Color(hex: 0x7C7E78)
    static let dark = Color(hex: 0x141414)
    static let desktop = Color(hex: 0x8E9290)
    /// Title bars and highlights; each Halcyon edition has its own (see Edition).
    static var teal: Color { Edition.current.main }
    static var tealLight: Color { Edition.current.light }
    static var orange: Color { Edition.current.accent }
    static let inactive = Color(hex: 0x868A86)
    static let paper = Color.white
    static let ink = Color(hex: 0x141414)

    static let titleHeight: CGFloat = 28
    static let taskbarHeight: CGFloat = 42

    static func registerFonts() {
        for url in Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? [] {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    private static var fonts: [String: UIFont] = [:]

    /// Halcyon Sans with the Chinese pixel font cascaded behind it, so mixed text stays pixel-style.
    static func uiFont(_ size: CGFloat, bold: Bool) -> UIFont {
        let key = "\(size)-\(bold)"
        if let f = fonts[key] { return f }
        let cjk = UIFontDescriptor(name: "HalcyonCJK", size: size)
        let d = UIFontDescriptor(name: bold ? "HalcyonSans-Bold" : "HalcyonSans", size: size)
            .addingAttributes([.cascadeList: [cjk]])
        let f = UIFont(descriptor: d, size: size)
        // Only a handful of sizes are ever used; never let an animated size grow this without limit.
        if fonts.count < 64 { fonts[key] = f }
        return f
    }

    /// How wide `text` is in Halcyon Sans at `scale` (as in Font.halcyon), for layouts that must fit it.
    static func textWidth(_ text: String, scale: CGFloat = 1, bold: Bool = false) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: uiFont(40.0 / 3.0 * scale, bold: bold)]).width.rounded(.up)
    }

    /// Rounds a coordinate to the device pixel grid.
    static func snap(_ v: CGFloat) -> CGFloat { (v * 3).rounded() / 3 }
}

extension Font {
    /// Halcyon Sans. scale 1 = 13⅓ pt (one font pixel = 4 device pixels).
    static func halcyon(_ scale: CGFloat = 1, bold: Bool = false) -> Font {
        Font(UI.uiFont(40.0 / 3.0 * scale, bold: bold) as CTFont)
    }
}

enum BevelStyle { case raised, pressed, sunken, thinSunken, thinRaised, etched }

/// The two-tone 3D edge every 90s control has.
struct BevelBorder: View {
    var style: BevelStyle

    var body: some View {
        Canvas { ctx, size in
            let p = UI.px
            func edge(_ tl: Color, _ br: Color, _ i: CGFloat) {
                let r = CGRect(origin: .zero, size: size).insetBy(dx: i, dy: i)
                guard r.width > 2 * p, r.height > 2 * p else { return }
                ctx.fill(Path(CGRect(x: r.minX, y: r.minY, width: r.width - p, height: p)), with: .color(tl))
                ctx.fill(Path(CGRect(x: r.minX, y: r.minY, width: p, height: r.height - p)), with: .color(tl))
                ctx.fill(Path(CGRect(x: r.minX, y: r.maxY - p, width: r.width, height: p)), with: .color(br))
                ctx.fill(Path(CGRect(x: r.maxX - p, y: r.minY, width: p, height: r.height)), with: .color(br))
            }
            switch style {
            case .raised:
                edge(UI.light, UI.dark, 0); edge(UI.hilite, UI.shadow, p)
            case .pressed:
                edge(UI.dark, UI.light, 0); edge(UI.shadow, UI.hilite, p)
            case .sunken:
                edge(UI.shadow, UI.light, 0); edge(UI.dark, UI.hilite, p)
            case .thinSunken:
                edge(UI.shadow, UI.light, 0)
            case .thinRaised:
                edge(UI.light, UI.shadow, 0)
            case .etched:
                edge(UI.shadow, UI.light, 0); edge(UI.light, UI.shadow, p)
            }
        }
        .allowsHitTesting(false)
    }
}

extension View {
    func bevel(_ style: BevelStyle, fill: Color = UI.face) -> some View {
        background(fill).overlay(BevelBorder(style: style))
    }
}

/// Classic push button.
struct RetroButtonStyle: ButtonStyle {
    var bold = false
    var minWidth: CGFloat = 0
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.halcyon(bold: bold))
            .foregroundStyle(enabled ? UI.ink : UI.shadow)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(minWidth: minWidth, minHeight: 26)
            .offset(x: configuration.isPressed ? UI.px : 0, y: configuration.isPressed ? UI.px : 0)
            .bevel(configuration.isPressed ? .pressed : .raised)
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, down in if down && enabled { Haptics.tap() } }
    }
}

extension ButtonStyle where Self == RetroButtonStyle {
    static var retro: RetroButtonStyle { RetroButtonStyle() }
    static func retro(bold: Bool = false, minWidth: CGFloat = 0) -> RetroButtonStyle {
        RetroButtonStyle(bold: bold, minWidth: minWidth)
    }
}

/// Square check box with a pixel tick.
struct RetroCheckbox: View {
    let label: String
    @Binding var on: Bool

    var body: some View {
        Button { on.toggle(); Sound.shared.play(.click); Haptics.tap() } label: {
            HStack(spacing: 8) {
                ZStack {
                    Rectangle().fill(UI.paper)
                    if on {
                        Sprite(rows: ["......k", ".....kk", "k...kk.", "kk.kk..", ".kkk...", "..k...."], pixel: UI.px * 1.25)
                    }
                }
                .frame(width: 18, height: 18)
                .overlay(BevelBorder(style: .sunken))
                Text(label).font(.halcyon()).foregroundStyle(UI.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Round option button.
struct RetroRadio: View {
    let label: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button { action(); Sound.shared.play(.click); Haptics.tap() } label: {
            HStack(spacing: 8) {
                Sprite(rows: selected ? Self.on : Self.off, pixel: UI.px * 1.25)
                Text(label).font(.halcyon()).foregroundStyle(UI.ink)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    static let off = ["...dddd...", ".dd....ww.", ".d.kkkkw..", "d.k....gw.", "d.k....gw.", "d.k....gw.", "d.k....gw.", ".dkggggww.", ".wwwwwww..", "...wwww..."]
    static let on  = ["...dddd...", ".dd....ww.", ".d.kkkkw..", "d.kwwwwgw.", "d.kwkkwgw.", "d.kwkkwgw.", "d.kwwwwgw.", ".dkggggww.", ".wwwwwww..", "...wwww..."]
}

/// Etched frame with a caption, used to group settings.
struct GroupBox<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) { content }
            .padding(.horizontal, 10)
            .padding(.top, 14)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(BevelBorder(style: .etched))
            .overlay(alignment: .topLeading) {
                Text(title).font(.halcyon()).foregroundStyle(UI.ink)
                    .padding(.horizontal, 4).background(UI.face)
                    .offset(x: 8, y: -8)
            }
            .padding(.top, 6)
    }
}

/// 50% checkerboard used to grey things out, like the shut-down screen.
struct Dither: View {
    var color: Color = .black
    var body: some View {
        Canvas { ctx, size in
            let p = UI.px
            var path = Path()
            var y: CGFloat = 0, row = 0
            while y < size.height {
                var x: CGFloat = row % 2 == 0 ? 0 : p
                while x < size.width { path.addRect(CGRect(x: x, y: y, width: p, height: p)); x += 2 * p }
                y += p; row += 1
            }
            ctx.fill(path, with: .color(color))
        }
        .drawingGroup()
    }
}
