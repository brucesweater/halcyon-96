import SwiftUI

// MARK: - menu bar

struct MenuItem {
    var title: String
    var enabled = true
    var checked = false
    var action: () -> Void = {}

    static let divider = MenuItem(title: T("-"))
}

struct MenuSpec {
    var title: String
    var items: [MenuItem]
}

/// A window's menu bar with drop-down menus, wrapped around the program's content.
struct MenuHost<Content: View>: View {
    let menus: [MenuSpec]
    @ViewBuilder var content: Content
    @State private var open: Int?

    private func width(_ s: String) -> CGFloat { s.reduce(0) { $0 + ($1.isASCII ? 7.4 : 14) } + 18 }
    private func x(_ i: Int) -> CGFloat { menus[..<i].reduce(0) { $0 + width($1.title) } }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(menus.indices, id: \.self) { i in
                    Text(menus[i].title)
                        .font(.halcyon())
                        .foregroundStyle(open == i ? Color.white : UI.ink)
                        .frame(width: width(menus[i].title), height: 24)
                        .background(open == i ? UI.teal : Color.clear)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            open = open == i ? nil : i
                            Sound.shared.play(.click, volume: 0.6)
                            Haptics.tap()
                        }
                }
                Spacer(minLength: 0)
            }
            .padding(.bottom, UI.px)
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .overlay(alignment: .topLeading) {
            if let i = open {
                ZStack(alignment: .topLeading) {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .onTapGesture { open = nil }
                    dropdown(menus[i]).offset(x: x(i), y: 24)
                }
            }
        }
    }

    private func dropdown(_ m: MenuSpec) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(m.items.indices, id: \.self) { j in
                let item = m.items[j]
                if item.title == "-" {
                    VStack(spacing: 0) { UI.shadow.frame(height: UI.px); Color.white.frame(height: UI.px) }
                        .padding(.vertical, 4).padding(.horizontal, 3)
                } else {
                    Button {
                        open = nil
                        item.action()
                    } label: {
                        HStack(spacing: 6) {
                            Text(item.checked ? "\u{2022}" : " ").font(.halcyon(bold: true)).frame(width: 8)
                            Text(item.title).font(.halcyon())
                            Spacer(minLength: 14)
                        }
                        .padding(.horizontal, 6)
                        .frame(height: 30)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(MenuRowStyle())
                    .disabled(!item.enabled)
                }
            }
        }
        .padding(UI.px * 2)
        .frame(minWidth: 170)
        .fixedSize()
        .bevel(.raised)
    }
}

struct MenuRowStyle: ButtonStyle {
    /// Stays highlighted, like a row whose menu has popped out.
    var lit = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let on = (configuration.isPressed || lit) && enabled
        return configuration.label
            .foregroundStyle(!enabled ? UI.shadow : on ? Color.white : UI.ink)
            .background(on ? UI.teal : Color.clear)
            .onChange(of: configuration.isPressed) { _, down in if down && enabled { Haptics.tap() } }
    }
}

// MARK: - message boxes

struct DialogSpec: Identifiable {
    let id = UUID()
    var title: String
    var message: String
    var icon: [String]? = PixelArt.warning
    /// Non-nil adds a text field that starts with this text.
    var field: String?
    /// The field types in capitals (initials, DOS file names); off for names like a folder's.
    var capitals = true
    var buttons: [String] = [T("OK")]
    var onButton: (Int, String) -> Void = { _, _ in }
}

extension View {
    func dialog(_ spec: Binding<DialogSpec?>) -> some View { modifier(DialogLayer(spec: spec)) }
}

private struct DialogLayer: ViewModifier {
    @Binding var spec: DialogSpec?

    func body(content: Content) -> some View {
        content.overlay {
            if let s = spec {
                ZStack {
                    Dither(color: .black.opacity(0.35))
                        .contentShape(Rectangle())
                        .onTapGesture { Sound.shared.play(.error, volume: 0.5) }
                    DialogBox(spec: s) { i, text in
                        spec = nil
                        s.onButton(i, text)
                    }
                    .id(s.id)
                }
            }
        }
    }
}

struct DialogBox: View {
    let spec: DialogSpec
    let done: (Int, String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(spec.title).font(.halcyon(bold: true)).foregroundStyle(.white).lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 6)
            .frame(height: 24)
            .background(UI.teal)

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    if let icon = spec.icon { Sprite(rows: icon, pixel: 2) }
                    Text(spec.message)
                        .font(.halcyon())
                        .foregroundStyle(UI.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if spec.field != nil {
                    TextField("", text: $text)
                        .font(.halcyon())
                        .foregroundStyle(UI.ink)
                        .textInputAutocapitalization(spec.capitals ? .characters : .words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($focused)
                        .onSubmit { done(0, text) }
                        .padding(.horizontal, 6)
                        .frame(height: 28)
                        .bevel(.sunken, fill: UI.paper)
                }
                // Side by side when they fit; long labels (Spanish, mostly) stack instead of being cut short.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        Spacer(minLength: 0)
                        buttons(minWidth: 64)
                        Spacer(minLength: 0)
                    }
                    VStack(spacing: 6) { buttons(minWidth: 160) }
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(12)
        }
        .padding(UI.px * 3)
        .frame(width: 262)
        .bevel(.raised)
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0, x: UI.px * 2, y: UI.px * 2)
        .onAppear {
            text = spec.field ?? ""
            if spec.field != nil { focused = true } else { Sound.shared.play(.ding) }
        }
    }

    private func buttons(minWidth: CGFloat) -> some View {
        ForEach(spec.buttons.indices, id: \.self) { i in
            Button(spec.buttons[i]) { done(i, text) }
                .buttonStyle(.retro(bold: i == 0, minWidth: minWidth))
        }
    }
}

// MARK: - file picker

struct PickerSpec: Identifiable {
    let id = UUID()
    var title: String
    var kind: DiskFile.Kind
    var onPick: (UUID) -> Void
}

extension View {
    func filePicker(_ spec: Binding<PickerSpec?>) -> some View { modifier(PickerLayer(spec: spec)) }
}

private struct PickerLayer: ViewModifier {
    @Binding var spec: PickerSpec?
    @ObservedObject private var disk = Disk.shared
    @State private var selected: UUID?

    func body(content: Content) -> some View {
        content.overlay {
            if let s = spec {
                ZStack {
                    Dither(color: .black.opacity(0.35)).contentShape(Rectangle())
                    VStack(spacing: 0) {
                        HStack {
                            Text(s.title).font(.halcyon(bold: true)).foregroundStyle(.white)
                            Spacer()
                        }
                        .padding(.horizontal, 6).frame(height: 24).background(UI.teal)
                        VStack(spacing: 10) {
                            let list = disk.live.filter { $0.kind == s.kind }
                            ScrollView {
                                VStack(spacing: 0) {
                                    ForEach(list) { f in
                                        HStack(spacing: 6) {
                                            Sprite(rows: f.kind.icon, pixel: 1)
                                            Text(f.name).font(.halcyon())
                                            Spacer()
                                        }
                                        .foregroundStyle(selected == f.id ? Color.white : UI.ink)
                                        .padding(.horizontal, 4)
                                        .frame(height: 26)
                                        .background(selected == f.id ? UI.teal : Color.clear)
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            // Tap to pick, tap the picked one again to open it.
                                            if selected == f.id { spec = nil; s.onPick(f.id) } else { selected = f.id }
                                        }
                                    }
                                    if list.isEmpty {
                                        Text(T("No files.")).font(.halcyon()).foregroundStyle(UI.shadow).padding(10)
                                    }
                                }
                                .padding(3)
                            }
                            .frame(height: 150)
                            .bevel(.sunken, fill: UI.paper)
                            HStack(spacing: 8) {
                                Spacer()
                                Button(T("Open")) { if let id = selected { spec = nil; s.onPick(id) } }
                                    .buttonStyle(.retro(bold: true, minWidth: 64))
                                    .disabled(selected == nil)
                                Button(T("Cancel")) { spec = nil }
                                    .buttonStyle(.retro(minWidth: 64))
                            }
                        }
                        .padding(10)
                    }
                    .padding(UI.px * 3)
                    .frame(width: 250)
                    .bevel(.raised)
                    .onAppear { selected = nil }
                }
            }
        }
    }
}

// MARK: - difficulty

/// Easy / Medium / Hard, shared by every game. Each game remembers its own choice.
enum Difficulty: Int, CaseIterable {
    case easy, medium, hard

    var name: String { [T("Easy"), T("Medium"), T("Hard")][rawValue] }
    var key: String { ["easy", "medium", "hard"][rawValue] }
    /// -1, 0, +1: handy for nudging numbers up or down.
    var step: Int { rawValue - 1 }
    func pick<V>(_ easy: V, _ medium: V, _ hard: V) -> V { [easy, medium, hard][rawValue] }
}

/// A row of three buttons; the chosen one stays pressed in.
struct DifficultyPicker: View {
    let value: Difficulty
    let choose: (Difficulty) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Difficulty.allCases, id: \.self) { d in
                Button { if d != value { choose(d); Sound.shared.play(.click) } } label: {
                    Text(d.name).padding(.horizontal, 7)
                }
                .buttonStyle(PressStyle(on: d == value))
            }
        }
        .fixedSize()
    }
}

/// Pressed-in while on: toggles, mode switches and the difficulty picker.
struct PressStyle: ButtonStyle {
    let on: Bool
    func makeBody(configuration: Configuration) -> some View {
        let down = on || configuration.isPressed
        configuration.label
            .font(.halcyon(bold: on))
            .foregroundStyle(UI.ink)
            .lineLimit(1)
            .frame(height: 26)
            .offset(x: down ? UI.px : 0, y: down ? UI.px : 0)
            .background(on ? AnyView(ZStack { UI.face; Dither(color: .white) }) : AnyView(UI.face))
            .overlay(BevelBorder(style: down ? .pressed : .raised))
            .contentShape(Rectangle())
            .onChange(of: configuration.isPressed) { _, pressed in if pressed { Haptics.tap() } }
    }
}
