import SwiftUI

struct NotepadView: View {
    let win: WindowModel
    @EnvironmentObject var desk: DesktopModel
    @ObservedObject private var disk = Disk.shared
    @State private var text = ""
    @State private var fileID: UUID?
    @State private var name = "UNTITLED.TXT"
    @State private var dirty = false
    @State private var loaded = false
    /// The file's text as last read from or written to the disk, to spot changes made elsewhere.
    @State private var base = ""
    @State private var syncing = false
    @State private var big = false
    @State private var dialog: DialogSpec?
    @State private var picker: PickerSpec?
    @FocusState private var focused: Bool

    var body: some View {
        MenuHost(menus: menus) {
            TextEditor(text: $text)
                .font(.halcyon(big ? 1.5 : 1))
                .foregroundStyle(UI.ink)
                .tint(UI.teal)
                .scrollContentBackground(.hidden)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focused)
                .padding(UI.px * 2)
                .bevel(.sunken, fill: UI.paper)
        }
        .dialog($dialog)
        .filePicker($picker)
        .onAppear(perform: load)
        .onChange(of: disk.file(fileID)?.name) { _, renamed in
            if let n = renamed, n != name { name = n; updateTitle() }
        }
        .onChange(of: text) {
            guard loaded else { return }
            if syncing { syncing = false; return }
            if !dirty { dirty = true; updateTitle() }
        }
        // The file changed on the disk while open (the pet adds its daily note to its own file).
        .onChange(of: disk.file(fileID)?.text) { _, latest in
            guard let latest, latest != base else { return }
            if !dirty {
                if latest != text { syncing = true; text = latest }
            } else if latest.hasPrefix(base) {
                // Keep the user's unsaved typing and the new note.
                text += latest.dropFirst(base.count)
            }
            base = latest
        }
        .onChange(of: focused) { if focused { desk.focus(win) } }
    }

    private var menus: [MenuSpec] {
        [
            MenuSpec(title: T("File"), items: [
                MenuItem(title: T("New")) { askToSave { newFile() } },
                MenuItem(title: T("Open\u{2026}")) { askToSave { openPicker() } },
                MenuItem(title: T("Save")) { save() },
                MenuItem(title: T("Save As\u{2026}")) { saveAs() },
                .divider,
                MenuItem(title: T("Close")) { desk.requestClose(win) },
            ]),
            MenuSpec(title: T("Edit"), items: [
                MenuItem(title: T("Time/Date")) { text += Self.stamp() },
                MenuItem(title: T("Clear All")) { text = "" },
            ]),
            MenuSpec(title: T("View"), items: [
                MenuItem(title: T("Large Font"), checked: big) { big.toggle() },
                MenuItem(title: T("Hide Keyboard"), enabled: focused) { focused = false },
            ]),
        ]
    }

    private static func stamp() -> String {
        formatDate(Date(), "hmmayMd")
    }

    private func load() {
        win.onCloseRequest = { askToSave { desk.close(win) } }
        if let f = disk.file(win.fileID) {
            fileID = f.id
            name = f.name
            text = f.text
            base = f.text
        }
        updateTitle()
        DispatchQueue.main.async { loaded = true }
    }

    private func updateTitle() {
        win.unsaved = dirty
        win.title = "\(name)\(dirty ? "*" : "") - \(T("Notepad"))"
    }

    private func newFile() {
        loaded = false
        fileID = nil
        win.fileID = nil
        name = "UNTITLED.TXT"
        text = ""
        dirty = false
        updateTitle()
        DispatchQueue.main.async { loaded = true }
    }

    private func openPicker() {
        picker = PickerSpec(title: T("Open"), kind: .text) { id in
            guard let f = disk.file(id) else { return }
            loaded = false
            fileID = f.id
            win.fileID = f.id
            name = f.name
            text = f.text
            base = f.text
            dirty = false
            updateTitle()
            DispatchQueue.main.async { loaded = true }
        }
    }

    /// Runs `then` once the user has decided what to do with unsaved text.
    private func askToSave(then: @escaping () -> Void) {
        // Only an untitled note that is still empty can close without asking.
        guard dirty && !(text.isEmpty && fileID == nil) else { then(); return }
        dialog = DialogSpec(title: T("Notepad"), message: T("The text in {0} has changed.\n\nSave the changes?", name),
                            buttons: [T("Yes"), T("No"), T("Cancel")]) { i, _ in
            switch i {
            case 0: save(then: then)
            case 1: then()
            default: break
            }
        }
    }

    private func save(then: (() -> Void)? = nil) {
        guard let id = fileID, var f = disk.file(id), !f.trashed else { saveAs(then: then); return }
        f.text = text
        base = text
        disk.write(f)
        dirty = false
        updateTitle()
        Sound.shared.play(.seek)
        then?()
    }

    private func saveAs(then: (() -> Void)? = nil) {
        dialog = DialogSpec(title: T("Save As"), message: T("File name (8 letters or fewer):"), icon: PixelArt.textFile,
                            field: name == "UNTITLED.TXT" ? "" : String(name.prefix { $0 != "." }),
                            buttons: [T("Save"), T("Cancel")]) { i, raw in
            guard i == 0 else { return }
            guard let n = Disk.dosName(raw, ext: "TXT") else {
                DispatchQueue.main.async {
                    dialog = DialogSpec(title: T("Save As"), message: T("Please type a name using letters and numbers."))
                }
                return
            }
            DispatchQueue.main.async {
                disk.confirmSave(n, current: fileID, window: win, in: desk, ask: { dialog = $0 }) {
                    var f = DiskFile.saving(n, kind: .text, on: disk)
                    f.text = text
                    base = text
                    disk.write(f)
                    fileID = f.id
                    win.fileID = f.id
                    name = n
                    dirty = false
                    updateTitle()
                    Sound.shared.play(.seek)
                    then?()
                }
            }
        }
    }
}
