import SwiftUI

final class CalcModel: ObservableObject {
    enum Op { case add, sub, mul, div }

    @Published var display = "0"
    @Published var memory: Double = 0
    private var acc: Double = 0
    private var pending: Op?
    private var entering = false
    private var error = false

    var value: Double { Double(display) ?? 0 }

    func press(_ key: String) {
        if error && key != "C" { return }
        switch key {
        case "0"..."9": digit(key)
        case ".": digit(".")
        case "+": setOp(.add)
        case "\u{2212}": setOp(.sub)
        case "\u{00d7}": setOp(.mul)
        case "\u{00f7}": setOp(.div)
        case "=": equals()
        case "C": acc = 0; pending = nil; entering = false; error = false; display = "0"
        case "CE": display = "0"; entering = false
        case "\u{00b1}":
            if display != "0" { display = display.hasPrefix("-") ? String(display.dropFirst()) : "-" + display }
        case "\u{221a}":
            if value < 0 { fail(T("Invalid input")) } else { show(value.squareRoot()); entering = false }
        case "%":
            show(pending == nil ? value / 100 : acc * value / 100); entering = false
        case "MC": memory = 0
        case "MR": show(memory); entering = false
        case "M+": memory += value; entering = false
        case "M\u{2212}": memory -= value; entering = false
        default: break
        }
    }

    private func digit(_ d: String) {
        if !entering {
            display = d == "." ? "0." : d
            entering = true
            return
        }
        if d == "." && display.contains(".") { return }
        if display.filter(\.isNumber).count >= 12 { return }
        display = display == "0" && d != "." ? d : display + d
    }

    private func setOp(_ op: Op) {
        if pending != nil && entering { compute() } else if pending == nil { acc = value }
        pending = op
        entering = false
    }

    private func equals() {
        if pending != nil { compute(); pending = nil }
        entering = false
    }

    private func compute() {
        guard let op = pending else { return }
        let v = value
        switch op {
        case .add: acc += v
        case .sub: acc -= v
        case .mul: acc *= v
        case .div:
            if v == 0 { fail(T("Cannot divide by 0")); return }
            acc /= v
        }
        show(acc)
    }

    private func fail(_ msg: String) {
        error = true
        display = msg
        Sound.shared.play(.error)
    }

    private func show(_ v: Double) {
        guard v.isFinite else { fail(T("Overflow")); return }
        if v != 0 && (abs(v) >= 1e12 || abs(v) < 1e-9) {
            display = String(format: "%.6e", v)
        } else {
            var s = String(format: "%.10f", v)
            while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) { s.removeLast() }
            if s == "-0" { s = "0" }
            display = String(s.prefix(14))
        }
    }
}

struct CalculatorView: View {
    @StateObject private var calc = CalcModel()

    private let keys: [[String]] = [
        ["MC", "MR", "M+", "M\u{2212}", "C"],
        ["7", "8", "9", "\u{00f7}", "CE"],
        ["4", "5", "6", "\u{00d7}", "\u{221a}"],
        ["1", "2", "3", "\u{2212}", "%"],
        ["0", "\u{00b1}", ".", "+", "="],
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(calc.memory != 0 ? "M" : " ")
                    .font(.halcyon(bold: true)).foregroundStyle(UI.ink)
                    .frame(width: 22, height: 22)
                    .bevel(.thinSunken)
                Spacer()
                Text(calc.display)
                    .font(.halcyon(1.5))
                    .foregroundStyle(UI.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(.horizontal, 8)
            .frame(height: 40)
            .bevel(.sunken, fill: Color(hex: 0xE9F0DC))

            Grid(horizontalSpacing: 5, verticalSpacing: 5) {
                ForEach(keys.indices, id: \.self) { r in
                    GridRow {
                        ForEach(keys[r], id: \.self) { k in
                            Button { calc.press(k); Sound.shared.play(.click, volume: 0.5) } label: {
                                Text(k)
                                    .font(.halcyon(k.count > 1 ? 1 : 1.25, bold: true))
                                    .foregroundStyle(color(k))
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                            .buttonStyle(.retro)
                        }
                    }
                }
            }
        }
        .padding(8)
    }

    private func color(_ k: String) -> Color {
        if Int(k) != nil || k == "." || k == "\u{00b1}" { return Color(hex: 0x1E3C8C) }
        if k.hasPrefix("M") { return Color(hex: 0x7A4AA8) }
        if k == "C" || k == "CE" { return Color(hex: 0xB0301E) }
        return Color(hex: 0xB0301E).opacity(0.9)
    }
}
