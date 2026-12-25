import SwiftUI

/// DIAL-UP: the modem dials a little more of the number each round.
/// Tap it back to get online. Easy is a 7-digit local call; Medium and Hard are
/// 11 digits, and Hard dials faster and hides the digits so you go by ear and lights.
/// Once online the line stays open: every round adds one bonus digit until the first
/// mistake, and the score is the longest number dialed back. Easy gets one redial a game.
@MainActor
final class DialGame: ObservableObject {
    /// `online` is the short "CONNECT" moment; `redial` is Easy's second chance.
    enum Phase { case idle, dialing, listening, connecting, online, redial, over }

    @Published var difficulty = Prefs.shared.startingDifficulty("dialup") {
        // "New best" belongs to the game just played, not to the next difficulty's record.
        didSet { if !busy { newBest = false } }
    }
    /// Digits to get online.
    var target: Int { difficulty.pick(7, 11, 11) }

    @Published var phase = Phase.idle
    @Published var lit: Character?
    /// The wrong key that ended a round, shown red next to the right one.
    @Published var missed: Character?
    @Published var entered = ""
    @Published var round = 0
    @Published var blinkRD = false
    @Published var blinkSD = false
    @Published var dialed = 0
    /// Got online this game: every round from here on is a bonus round.
    @Published private(set) var connected = false
    /// Easy only: the modem redials once after the first slip.
    @Published private(set) var spare = false
    @Published private(set) var newBest = false
    /// TURBO as it was when this game started.
    private var turbo = false
    private var number: [Character] = []
    private var task: Task<Void, Never>?
    private var startBest = 0
    private var finished = false

    /// Three digits to start, one more each round, past the target once online.
    var length: Int { round + 3 }
    var prefix: [Character] { Array(number.prefix(length)) }
    /// Bonus digits dialed past the target this round.
    var bonus: Int { max(0, length - target) }
    /// Digits got right: the last finished round, or this round's correct taps if that is more.
    var score: Int { max(round > 0 ? length - 1 : 0, entered.count) }
    /// A game has started and not ended yet.
    var busy: Bool { phase != .idle && phase != .over }

    func start() {
        task?.cancel()
        let digits = { (n: Int) in (0..<n).map { _ in Self.digit() } }
        switch difficulty {
        case .easy: number = ["5", "1", "5"] + digits(4)
        case .medium: number = ["1", "5", "1", "5"] + digits(7)
        case .hard: number = digits(11)
        }
        round = 0
        connected = false
        finished = false
        newBest = false
        spare = difficulty == .easy
        startBest = Prefs.shared.record("dialup", difficulty)
        lit = nil
        missed = nil
        turbo = Turbo.on
        playRound()
    }

    func stop() {
        task?.cancel()
        lit = nil
        missed = nil
        blinkSD = false
        blinkRD = false
    }

    /// Hang Up (or the window was minimized). Once online that ends the game and keeps the
    /// score; before that the call never got anywhere, so nothing counts.
    func hangUp() {
        stop()
        if connected && !finished {
            phase = .over
            end()
        } else if !finished {
            phase = .idle
        }
    }

    private static func digit() -> Character { Character(String(Int.random(in: 0...9))) }

    private func playRound() {
        entered = ""
        dialed = 0
        lit = nil
        missed = nil
        phase = .dialing
        while number.count < length { number.append(Self.digit()) }
        let digits = prefix
        let gap = difficulty.pick(max(0.36, 0.62 - Double(round) * 0.03),
                                  max(0.22, 0.48 - Double(round) * 0.03),
                                  max(0.18, 0.38 - Double(round) * 0.025)) / (turbo ? Turbo.factor : 1)
        task = Task {
            try? await Task.sleep(for: .seconds(0.7))
            for d in digits {
                if Task.isCancelled { return }
                lit = d
                dialed += 1
                blinkSD = true
                Sound.shared.play(.dtmf(d))
                try? await Task.sleep(for: .seconds(gap * 0.7))
                lit = nil
                blinkSD = false
                try? await Task.sleep(for: .seconds(gap * 0.3))
            }
            if Task.isCancelled { return }
            phase = .listening
            #if DEBUG
            if Prefs.flag("dialAuto") { autoAnswer() }
            #endif
        }
    }

    func press(_ k: Character) {
        Sound.shared.play(.dtmf(k))
        guard phase == .listening else { return }
        let want = prefix[entered.count]
        guard k == want else { slip(k, want); return }
        entered.append(k)
        guard entered.count == length else { return }
        // The whole number is right.
        saveBest()
        phase = .dialing
        let connects = !connected && length >= target
        if !connects { Sound.shared.play(connected ? .coin : .bit, volume: 0.7) }
        task = Task {
            try? await Task.sleep(for: .seconds(0.5))
            if Task.isCancelled { return }
            if connects {
                await connect()
                if Task.isCancelled { return }
            }
            round += 1
            playRound()
        }
    }

    /// A wrong key. Easy's first slip makes the modem redial the same number; otherwise the line drops.
    private func slip(_ k: Character, _ want: Character) {
        missed = k
        lit = want
        Sound.shared.play(.busy)
        Events.ouch()
        if spare {
            spare = false
            phase = .redial
            task = Task {
                try? await Task.sleep(for: .seconds(1.6))
                if Task.isCancelled { return }
                playRound()
            }
            return
        }
        phase = .over
        end()
        task = Task {
            try? await Task.sleep(for: .seconds(1.4))
            if Task.isCancelled { return }
            lit = nil
            missed = nil
        }
    }

    /// The game is over: keep the best and report it, once.
    private func end() {
        guard !finished else { return }
        finished = true
        saveBest()
        Events.finish("dialup", score: score, won: connected, difficulty: difficulty, turbo: turbo)
    }

    private func saveBest() {
        guard score > Prefs.shared.record("dialup", difficulty) else { return }
        Prefs.shared.setRecord("dialup", difficulty, score)
        if startBest > 0 { newBest = true }
    }

    private func connect() async {
        phase = .connecting
        Sound.shared.play(.handshake)
        for i in 0..<30 {
            if Task.isCancelled { return }
            blinkRD = i % 2 == 0
            blinkSD = i % 3 == 0
            try? await Task.sleep(for: .milliseconds(100))
        }
        // Hung up during the last blink: the call never connected.
        if Task.isCancelled { return }
        blinkRD = false
        blinkSD = false
        connected = true
        phase = .online
        Sound.shared.play(.connect)
        Events.win("dialup")
        try? await Task.sleep(for: .seconds(1.6))
    }

    #if DEBUG
    /// -dialAuto YES: taps each number back, and slips once the number reaches 14 digits.
    private func autoAnswer() {
        let digits = prefix
        task = Task {
            for (i, d) in digits.enumerated() {
                try? await Task.sleep(for: .seconds(0.15))
                if Task.isCancelled || phase != .listening { return }
                press(digits.count >= 14 && i == digits.count - 1 ? (d == "0" ? "1" : "0") : d)
            }
        }
    }
    #endif

    /// What the modem's little screen says.
    var lcd: String {
        let typed = String(prefix.prefix(entered.count))
        switch phase {
        case .idle: return "READY"
        case .dialing:
            if !entered.isEmpty { return "ATDT " + format(typed) }
            // On Hard the digits stay secret: only the tones and the lit keys give them away.
            return "ATDT " + format(difficulty == .hard ? String(repeating: "\u{2022}", count: dialed) : String(prefix.prefix(dialed)))
        case .listening: return "ATDT " + format(entered) + "_"
        case .connecting: return "HANDSHAKE\u{2026}"
        case .online: return "CONNECT 56000"
        case .redial: return "BUSY \u{00B7} REDIAL"
        case .over: return "NO CARRIER"
        }
    }

    /// Dashes like a phone number up to the target, then bonus digits in fours.
    /// A long number keeps its end in view.
    private func format(_ s: String) -> String {
        var out = ""
        for (i, c) in s.enumerated() {
            if i < target ? (target == 7 ? i == 3 : (i == 1 || i == 4 || i == 7)) : (i - target) % 4 == 0 { out += i < target ? "-" : " " }
            out.append(c)
        }
        let room = 24
        return out.count > room ? "\u{2026}" + String(out.suffix(room - 1)) : out
    }
}

struct DialUpView: View {
    @ObservedObject var win: WindowModel
    @EnvironmentObject var prefs: Prefs
    @StateObject private var game = DialGame()

    private let keys: [[(Character, String)]] = [
        [("1", ""), ("2", "ABC"), ("3", "DEF")],
        [("4", "GHI"), ("5", "JKL"), ("6", "MNO")],
        [("7", "PQRS"), ("8", "TUV"), ("9", "WXYZ")],
        [("*", ""), ("0", "OPER"), ("#", "")],
    ]

    var body: some View {
        VStack(spacing: 10) {
            modem
            Text(hint)
                .font(.halcyon())
                .foregroundStyle(UI.ink)
                .multilineTextAlignment(.center)
                .frame(height: 34)
            if !game.busy {
                DifficultyPicker(value: game.difficulty) { d in
                    prefs.setDifficulty(d, "dialup")
                    game.difficulty = d
                    game.phase = .idle
                }
            }
            keypad
            HStack {
                let best = prefs.record("dialup", game.difficulty)
                Text(game.newBest ? T("New best: {0} digits", best) : T("Best: {0} digits", best))
                    .font(.halcyon(bold: game.newBest)).foregroundStyle(game.newBest ? UI.teal : UI.ink)
                Spacer()
                Button(game.busy ? T("Hang Up") : T("Dial")) {
                    if game.busy { game.hangUp() } else { game.start() }
                }
                .buttonStyle(.retro(bold: true, minWidth: 80))
            }
        }
        .padding(8)
        .onChange(of: win.minimized) { if win.minimized { game.hangUp() } }
        // Closing the window hangs up: a game that got online still ends and pays.
        .onDisappear { game.hangUp() }
    }

    private var hint: String {
        switch game.phase {
        case .idle:
            game.difficulty == .easy ? T("Listen, then tap the number back.\nOne slip is free: the modem redials.")
                : T("Tap Dial. Listen, then tap the\nnumber back to get online.")
        case .dialing: T("Listen\u{2026}  ({0} digits)", game.length)
        case .listening: T("Your turn! {0} of {1}", game.entered.count, game.length)
        case .connecting: T("Connecting\u{2026}")
        case .online: T("You're online! Bonus rounds:\none more digit each time.")
        case .redial: T("Busy signal! The modem\nredials the same number.")
        case .over:
            game.connected ? T("Line dropped at {0} digits.\nYou made it online!", game.score)
                : T("Wrong number. You got {0}\ndigits right.", game.score)
        }
    }

    private var modem: some View {
        VStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                Text(game.lcd)
                    .font(.halcyon(1.25, bold: true))
                    .foregroundStyle(Color(hex: 0x1C3A1E))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                progress
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .bevel(.sunken, fill: Color(hex: 0xA6C98A))
            status
            HStack(spacing: 10) {
                led("MR", on: true)
                led("OH", on: game.busy)
                led("SD", on: game.blinkSD)
                led("RD", on: game.blinkRD)
                led("CD", on: game.connected && game.phase != .over)
                Spacer()
                Text(T("HALCYON 56K")).font(.halcyon()).foregroundStyle(UI.shadow)
            }
        }
        .padding(10)
        .bevel(.raised, fill: Color(hex: 0xD8D6CC))
    }

    /// Round number on the left; where the call connects, or the bonus so far, on the right.
    private var status: some View {
        HStack(spacing: 6) {
            Text(game.phase == .idle ? T("Get online at {0} digits", game.target) : T("Round {0}", game.round + 1))
                .font(.halcyon(bold: true))
            Spacer()
            if game.connected {
                Text(T("BONUS +{0}", game.bonus)).font(.halcyon(bold: true)).foregroundStyle(UI.orange)
            } else if game.phase != .idle {
                Text(T("Connect at {0}", game.target)).font(.halcyon())
            }
            if game.spare && game.phase != .idle {
                Text(T("1 redial")).font(.halcyon()).foregroundStyle(UI.teal)
            }
        }
        .foregroundStyle(UI.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// One cell per digit: lit as the modem dials, filled as you tap them back.
    /// Cells past the connect point are the bonus digits, in orange.
    private var progress: some View {
        let count = max(game.target, game.length)
        return HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { i in
                Rectangle()
                    .fill(cell(i))
                    .frame(maxWidth: 14)
                    .frame(height: 7)
                    .overlay(alignment: .leading) {
                        // A tick where the call connects.
                        if i == game.target && count > game.target { Rectangle().fill(Color(hex: 0x1C3A1E)).frame(width: 1).offset(x: -2) }
                    }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cell(_ i: Int) -> Color {
        let bonus = i >= game.target
        let entered = game.entered.count
        if game.phase != .idle && i < entered { return bonus ? UI.orange : Color(hex: 0x1C3A1E) }
        if game.phase == .dialing && entered == 0 && i < game.dialed { return Color(hex: 0x4E7A44) }
        if game.phase != .idle && i < game.length { return Color(hex: 0x8DB277) }
        return Color(hex: 0x1C3A1E).opacity(bonus ? 0 : 0.12)
    }

    private func led(_ label: String, on: Bool) -> some View {
        VStack(spacing: 3) {
            Rectangle().fill(on ? Color(hex: label == "CD" ? 0x7CF08A : 0xF25A3C) : Color(hex: 0x5A4A44))
                .frame(width: 10, height: 6)
                .overlay(BevelBorder(style: .thinSunken))
            Text(label).font(.halcyon()).foregroundStyle(UI.ink)
        }
    }

    private var keypad: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach(keys.indices, id: \.self) { r in
                GridRow {
                    ForEach(keys[r], id: \.0) { k, letters in
                        let wrong = game.missed == k
                        let on = game.lit == k
                        Button { game.press(k) } label: {
                            VStack(spacing: 2) {
                                Text(String(k)).font(.halcyon(2, bold: true))
                                Text(letters.isEmpty ? " " : letters).font(.halcyon(0.75))
                            }
                            .foregroundStyle(on || wrong ? Color.white : UI.ink)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(wrong ? Color(hex: 0xC8402E) : on ? UI.teal : Color.clear)
                        }
                        .buttonStyle(.retro)
                        .disabled(game.phase != .listening && !on && !wrong)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }
}
