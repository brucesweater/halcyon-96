import SwiftUI
import UIKit

enum AppKind: String, CaseIterable {
    case disk, notepad, paint, calculator, defrag, bugs, dialup, sectors, snake, quest, tunes, icons, pet, control, trash, about, welcome
    case mail, prompt
    case store, fame, camera, navigator, pinball
    /// A desktop folder's window (the folder is the window's fileID).
    case folder

    var title: String { T(englishTitle) }

    var englishTitle: String {
        switch self {
        case .disk: "My Disk"
        case .notepad: "Notepad"
        case .paint: "Paint"
        case .calculator: "Calculator"
        case .defrag: "Defrag"
        case .bugs: "Y2K Bugs"
        case .dialup: "Dial-Up"
        case .sectors: "Bad Sectors"
        case .snake: "Byte Snake"
        case .pet: "Pixel Pet"
        case .quest: "Quest Maker"
        case .tunes: "Tune Box"
        case .icons: "Icon Studio"
        case .control: "Control Panel"
        case .trash: "Trash"
        case .about: "About Halcyon"
        case .welcome: "Welcome"
        case .mail: "Halcyon Mail"
        case .prompt: "Halcyon Prompt"
        case .store: "Halcyon Store"
        case .fame: "Hall of Fame"
        case .camera: "Pixel Camera"
        case .navigator: "Navigator"
        case .pinball: "Desktop Pinball"
        case .folder: "Folder"
        }
    }

    /// The icon to show: the user's own drawing from Icon Studio if there is one.
    var icon: [String] { Prefs.shared.customIcons[rawValue] ?? defaultIcon }

    var defaultIcon: [String] {
        switch self {
        case .disk: PixelArt.computer
        case .notepad: PixelArt.notepad
        case .paint: PixelArt.paint
        case .calculator: PixelArt.calculator
        case .defrag: PixelArt.defrag
        case .bugs: PixelArt.bug
        case .dialup: PixelArt.modem
        case .sectors: PixelArt.sectors
        case .snake: PixelArt.snake
        case .pet: PixelArt.pet
        case .quest: PixelArt.joystick
        case .tunes: PixelArt.notes
        case .icons: PixelArt.iconStudio
        case .control: PixelArt.control
        case .trash: PixelArt.trash
        case .about: PixelArt.about
        case .welcome: PixelArt.kingfisher
        case .mail: PixelArt.mail
        case .prompt: PixelArt.prompt
        case .store: PixelArt.store
        case .fame: PixelArt.trophy
        case .camera: PixelArt.camera
        case .navigator: PixelArt.globe
        case .pinball: PixelArt.pinball
        case .folder: PixelArt.folder
        }
    }

    var size: CGSize {
        switch self {
        case .disk: CGSize(width: 320, height: 330)
        case .notepad: CGSize(width: 330, height: 380)
        case .paint: CGSize(width: 344, height: 540)
        case .calculator: CGSize(width: 262, height: 318)
        case .defrag: CGSize(width: 330, height: 520)
        case .bugs: CGSize(width: 330, height: 520)
        case .dialup: CGSize(width: 290, height: 470)
        case .sectors: CGSize(width: 330, height: 560)
        case .snake: CGSize(width: 336, height: 590)
        case .pet: CGSize(width: 340, height: 600)
        case .quest: CGSize(width: 352, height: 620)
        case .tunes: CGSize(width: 352, height: 410)
        case .icons: CGSize(width: 344, height: 600)
        case .control: CGSize(width: 320, height: 560)
        case .trash: CGSize(width: 300, height: 290)
        case .about: CGSize(width: 290, height: 360)
        case .welcome: CGSize(width: 330, height: 520)
        case .mail: CGSize(width: 344, height: 560)
        case .prompt: CGSize(width: 340, height: 400)
        case .store: CGSize(width: 344, height: 600)
        case .fame: CGSize(width: 344, height: 600)
        case .camera: CGSize(width: 344, height: 600)
        case .navigator: CGSize(width: 360, height: 640)
        case .pinball: CGSize(width: 344, height: 640)
        case .folder: CGSize(width: 320, height: 330)
        }
    }

    var minSize: CGSize {
        switch self {
        case .notepad, .disk, .trash, .prompt, .folder: CGSize(width: 200, height: 170)
        case .navigator: CGSize(width: 280, height: 360)
        default: size
        }
    }

    /// Games: nothing should pop up over them uninvited while they are in front.
    var isGame: Bool { [.bugs, .snake, .pinball, .dialup, .sectors, .defrag, .quest].contains(self) }

    var resizable: Bool { [.notepad, .disk, .trash, .prompt, .navigator, .folder].contains(self) }
    /// Programs that open files may have several windows (folders: one each); everything else is one of a kind.
    var multiple: Bool { [.notepad, .paint, .quest, .tunes, .folder].contains(self) }
}

final class WindowModel: ObservableObject, Identifiable {
    let id = UUID()
    let kind: AppKind
    @Published var frame: CGRect
    @Published var title: String
    @Published var minimized = false
    @Published var maximized = false
    @Published var isActive = false
    @Published var z = 0
    var restoreFrame: CGRect?
    var keyboardFrame: CGRect?
    /// File the window was opened with (Notepad, Paint).
    var fileID: UUID?
    /// When set, the close box asks the app first (e.g. "Save changes?").
    var onCloseRequest: (() -> Void)?
    /// Editors set this while they hold unsaved work, so Restart and Shut Down can warn.
    var unsaved = false

    /// The title bar and taskbar picture: a folder window shows its own folder's.
    var icon: [String] {
        if kind == .folder, let id = fileID, let f = Folders.shared.folder(id) { return f.icon }
        return kind.icon
    }

    init(kind: AppKind, frame: CGRect, fileID: UUID?) {
        self.kind = kind
        self.frame = frame
        self.fileID = fileID
        self.title = kind.title
    }
}

final class DesktopModel: ObservableObject {
    @Published private(set) var windows: [WindowModel] = []
    @Published var startOpen = false { didSet { if !startOpen { popout = nil } } }
    /// The Games or Create menu, popped out beside the Halcyon menu.
    @Published var popout: MenuGroup?
    @Published var shutdownAsked = false
    /// "These windows have unsaved changes" before a restart or shut down.
    @Published var powerDialog: DialogSpec?
    /// The rare joke crash screen (and its catch-the-bits game) is showing.
    @Published var hiccup = false
    /// The hiccups pay their bits only when they really happen, not when asked for with HICCUP.
    var hiccupPays = true
    /// Usable area in screen points (inside the safe area, above the taskbar).
    var bounds = CGRect(x: 0, y: 50, width: 390, height: 700)
    private var zCounter = 0
    let booted = Date()
    var onPower: ((PowerAction) -> Void)?

    enum PowerAction { case shutDown, restart }

    init() {
        let nc = NotificationCenter.default
        nc.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification, object: nil, queue: .main) { [weak self] n in
            guard let r = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            self?.keyboard(top: r.minY)
        }
        nc.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
            self?.keyboardHidden()
        }
    }

    var active: WindowModel? { windows.filter { !$0.minimized }.max { $0.z < $1.z } }

    @discardableResult
    func open(_ kind: AppKind, file: UUID? = nil) -> WindowModel {
        startOpen = false
        if let f = file, let w = windows.first(where: { $0.fileID == f && $0.kind == kind }) { focus(w); return w }
        if !kind.multiple, let w = windows.first(where: { $0.kind == kind }) { focus(w); return w }
        let size = CGSize(width: min(kind.size.width, bounds.width - 8), height: min(kind.size.height, bounds.height - 8))
        let k = CGFloat(windows.filter { !$0.minimized }.count % 5)
        let x = bounds.midX - size.width / 2 + (k - 1) * 14
        let y = bounds.minY + 12 + k * 22
        var r = CGRect(origin: CGPoint(x: x, y: y), size: size)
        r.origin.x = min(max(bounds.minX + 2, r.minX), bounds.maxX - size.width - 2)
        r.origin.y = min(max(bounds.minY + 2, r.minY), bounds.maxY - size.height - 2)
        r.origin = CGPoint(x: UI.snap(r.minX), y: UI.snap(r.minY))
        let w = WindowModel(kind: kind, frame: r, fileID: file)
        windows.append(w)
        focus(w)
        if windows.count >= 8 { Awards.earn("busy-desk") }
        Sound.shared.play(.open)
        maybeHiccup(kind)
        return w
    }

    /// Once in a long while (never in the first days, at most once a week) opening a
    /// program gives Halcyon the hiccups. Nothing is lost; it's a mini game.
    private func maybeHiccup(_ kind: AppKind) {
        let d = UserDefaults.standard
        let today = Daily.shared.today
        guard !hiccup, Daily.shared.visits >= 3, ![.control, .about, .welcome, .prompt, .folder].contains(kind),
              today - d.integer(forKey: "hiccupDay") >= 7, Int.random(in: 0..<60) == 0 else { return }
        d.set(today, forKey: "hiccupDay")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { self.hiccupPays = true; self.hiccup = true }
    }

    func focus(_ w: WindowModel) {
        startOpen = false
        if w.minimized { w.minimized = false }
        if w.isActive && w.z == zCounter { return }
        zCounter += 1
        w.z = zCounter
        for o in windows where o.isActive && o !== w { o.isActive = false }
        w.isActive = true
    }

    func requestClose(_ w: WindowModel) {
        if let ask = w.onCloseRequest { focus(w); ask() } else { close(w) }
    }

    func close(_ w: WindowModel) {
        windows.removeAll { $0 === w }
        Quake.shared.forget(w.id)
        Sound.shared.play(.close)
        if let next = active { focus(next) }
    }

    func minimize(_ w: WindowModel) {
        w.minimized = true
        w.isActive = false
        Sound.shared.play(.minimize)
        if let next = active { focus(next) }
    }

    func toggleMaximize(_ w: WindowModel) {
        guard w.kind.resizable else { return }
        if w.maximized, let r = w.restoreFrame {
            w.frame = r
            w.maximized = false
        } else {
            w.restoreFrame = w.frame
            w.frame = bounds
            w.maximized = true
        }
        Sound.shared.play(.click)
    }

    /// Taskbar button: restore, bring forward, or tuck away.
    func taskbarTap(_ w: WindowModel) {
        if w.minimized || !w.isActive { focus(w) } else { minimize(w) }
    }

    func closeAll() { windows.removeAll(); zCounter = 0; Quake.shared.reset() }

    /// Restart / Shut Down: go straight ahead, or first warn about windows with unsaved work.
    func requestPower(_ action: PowerAction) {
        let unsaved = windows.filter(\.unsaved)
        guard !unsaved.isEmpty else { onPower?(action); return }
        let list = unsaved.map { "\u{2022} " + $0.title.replacingOccurrences(of: "*", with: "") }.joined(separator: "\n")
        powerDialog = DialogSpec(title: T("Unsaved Changes"),
                                 message: T("These windows have unsaved changes:\n{0}\n\nGo back and save them?", list),
                                 buttons: [T("Go Back"), T("Discard")]) { [weak self] i, _ in
            guard let self else { return }
            if i == 0 { if let w = unsaved.first { self.focus(w) } } else { self.onPower?(action) }
        }
    }

    /// Keeps the frame on screen with at least part of the title bar reachable.
    func clamp(_ r: CGRect) -> CGRect {
        var r = r
        r.origin.x = min(max(r.minX, bounds.minX - r.width + 70), bounds.maxX - 70)
        r.origin.y = min(max(r.minY, bounds.minY), bounds.maxY - UI.titleHeight)
        return CGRect(x: UI.snap(r.minX), y: UI.snap(r.minY), width: UI.snap(r.width), height: UI.snap(r.height))
    }

    // MARK: keyboard — lift the window you are typing in above the keyboard

    private func keyboard(top: CGFloat) {
        guard top < bounds.maxY + 200, let w = active else { return }
        let limit = top - 6
        guard w.frame.maxY > limit else { return }
        if w.keyboardFrame == nil { w.keyboardFrame = w.frame }
        var r = w.frame
        r.origin.y = max(bounds.minY, limit - r.height)
        if r.maxY > limit && w.kind.resizable { r.size.height = max(140, limit - r.minY) }
        withAnimation(.easeOut(duration: 0.2)) { w.frame = r }
    }

    private func keyboardHidden() {
        for w in windows {
            if let r = w.keyboardFrame {
                withAnimation(.easeOut(duration: 0.2)) { w.frame = r }
                w.keyboardFrame = nil
            }
        }
    }
}
