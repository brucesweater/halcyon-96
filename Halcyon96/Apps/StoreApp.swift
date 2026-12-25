import SwiftUI

/// The Halcyon Store: spend bits on hardware upgrades, things for your pet and the desktop.
/// One item is half price every day.
struct StoreView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var wallet = Wallet.shared
    @State private var shelf = StoreItem.Shelf.hardware
    @State private var dialog: DialogSpec?

    var body: some View {
        VStack(spacing: 6) {
            header
            HStack(spacing: 2) {
                tab(.hardware, T("Hardware"))
                tab(.pet, T("Pet"))
                tab(.desktop, T("Desktop"))
                Spacer(minLength: 0)
            }
            ScrollView {
                VStack(spacing: 6) {
                    if let deal = Catalog.item(Catalog.dealID) { dealBanner(deal) }
                    ForEach(Catalog.items.filter { $0.shelf == shelf }) { item in row(item) }
                }
                .padding(4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .bevel(.sunken, fill: UI.paper)
            Text(T("Earn bits by playing games, opening Halcyon every day, catching surprises and collecting certificates."))
                .font(.halcyon()).foregroundStyle(UI.shadow)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
        }
        .padding(6)
        .dialog($dialog)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Sprite(rows: PixelArt.store, pixel: 2)
            VStack(alignment: .leading, spacing: 1) {
                Text(T("Halcyon Store")).font(.halcyon(1.3, bold: true)).foregroundStyle(.white)
                Text(T("Open every day. Even Sundays.")).font(.halcyon()).foregroundStyle(UI.tealLight)
            }
            Spacer(minLength: 4)
            HStack(spacing: 4) {
                Sprite(rows: PixelArt.coin, pixel: 1.5)
                Text(wallet.bits.formatted()).font(.halcyon(1.2, bold: true)).foregroundStyle(UI.ink)
            }
            .padding(.horizontal, 6)
            .frame(height: 28)
            .bevel(.sunken, fill: Color(hex: 0xFFFBE6))
        }
        .padding(6)
        .background(UI.teal)
    }

    private func tab(_ s: StoreItem.Shelf, _ label: String) -> some View {
        Button { shelf = s; Sound.shared.play(.click) } label: { Text(label).padding(.horizontal, 10) }
            .buttonStyle(PressStyle(on: shelf == s))
    }

    private func dealBanner(_ item: StoreItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(T("DEAL OF THE DAY")).font(.halcyon(bold: true)).foregroundStyle(.white).fixedSize()
                    .padding(.horizontal, 4).background(Color(hex: 0xC8402E))
                Spacer(minLength: 2)
                Text(T("Half price")).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0xC8402E)).fixedSize()
            }
            HStack(spacing: 6) {
                Sprite(rows: item.icon, pixel: item.icon.count <= 10 ? 2 : 1)
                Text(item.name.text).font(.halcyon(bold: true)).foregroundStyle(UI.ink).lineLimit(1)
                Text("\(Catalog.price(item)) \u{00b7} \(item.price)").font(.halcyon()).foregroundStyle(UI.shadow).lineLimit(1)
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(Color(hex: 0xFFF2A8))
        .overlay(Rectangle().stroke(Color(hex: 0xC8402E), style: StrokeStyle(lineWidth: UI.px, dash: [4, 3])))
        .onTapGesture { if item.shelf != shelf { shelf = item.shelf; Sound.shared.play(.click) } }
    }

    private func row(_ item: StoreItem) -> some View {
        let price = Catalog.price(item)
        let full = wallet.isFull(item)
        let deal = item.id == Catalog.dealID
        return HStack(alignment: .top, spacing: 8) {
            preview(item)
                .frame(width: 44, height: 44)
                .bevel(.sunken, fill: Color(hex: 0xF4F2EA))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(item.name.text).font(.halcyon(bold: true))
                    if item.max > 1 { Text("\(wallet.count(item.id))/\(item.max)").font(.halcyon()).foregroundStyle(UI.shadow) }
                }
                Text(item.blurb.text).font(.halcyon()).foregroundStyle(UI.ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    if full {
                        Text(item.max > 1 ? T("Full") : status(item)).font(.halcyon(bold: true)).foregroundStyle(Color(hex: 0x2E7A38))
                    } else {
                        Button { ask(item, price) } label: {
                            HStack(spacing: 4) {
                                Sprite(rows: PixelArt.coin, pixel: 1)
                                Text(price.formatted())
                            }
                        }
                        .buttonStyle(.retro(bold: true))
                        if deal { Text(item.price.formatted()).font(.halcyon()).strikethrough().foregroundStyle(UI.shadow) }
                    }
                    Spacer(minLength: 0)
                    if wallet.has(item.id) { useButton(item) }
                }
            }
            .foregroundStyle(UI.ink)
        }
        .padding(6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .bevel(.raised)
    }

    @ViewBuilder
    private func preview(_ item: StoreItem) -> some View {
        switch item.kind {
        case .wallpaper: Wallpaper(name: item.id).clipped()
        case .hat(let h):
            PetSprite(design: PetDesign(body: 0, color: 6, eyes: 1, hat: h, pattern: 0, blush: true), mood: .happy, pixel: 2)
        default: Sprite(rows: item.icon, pixel: item.icon.count <= 10 ? 3 : 2)
        }
    }

    private func status(_ item: StoreItem) -> String {
        switch item.kind {
        case .hardware: T("Installed")
        default: T("Owned")
        }
    }

    /// A shortcut to where the thing you bought lives.
    @ViewBuilder
    private func useButton(_ item: StoreItem) -> some View {
        switch item.kind {
        case .hat, .toy: Button(T("Pixel Pet")) { desk.open(.pet) }.buttonStyle(.retro)
        case .wallpaper: Button(T("Use It")) { Prefs.shared.wallpaper = item.id; Sound.shared.play(.click) }.buttonStyle(.retro)
        case .saver: Button(T("Preview")) { IdleWatch.shared.show(item.id) }.buttonStyle(.retro)
        default: EmptyView()
        }
    }

    private func ask(_ item: StoreItem, _ price: Int) {
        guard wallet.bits >= price else {
            Sound.shared.play(.error)
            dialog = DialogSpec(title: T("Halcyon Store"), message: T("{0} costs {1} bits. You have {2}.\n\nPlay games, open Halcyon every day and catch surprises to earn more.", item.name.text, price, wallet.bits), icon: PixelArt.coin)
            return
        }
        dialog = DialogSpec(title: T("Halcyon Store"), message: T("Buy {0} for {1} bits?", item.name.text, price), icon: item.icon.count <= 10 ? PixelArt.store : item.icon,
                            buttons: [T("Buy"), T("Cancel")]) { i, _ in
            guard i == 0, wallet.buy(item, price: price) else { return }
            Sound.shared.play(.fanfare)
            Haptics.success()
            DispatchQueue.main.async { dialog = DialogSpec(title: T("Halcyon Store"), message: thanks(item), icon: PixelArt.store) }
        }
    }

    private func thanks(_ item: StoreItem) -> String {
        switch item.kind {
        case .hardware:
            switch item.id {
            case "turbo": return T("The Turbo Button is installed. Tap TURBO on the taskbar to switch it on.")
            case "gfx": return T("Halcyon Color 32 is installed. Paint and Pixel Camera now have 32 colours.")
            case "sound": return T("SoundWave 16 is installed. Tune Box has two new instruments.")
            default: return T("The 56k modem is installed. Navigator is much faster now.")
            }
        case .hat: return T("Thank you! Find the new hat in Pixel Pet > Change Look.")
        case .toy: return T("Thank you! The toy is waiting in your pet's room.")
        case .wallpaper: return T("Thank you! Pick the new wallpaper in Control Panel.")
        case .saver: return T("Thank you! Pick the new screen saver in Control Panel.")
        case .battery: return T("Thank you! A spare battery will keep your Uptime going if you miss a day.")
        case .snack: return T("Thank you! Golden Snacks are in your pet's Feed tray.")
        }
    }
}
