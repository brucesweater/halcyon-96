import Foundation
// Proves every sample level can be won and checks a few rules.
var failed = false
func check(_ ok: Bool, _ what: String) { print(ok ? "ok   \(what)" : "FAIL \(what)"); if !ok { failed = true } }

for (name, difficulty, level) in QuestLevel.library {
    let n = QuestPlay.solve(level)
    check(n != nil, "\(name) (\(["easy", "medium", "hard"][difficulty])) solvable in \(n.map(String.init) ?? "-") moves")
}

for (name, level) in QuestLevel.mail {
    let n = QuestPlay.solve(level)
    check(n != nil, "\(name) (mail) solvable in \(n.map(String.init) ?? "-") moves")
}

var p = QuestPlay(QuestLevel(rows: ["#####", "#@B~G", "#####"] + Array(repeating: "", count: 9)))
p.move(1, 0)
check(p.tile(3, 1) == .floor, "crate pushed into water becomes a bridge")
p.move(1, 0); p.move(1, 0)
check(p.won, "goal with no coins wins")

var d = QuestPlay(QuestLevel(rows: ["######", "#@kD.G", "######"] + Array(repeating: "", count: 9)))
d.move(1, 0); d.move(1, 0)
check(d.tile(3, 1) == .floor && d.keys == 0, "key opens door")

var s = QuestPlay(QuestLevel(rows: ["######", "#@.s##", "######"] + Array(repeating: "", count: 9)))
s.move(1, 0)
check(s.dead, "walking into a slime's path kills")

var c = QuestPlay(QuestLevel(rows: ["######", "#@Gc.#", "######"] + Array(repeating: "", count: 9)))
let ev = c.move(1, 0)
check(!c.won && ev.contains(.locked), "flag stays locked until all coins")
if failed { exit(1) }
