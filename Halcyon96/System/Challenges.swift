import SwiftUI

/// Today's three challenges: three different games, a goal for each and some bits, the same for
/// everyone on the same day. Doing all three pays a bonus. They show in the Welcome window once
/// Getting Started is done, and with the Weekly in the Hall of Fame.
final class Challenges: ObservableObject {
    static let shared = Challenges()
    static let bonus = 25

    struct Challenge: Identifiable {
        let id: String
        let game: String
        let text: String
        let bits: Int
        let met: (_ score: Int, _ won: Bool, _ level: Difficulty) -> Bool
        var app: AppKind { AppKind(rawValue: game) ?? .bugs }
    }

    /// Ids done on `day`.
    @Published private(set) var done: Set<String> = []
    private var day: Int
    private let d = UserDefaults.standard

    private init() {
        day = d.integer(forKey: "challengeDay")
        done = Set(d.stringArray(forKey: "challengesDone") ?? [])
    }

    /// The day's three, each from a different game.
    static func list(day: Int) -> [Challenge] {
        var rng = SeededRNG(seed: UInt64(truncatingIfNeeded: day &* 7_919 &+ 104_729))
        let games = ["bugs", "snake", "dialup", "sectors", "pinball", "defrag"].shuffled(using: &rng).prefix(3)
        return games.map { pick($0, &rng) }
    }

    /// What a day can ask of each game.
    private static func pick(_ game: String, _ rng: inout SeededRNG) -> Challenge {
        let roll = Int.random(in: 0..<3, using: &rng)
        switch game {
        case "bugs":
            if roll == 0 { return Challenge(id: "bugs-win", game: game, text: T("Hold off the Y2K bugs until midnight"), bits: 15) { _, won, _ in won } }
            let n = roll == 1 ? 1500 : 2200
            return Challenge(id: "bugs-\(n)", game: game, text: T("Score {0} in Y2K Bugs", n.formatted()), bits: roll == 1 ? 15 : 20) { s, _, _ in s >= n }
        case "snake":
            let n = [120, 180, 240][roll]
            return Challenge(id: "snake-\(n)", game: game, text: T("Score {0} in Byte Snake", n), bits: n / 12) { s, _, _ in s >= n }
        case "dialup":
            if roll == 0 { return Challenge(id: "dialup-win", game: game, text: T("Get online in Dial-Up"), bits: 15) { _, won, _ in won } }
            let n = roll == 1 ? 9 : 12
            return Challenge(id: "dialup-\(n)", game: game, text: T("Dial back a {0}-digit number", n), bits: roll == 1 ? 15 : 20) { s, _, _ in s >= n }
        case "sectors":
            switch roll {
            case 0: return Challenge(id: "sectors-win", game: game, text: T("Clear a disk in Bad Sectors"), bits: 15) { _, won, _ in won }
            case 1: return Challenge(id: "sectors-medium", game: game, text: T("Clear a Medium or Hard disk in Bad Sectors"), bits: 20) { _, won, l in won && l != .easy }
            default: return Challenge(id: "sectors-fast", game: game, text: T("Clear a disk in Bad Sectors in under a minute"), bits: 20) { s, won, _ in won && s < 60 }
            }
        case "pinball":
            let n = roll == 2 ? 120_000 : 60_000
            return Challenge(id: "pinball-\(n)", game: game, text: T("Score {0} in Desktop Pinball", n.formatted()), bits: roll == 2 ? 20 : 15) { s, _, _ in s >= n }
        default:
            return Challenge(id: "defrag-win", game: "defrag", text: T("Finish a Defrag puzzle"), bits: 15) { _, won, _ in won }
        }
    }

    func isDone(_ c: Challenge) -> Bool { day == Daily.shared.today && done.contains(c.id) }

    /// A game ended: tick off today's challenges it met. Events.finish calls this after the drawing pass.
    func check(_ game: String, score: Int, won: Bool, difficulty: Difficulty) {
        let today = Daily.shared.today
        if day != today { day = today; done = [] }
        for c in Self.list(day: today) where c.game == game && !done.contains(c.id) && c.met(score, won, difficulty) {
            done.insert(c.id)
            let all = done.count == 3
            Wallet.shared.earn(c.bits + (all ? Self.bonus : 0), for: all ? T("All three challenges done!") : T("Challenge done"))
            Sound.shared.play(all ? .fanfare : .coin)
        }
        d.set(day, forKey: "challengeDay")
        d.set(Array(done), forKey: "challengesDone")
    }
}

/// Today's challenges as a checklist; tap one to open its game.
struct ChallengesPanel: View {
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var board = Challenges.shared

    private static let tick = ["......k", ".....kk", "k...kk.", "kk.kk..", ".kkk...", "..k...."]

    var body: some View {
        let list = Challenges.list(day: Daily.shared.today)
        let count = list.filter(board.isDone).count
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(T("Today's Challenges")).font(.halcyon(bold: true))
                Spacer()
                Text("\(count)/\(list.count)").font(.halcyon(bold: true))
                    .foregroundStyle(count == list.count ? Color(hex: 0x2E7A38) : UI.ink)
            }
            .padding(.bottom, 2)
            ForEach(list) { c in
                let ok = board.isDone(c)
                Button { desk.open(c.app) } label: {
                    HStack(spacing: 8) {
                        ZStack {
                            Rectangle().fill(UI.paper)
                            if ok { Sprite(rows: Self.tick, pixel: UI.px * 1.25) }
                        }
                        .frame(width: 18, height: 18)
                        .overlay(BevelBorder(style: .sunken))
                        Sprite(rows: c.app.icon, pixel: 1)
                        Text(c.text).font(.halcyon()).foregroundStyle(ok ? UI.shadow : UI.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        HStack(spacing: 3) {
                            Sprite(rows: PixelArt.coin, pixel: 1)
                            Text("\(c.bits)").font(.halcyon(bold: true))
                        }
                        .opacity(ok ? 0.45 : 1)
                    }
                    .padding(.horizontal, 4)
                    .padding(.vertical, 3)
                    .frame(minHeight: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MenuRowStyle())
                .accessibilityAddTraits(ok ? .isSelected : [])
            }
            Text(count == list.count ? T("All done! New challenges tomorrow.") : T("Do all three for {0} extra bits.", Challenges.bonus))
                .font(.halcyon()).foregroundStyle(UI.shadow)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .foregroundStyle(UI.ink)
        .padding(8)
        .bevel(.sunken, fill: UI.paper)
    }
}
