import SwiftUI

/// Hall of Fame: this week's Halcyon Weekly challenge, arcade high-score tables (starting
/// with Wren's 1999 scores) and the certificates you have earned all over Halcyon.
struct HallOfFameView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var watch = AwardsWatch.shared
    @ObservedObject private var notices = Notices.shared
    @ObservedObject private var prefs = Prefs.shared
    @State private var page = 0
    @State private var game = "bugs"
    @State private var level = Difficulty.medium
    @State private var showing: Award?

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 2) {
                Button { page = 0; Sound.shared.play(.click) } label: { Text(T("Challenges")).padding(.horizontal, 8) }
                    .buttonStyle(PressStyle(on: page == 0))
                Button { page = 1; Sound.shared.play(.click) } label: { Text(T("High Scores")).padding(.horizontal, 8) }
                    .buttonStyle(PressStyle(on: page == 1))
                Button { page = 2; Sound.shared.play(.click) } label: { Text(T("Certificates")).padding(.horizontal, 8) }
                    .buttonStyle(PressStyle(on: page == 2))
                Spacer(minLength: 0)
            }
            switch page {
            case 0: WeeklyPanel()
            case 1: scores
            default: certificates
            }
        }
        .padding(6)
        .overlay { if let a = showing { CertificateSheet(award: a) { showing = nil } } }
    }

    // MARK: high scores

    private var scores: some View {
        let g = HallOfFame.game(game) ?? HallOfFame.games[0]
        // Redraw when a new score was just typed in.
        _ = notices.current?.id
        return VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(HallOfFame.games, id: \.id) { gm in
                    Button { game = gm.id; Sound.shared.play(.click) } label: {
                        Sprite(rows: gm.kind.icon, pixel: 1.5).frame(width: 40, height: 30)
                    }
                    .buttonStyle(PressStyle(on: game == gm.id))
                }
                Spacer(minLength: 0)
            }
            HStack {
                Text(g.kind.title).font(.halcyon(1.2, bold: true)).foregroundStyle(UI.ink)
                Spacer()
                DifficultyPicker(value: level) { level = $0 }
            }
            VStack(spacing: 0) {
                HStack {
                    Text(T("RANK")).frame(width: 52, alignment: .leading)
                    Text(T("NAME")).frame(width: 60, alignment: .leading)
                    Spacer()
                    Text(g.lowerWins ? T("TIME") : T("SCORE"))
                }
                .font(.halcyon(bold: true))
                .foregroundStyle(Color(hex: 0xF2CF4A))
                .padding(.bottom, 6)
                ForEach(Array(HallOfFame.table(game, level).enumerated()), id: \.offset) { i, e in
                    HStack {
                        Text(["1ST", "2ND", "3RD", "4TH", "5TH"][i]).frame(width: 52, alignment: .leading)
                        Text(e.name).frame(width: 60, alignment: .leading)
                        Spacer()
                        Text(HallOfFame.format(game, e.score))
                    }
                    .font(.halcyon(1.25, bold: e.mine))
                    .foregroundStyle(e.mine ? Color(hex: 0x7CF08A) : e.name == "ECO" ? Color(hex: 0x4FC3C9) : .white)
                    .frame(height: 30)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(Color(hex: 0x10201C))
            .overlay(BevelBorder(style: .sunken))
            VStack(alignment: .leading, spacing: 3) {
                Text(T("Who's who, 1999:")).font(.halcyon(bold: true))
                ForEach(HallOfFame.legend.filter { $0.0 != "ECO" || HallOfFame.table(game, level).contains { $0.name == "ECO" } }, id: \.0) { code, who in
                    Text("\(code)  \(who.text)").font(.halcyon())
                }
                Text(Awards.has("wren-\(game)") ? T("You beat Wren's score here. Wren was impressed.") : T("Beat Wren's score and Wren will write to you."))
                    .font(.halcyon()).foregroundStyle(UI.teal).padding(.top, 3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(UI.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button(T("Play {0}", g.kind.title)) { desk.open(g.kind) }.buttonStyle(.retro(bold: true))
            }
        }
    }

    // MARK: certificates

    private var certificates: some View {
        _ = watch.changed
        return VStack(spacing: 6) {
            HStack {
                Text(T("{0} of {1} earned", Awards.count, Awards.all.count)).font(.halcyon(bold: true)).foregroundStyle(UI.ink)
                Spacer()
                Sprite(rows: PixelArt.certificate, pixel: 1)
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(Awards.all, id: \.id) { a in tile(a) }
                }
                .padding(4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .bevel(.sunken, fill: UI.paper)
            Text(T("Tap a certificate to see it and share it.")).font(.halcyon()).foregroundStyle(UI.shadow)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func tile(_ a: Award) -> some View {
        let got = Awards.has(a.id)
        let hidden = a.secret && !got
        return VStack(spacing: 3) {
            ZStack {
                Sprite(rows: hidden ? PixelArt.lock : a.icon, pixel: 2).opacity(got ? 1 : 0.35)
                if got { Sprite(rows: PixelArt.certificate, pixel: 1).offset(x: 16, y: 12) }
            }
            .frame(height: 38)
            Text(hidden ? T("???") : a.title.text).font(.halcyon(bold: got)).foregroundStyle(got ? UI.ink : UI.shadow)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                .frame(height: 34)
        }
        .padding(4)
        .frame(maxWidth: .infinity)
        .background(got ? Color(hex: 0xFFF8E1) : Color(hex: 0xF0F0EA))
        .overlay(Rectangle().stroke(got ? Color(hex: 0xC9A54A) : Color(hex: 0xD0D0C8), lineWidth: UI.px))
        .contentShape(Rectangle())
        .onTapGesture {
            Sound.shared.play(.click)
            if got { showing = a } else {
                Notices.shared.show(DialogSpec(title: T("Certificates"), message: hidden ? T("This one is a secret. Keep exploring!") : a.detail.text + "\n\n" + T("Worth {0} bits.", a.bits), icon: PixelArt.certificate))
            }
        }
    }
}

/// One certificate, big, with a Share button.
struct CertificateSheet: View {
    let award: Award
    let close: () -> Void

    var body: some View {
        ZStack {
            Dither(color: .black.opacity(0.35)).contentShape(Rectangle()).onTapGesture { close() }
            VStack(spacing: 10) {
                CertificateCard(award: award, date: Awards.date(award.id) ?? Date())
                    .scaleEffect(0.82)
                    .frame(width: 300, height: 330)
                HStack(spacing: 8) {
                    Button(T("Share\u{2026}")) { Share.certificate(award) }.buttonStyle(.retro(bold: true, minWidth: 80))
                    Button(T("Close")) { close() }.buttonStyle(.retro(minWidth: 80))
                }
            }
            .padding(10)
            .bevel(.raised)
        }
    }
}

/// A printed certificate: parchment, a border, a kingfisher seal.
struct CertificateCard: View {
    let award: Award
    let date: Date

    var body: some View {
        VStack(spacing: 8) {
            Text(T("CERTIFICATE OF ACHIEVEMENT")).font(.halcyon(1.1, bold: true)).foregroundStyle(UI.teal)
                .multilineTextAlignment(.center)
            Text(T("This certifies that the owner of this computer has earned")).font(.halcyon()).foregroundStyle(UI.ink)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Sprite(rows: award.icon, pixel: 2)
                Text(award.title.text).font(.halcyon(1.6, bold: true)).foregroundStyle(UI.ink)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            Text(award.detail.text).font(.halcyon()).foregroundStyle(UI.ink.opacity(0.8))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(formatDate(date, "yyyyMMMd")).font(.halcyon(bold: true))
                    Rectangle().fill(UI.ink).frame(width: 110, height: UI.px)
                    Text(T("Date")).font(.halcyon()).foregroundStyle(UI.shadow)
                }
                Spacer()
                ZStack {
                    Circle().fill(Color(hex: 0xF2CF4A)).frame(width: 58, height: 58)
                    Circle().stroke(Color(hex: 0xC9A54A), lineWidth: 3).frame(width: 50, height: 50)
                    Sprite(rows: PixelArt.kingfisher, pixel: 2)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(T("Halcyon Systems")).font(.halcyon(bold: true))
                    Rectangle().fill(UI.ink).frame(width: 110, height: UI.px)
                    Text(T("Signed")).font(.halcyon()).foregroundStyle(UI.shadow)
                }
            }
            .foregroundStyle(UI.ink)
        }
        .padding(18)
        .frame(width: 340)
        .background(Color(hex: 0xFFF8E1))
        .overlay(Rectangle().stroke(UI.teal, lineWidth: 4).padding(5))
        .overlay(Rectangle().stroke(Color(hex: 0xC9A54A), lineWidth: 2).padding(11))
        .environment(\.colorScheme, .light)
    }
}
