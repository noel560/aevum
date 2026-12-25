//@ pragma AppId org.aevum.files
//@ pragma RespectSystemStyle
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import "files"
import "settings"

// Files, our file manager (design/files.html). One process per window; started by
// "aevum-files window [folder]" (tools/files), which passes the folder in AEVUM_FILES_PATH.
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    FilesWindow {
        id: files
        start: Quickshell.env("AEVUM_FILES_PATH") ?? ""
        // "Show in folder" of several files, and of their properties (tools/files manager.rs).
        startSelect: (Quickshell.env("AEVUM_FILES_SELECT") ?? "").split("\n").filter(p => p)
        detailsAsked: Quickshell.env("AEVUM_FILES_DETAILS") === "1"
    }

    // qs ipc --pid <pid> call fajlok …: for testing.
    IpcHandler {
        target: "fajlok"
        function go(path: string): void { files.go(path) }
        function search(text: string): void { files.setSearch(text) }
        function view(value: string): void { files.setView(value) }
        function sort(key: string): void { files.sortBy(key) }
        function hidden(): void { files.toggleHidden() }
        function select(name: string): void {
            const index = files.shown.findIndex(e => e.n === name)
            if (index !== -1)
                files.select(index, Qt.ControlModifier)
        }
        function menu(kind: string): void {
            const at = Qt.point(files.width * .45, files.height * .45)
            if (kind === "item" && files.currentIndex >= 0)
                files.itemMenu(files.shown[files.currentIndex], at)
            else if (kind === "more")
                files.moreMenu(files.width - 60, 50)
            else
                files.backgroundMenu(at)
        }
        function zoom(delta: int): void { files.setZoom(delta) }
        // Changes, as the keys and menus do them.
        function copy(): void { files.actions.copy(files.selectedPaths(), false) }
        function cut(): void { files.actions.copy(files.selectedPaths(), true) }
        function paste(): void { files.actions.paste(files.path) }
        function remove(permanent: bool): void { files.deleteSelection(permanent) }
        function undo(): void { files.actions.undo() }
        // As if typed into the name field and Enter pressed.
        function name(text: string): void {
            const entry = files.shown.find(e => e.p === files.renaming)
            files.renaming = ""
            files.actions.rename(entry, text)
        }
        function rename(): void { if (files.currentIndex >= 0) files.startRename(files.shown[files.currentIndex]) }
        function create(folder: bool): void { files.actions.create(folder) }
        function restore(): void { files.actions.restore(files.selectedPaths()) }
        // As a double click (or Enter) on the selection: archives are unpacked.
        function open(): void { files.openSelection() }
        function empty(): void { files.actions.askEmpty() }
        function answer(choice: string, all: bool): void { files.actions.ops.answer(choice, all) }
        function confirm(): void { Confirm.accept() }
        function stop(): void { const job = files.actions.ops.jobs[0]; if (job) files.actions.ops.cancel(job) }
        function clear(): void { files.clearSelection() }
        // What the window shows: names (selected ones with *), the question, the jobs, undo.
        function state(): string {
            return JSON.stringify({
                path: files.path,
                status: files.folderStatus,
                details: files.showDetails,
                names: files.shown.map(e => (files.chosen[e.p] ? "*" : "") + e.n),
                renaming: files.renaming,
                clipboard: files.actions.clipboard.paths,
                cut: files.actions.clipboard.cut,
                question: files.actions.ops.question ? files.actions.ops.question.info.ask : null,
                confirm: Confirm.request ? Confirm.request.title : null,
                jobs: files.actions.ops.jobs.length,
                undo: files.actions.undoStack.map(e => e.text || "(silent)"),
                offered: files.actions.offered ? files.actions.offered.text : null,
                trash: files.trashCount,
                message: files.toastMessage
            })
        }
        // Network places and phones: an address, or the form for one.
        function connect(address: string, keep: bool): void { files.connectTo(address, keep) }
        function server(text: string): void { files.askServer(text) }
        // The "Log in…" button of a closed network folder.
        function login(): void { if (files.remote) files.logIn(files.remote.url) }
        function details(): void { files.toggleDetails() }
        // The drives of the sidebar, and opening one by its device (an encrypted one asks).
        function drives(): string { return JSON.stringify(files.drives.list) }
        function drive(device: string): void {
            const found = files.drives.list.find(d => d.device === device)
            if (found) files.openDrive(found)
        }
        function eject(device: string): void {
            const found = files.drives.list.find(d => d.device === device)
            if (found) files.drives.eject(found)
        }
        function unlockStage(): string { return files.unlocker.stage + "|" + files.unlocker.message }
        function remember(on: bool): void { files.unlocker.setRemember(on) }
        function saved(): string { return JSON.stringify(files.drives.saved) }
        function forgetDrive(device: string): void {
            const found = files.drives.list.find(d => d.device === device)
            if (found) files.drives.forgetPassword(found)
        }
        // The details panel: its rows, running as a program, a permission (6 owner, 3 group, 0 others).
        function detailRows(): string { return JSON.stringify(files.detailsPanel.rows.map(r => r.label + ": " + r.value)) }
        function advanced(): void { files.detailsPanel.advanced = !files.detailsPanel.advanced }
        function runnable(on: bool): void { files.detailsPanel.setRunnable(on) }
        function permission(shift: int, level: string): void {
            const panel = files.detailsPanel
            panel.setMode(panel.withLevel(panel.details.mode, shift, level, panel.entry.d))
        }
        // Tabs: a new one at a folder, showing and closing one by its index, their folders.
        function tab(path: string): void { files.newTab(path || files.path) }
        function showTab(index: int): void { files.showTab(index) }
        function closeTab(index: int): void { files.closeTab(index) }
        function tabs(): string { return JSON.stringify({ at: files.tabIndex, paths: files.tabs.map(t => t.current) }) }
        // Quick look: of the current file, a step, closing; what it shows.
        function look(): void { if (files.currentIndex >= 0) files.quickLook(files.shown[files.currentIndex]) }
        function lookStep(delta: int): void { files.quickLookItem.step(delta) }
        function lookClose(): void { files.quickLookItem.close() }
        function lookState(): string {
            const q = files.quickLookItem
            return JSON.stringify({ open: q.open, name: q.entry?.n ?? "", kind: q.kind, index: q.index, app: q.app, text: q.previewText.length })
        }
        // The item with the keyboard focus.
        function focused(): string { return String(files.contentItem.Window.activeFocusItem) + " active: " + files.contentItem.Window.active }
        // The list of shortcuts: opening, and whether it is open.
        function keys(): void { files.showKeys() }
        function keysOpen(): bool { return files.keysDialog.open }
        function back(): void { files.history.back() }
        function forward(): void { files.history.forward() }
        function maximize(): void { files.maximized = !files.maximized }
        function style(value: string): void { WindowLook.setStyle(value) }
        function mode(value: string): void { Theme.setDark(value === "dark") }
    }
}
