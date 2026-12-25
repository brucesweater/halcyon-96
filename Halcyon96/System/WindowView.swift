import SwiftUI

/// A movable, stackable Halcyon window: bevelled frame, title bar, three title buttons.
struct WindowView: View {
    @ObservedObject var win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @EnvironmentObject var prefs: Prefs
    @State private var dragStart: CGRect?
    @State private var resizeStart: CGRect?
    @ObservedObject private var quake = Quake.shared

    var body: some View {
        VStack(spacing: 0) {
            titleBar
            WindowContent(win: win)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, UI.px)
                .clipped()
        }
        .padding(UI.px * 3)
        .frame(width: win.frame.width, height: win.frame.height)
        .bevel(.raised)
        .overlay(alignment: .bottomTrailing) { if win.kind.resizable && !win.maximized { grip } }
        .compositingGroup()
        .shadow(color: .black.opacity(win.isActive ? 0.35 : 0.15), radius: 0, x: UI.px * 2, y: UI.px * 2)
        .rotationEffect(.degrees(quake.tilts[win.id] ?? 0), anchor: .top)
        .scaleEffect(win.minimized ? 0.6 : 1, anchor: .bottom)
        .opacity(win.minimized ? 0 : 1)
        .offset(x: win.frame.minX, y: win.frame.minY)
        .allowsHitTesting(!win.minimized)
        .zIndex(Double(win.z))
        // Like a mouse-down: touching any part of a window brings it to the front.
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in
            if !win.isActive { desk.focus(win) }
        })
    }

    private var titleBar: some View {
        HStack(spacing: 6) {
            Sprite(rows: win.icon, pixel: 1)
            Text(win.title)
                .font(.halcyon(bold: true))
                .foregroundStyle(win.isActive ? Color.white : UI.face)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            HStack(spacing: 2) {
                TitleButton(glyph: Self.minGlyph, label: T("Minimize")) { desk.minimize(win) }
                if win.kind.resizable {
                    TitleButton(glyph: win.maximized ? Self.restoreGlyph : Self.maxGlyph, label: win.maximized ? T("Restore") : T("Maximize")) {
                        desk.toggleMaximize(win)
                    }
                }
                TitleButton(glyph: Self.closeGlyph, label: T("Close")) { desk.requestClose(win) }
                    .padding(.leading, 2)
            }
        }
        .padding(.leading, 5)
        .padding(.trailing, 3)
        .frame(height: UI.titleHeight)
        .background(alignment: .bottom) {
            ZStack(alignment: .bottom) {
                win.isActive ? UI.teal : UI.inactive
                if win.isActive { UI.orange.frame(height: UI.px * 2) }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { desk.toggleMaximize(win) }
        .gesture(
            DragGesture(minimumDistance: 2, coordinateSpace: .named("desk"))
                .onChanged { g in
                    guard !win.maximized else { return }
                    if dragStart == nil { dragStart = win.frame; desk.focus(win); Haptics.pickUp(); quake.straighten(win.id) }
                    guard let s = dragStart else { return }
                    win.frame = desk.clamp(s.offsetBy(dx: g.translation.width, dy: g.translation.height))
                    win.keyboardFrame = nil
                }
                .onEnded { _ in
                    if dragStart != nil { Haptics.drop() }
                    dragStart = nil
                }
        )
    }

    private var grip: some View {
        Canvas { ctx, size in
            let p = UI.px
            for y in 0..<10 {
                for x in 0..<10 {
                    let c = x + y
                    if [9, 13, 17].contains(c) { ctx.fill(Path(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p, height: p)), with: .color(.white)) }
                    if [10, 14, 18].contains(c) { ctx.fill(Path(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p, height: p)), with: .color(UI.shadow)) }
                }
            }
        }
        .frame(width: 10 * UI.px, height: 10 * UI.px)
        .padding(UI.px * 3)
        .frame(width: 34, height: 34, alignment: .bottomTrailing)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .named("desk"))
                .onChanged { g in
                    if resizeStart == nil { resizeStart = win.frame; desk.focus(win); Haptics.pickUp() }
                    guard let s = resizeStart else { return }
                    let minS = win.kind.minSize
                    let w = min(max(minS.width, s.width + g.translation.width), desk.bounds.maxX - s.minX)
                    let h = min(max(minS.height, s.height + g.translation.height), desk.bounds.maxY - s.minY)
                    win.frame = CGRect(x: s.minX, y: s.minY, width: UI.snap(w), height: UI.snap(h))
                    win.keyboardFrame = nil
                }
                .onEnded { _ in
                    if resizeStart != nil { Haptics.drop() }
                    resizeStart = nil
                }
        )
    }

    static let minGlyph = ["........", "........", "........", "........", "........", ".kkkkk..", ".kkkkk.."]
    static let maxGlyph = ["kkkkkkkk", "kkkkkkkk", "k......k", "k......k", "k......k", "k......k", "kkkkkkkk"]
    static let restoreGlyph = ["..kkkkkk", "..kkkkkk", "..k....k", "kkkkkk.k", "kkkkkkkk", "k....k..", "kkkkkk.."]
    static let closeGlyph = ["kk....kk", ".kk..kk.", "..kkkk..", "...kk...", "..kkkk..", ".kk..kk.", "kk....kk"]
}

struct TitleButton: View {
    let glyph: [String]
    /// What VoiceOver calls it: the button is only a picture.
    var label = ""
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Sprite(rows: glyph, pixel: UI.px)
        }
        .buttonStyle(TitleButtonStyle())
        .accessibilityLabel(label)
    }
}

private struct TitleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(x: configuration.isPressed ? UI.px : 0, y: configuration.isPressed ? UI.px : 0)
            .frame(width: 24, height: 21)
            .bevel(configuration.isPressed ? .pressed : .raised)
            .contentShape(Rectangle().inset(by: -3))
            .onChange(of: configuration.isPressed) { _, down in if down { Haptics.tap() } }
    }
}

/// Routes a window to its program.
struct WindowContent: View {
    let win: WindowModel

    var body: some View {
        switch win.kind {
        case .notepad: NotepadView(win: win)
        case .paint: PaintView(win: win)
        case .calculator: CalculatorView()
        case .disk: DiskView(win: win, showTrash: false)
        case .trash: DiskView(win: win, showTrash: true)
        case .control: ControlPanelView()
        case .about: AboutView()
        case .welcome: WelcomeView(win: win)
        case .quest: QuestView(win: win)
        case .tunes: TuneBoxView(win: win)
        case .icons: IconStudioView()
        case .sectors: BadSectorsView()
        case .snake: SnakeView(win: win)
        case .pet: PixelPetView(win: win)
        case .defrag: DefragView(win: win)
        case .bugs: BugsView(win: win)
        case .dialup: DialUpView(win: win)
        case .mail: MailView(win: win)
        case .prompt: PromptView(win: win)
        case .store: StoreView(win: win)
        case .fame: HallOfFameView(win: win)
        case .camera: PixelCameraView(win: win)
        case .navigator: NavigatorView(win: win)
        case .pinball: PinballView(win: win)
        case .folder: FolderView(win: win)
        }
    }
}
