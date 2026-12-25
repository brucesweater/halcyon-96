import SwiftUI

/// A folder on the desktop. It holds programs; documents live on drive C:.
struct DeskFolder: Codable, Identifiable, Equatable {
    var id = UUID()
    /// nil until renamed, so the starter folders follow the language.
    var name: String?
    /// AppKind raw values, in the order the folder window shows them.
    var items: [String]
    /// The picture on the folder: "games", "create" or "" for a plain one.
    var badge = ""

    var kinds: [AppKind] { items.compactMap(AppKind.init(rawValue:)) }
    var title: String { name ?? (badge == "games" ? T("Games") : badge == "create" ? T("Create") : T("New Folder")) }
    var icon: [String] { badge == "games" ? PixelArt.folderGames : badge == "create" ? PixelArt.folderCreate : PixelArt.folder }
}

/// Something on the desktop: a program or one of the folders.
enum DeskItem: Hashable {
    case app(AppKind)
    case folder(UUID)

    /// Its key in Prefs.iconSlots and Quake.
    var key: String {
        switch self {
        case .app(let k): k.rawValue
        case .folder(let id): "folder:" + id.uuidString
        }
    }
}

/// A program dragged out of a folder window, while the finger is down (desk coordinates).
struct FolderCarry: Equatable {
    let kind: AppKind
    let from: UUID
    var at: CGPoint
}

/// Where a program from a folder window was let go. The desktop decides where it lands.
struct FolderDrop {
    let kind: AppKind
    let from: UUID
    let at: CGPoint
}

/// The desktop's folders: Games and Create to start with, more with New Folder.
final class Folders: ObservableObject {
    static let shared = Folders()
    /// Posted with a FolderDrop when a program is let go outside its folder window.
    static let dropped = Notification.Name("HalcyonFolderDrop")
    /// Posted just before the folders change, so the desktop can pin every icon's spot first.
    static let willChange = Notification.Name("HalcyonFoldersWillChange")
    /// The Trash stays on the desktop.
    static let pinned: Set<AppKind> = [.trash]

    @Published private(set) var list: [DeskFolder] = []
    private let d = UserDefaults.standard

    private init() {
        if let data = d.data(forKey: "folders"), let saved = try? JSONDecoder().decode([DeskFolder].self, from: data) {
            list = saved
        } else {
            // The first time: tidy the games and the making programs into starter folders and lay
            // the desktop out afresh, so no holes are left where they were.
            list = [DeskFolder(items: ["defrag", "bugs", "dialup", "sectors", "snake", "pinball"], badge: "games"),
                    DeskFolder(items: ["paint", "camera", "tunes", "icons", "quest"], badge: "create")]
            Prefs.shared.iconSlots = [:]
            save()
        }
    }

    func folder(_ id: UUID) -> DeskFolder? { list.first { $0.id == id } }

    /// Puts a program into a folder, taking it out of any other.
    func move(_ k: AppKind, into id: UUID) {
        guard !Self.pinned.contains(k), list.contains(where: { $0.id == id }) else { return }
        NotificationCenter.default.post(name: Self.willChange, object: nil)
        for i in list.indices { list[i].items.removeAll { $0 == k.rawValue } }
        if let i = list.firstIndex(where: { $0.id == id }) { list[i].items.append(k.rawValue) }
        save()
    }

    /// Back on the desktop.
    func takeOut(_ k: AppKind) {
        for i in list.indices { list[i].items.removeAll { $0 == k.rawValue } }
        save()
    }

    func create() -> UUID {
        let f = DeskFolder(items: [])
        list.append(f)
        save()
        return f.id
    }

    func rename(_ id: UUID, to raw: String) {
        let n = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty, let i = list.firstIndex(where: { $0.id == id }) else { return }
        list[i].name = String(n.prefix(24))
        save()
    }

    /// The programs inside go back on the desktop; nothing is lost.
    func delete(_ id: UUID) {
        NotificationCenter.default.post(name: Self.willChange, object: nil)
        list.removeAll { $0.id == id }
        Quake.shared.pickUp(DeskItem.folder(id).key)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(list) { d.set(data, forKey: "folders") }
    }
}

/// The program being dragged out of a folder window. Kept apart from Folders so the whole
/// desktop doesn't redraw on every move of the finger.
final class FolderDrag: ObservableObject {
    static let shared = FolderDrag()
    @Published var carrying: FolderCarry?
}

extension DesktopModel {
    /// A desktop folder's window (one per folder).
    func openFolder(_ id: UUID) {
        let w = open(.folder, file: id)
        w.title = Folders.shared.folder(id)?.title ?? AppKind.folder.title
    }
}

/// A folder's window: its programs as icons. Tap one to open it; drag one out onto the
/// desktop, or onto another folder, to move it.
struct FolderView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var folders = Folders.shared
    @ObservedObject private var drag = FolderDrag.shared
    @State private var dialog: DialogSpec?
    /// True while a program is being dragged; SwiftUI resets it even when the drag is cancelled.
    @GestureState private var dragging = false

    private var folder: DeskFolder? { win.fileID.flatMap(folders.folder) }

    var body: some View {
        MenuHost(menus: [MenuSpec(title: T("File"), items: [
            MenuItem(title: T("New Folder")) { newFolder() },
            MenuItem(title: T("Rename\u{2026}")) { rename() },
            .divider,
            MenuItem(title: T("Delete Folder")) { delete() },
        ])]) {
            VStack(spacing: 4) {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 2)], spacing: 10) {
                        ForEach(folder?.kinds ?? [], id: \.self) { k in cell(k) }
                    }
                    .padding(6)
                    if folder?.items.isEmpty ?? true {
                        Text(T("This folder is empty.\nDrag programs here from the desktop."))
                            .font(.halcyon()).foregroundStyle(UI.shadow)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            .padding(16)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .bevel(.sunken, fill: UI.paper)

                let n = folder?.items.count ?? 0
                Text(n == 1 ? T("1 program") : T("{0} programs", n))
                    .font(.halcyon()).foregroundStyle(UI.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4).frame(height: 20).bevel(.thinSunken)
            }
            .padding(4)
        }
        .dialog($dialog)
        // A cancelled drag never reaches onEnded: drop the ghost icon anyway.
        .onChange(of: dragging) { _, on in if !on && drag.carrying != nil { drag.carrying = nil } }
        .onDisappear { if drag.carrying != nil { drag.carrying = nil } }
        .onChange(of: folder?.title) { _, t in if let t { win.title = t } }
    }

    private func cell(_ k: AppKind) -> some View {
        VStack(spacing: 4) {
            Sprite(rows: k.icon, pixel: UI.px * 2)
            Text(k.title)
                .font(.halcyon()).foregroundStyle(UI.ink)
                .multilineTextAlignment(.center).lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 88)
        .opacity(drag.carrying?.kind == k ? 0.35 : 1)
        .contentShape(Rectangle())
        .onTapGesture { Haptics.tap(); desk.open(k) }
        .gesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .named("desk"))
                .updating($dragging) { _, on, _ in on = true }
                .onChanged { g in
                    guard let id = folder?.id else { return }
                    if drag.carrying == nil { Haptics.pickUp() }
                    drag.carrying = FolderCarry(kind: k, from: id, at: g.location)
                }
                .onEnded { g in
                    drag.carrying = nil
                    guard let id = folder?.id else { return }
                    Haptics.drop()
                    // Let go inside this window: it stays put.
                    if win.frame.contains(g.location) { return }
                    NotificationCenter.default.post(name: Folders.dropped, object: FolderDrop(kind: k, from: id, at: g.location))
                }
        )
    }

    private func newFolder() {
        let id = folders.create()
        desk.openFolder(id)
    }

    private func rename() {
        guard let f = folder else { return }
        dialog = DialogSpec(title: T("Rename"), message: T("New name for {0}:", f.title), icon: f.icon,
                            field: f.title, capitals: false, buttons: [T("OK"), T("Cancel")]) { i, raw in
            if i == 0 { folders.rename(f.id, to: raw) }
        }
    }

    private func delete() {
        guard let f = folder else { return }
        let gone = { folders.delete(f.id); desk.close(win) }
        if f.items.isEmpty { gone(); return }
        dialog = DialogSpec(title: T("Delete Folder"), message: T("Delete {0}? The programs in it go back on the desktop.", f.title),
                            icon: f.icon, buttons: [T("Delete"), T("Cancel")]) { i, _ in if i == 0 { gone() } }
    }
}

/// The program being dragged out of a folder window, under the finger, above every window.
struct FolderGhost: View {
    let cellWidth: CGFloat
    @ObservedObject private var drag = FolderDrag.shared

    var body: some View {
        if let c = drag.carrying {
            DesktopIcon(title: c.kind.title, sprite: c.kind.icon, selected: true)
                .frame(width: cellWidth + 6)
                .position(c.at)
                .allowsHitTesting(false)
        }
    }
}
