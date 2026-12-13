//@ pragma AppId org.aevum.files
//@ pragma RespectSystemStyle
import QtQuick
import Quickshell
import Quickshell.Io
import "files"

// Files, our file manager (design/files.html). One process per window; started by
// "aevum-files window [folder]" (tools/files), which passes the folder in AEVUM_FILES_PATH.
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    FilesWindow {
        id: files
        start: Quickshell.env("AEVUM_FILES_PATH") ?? ""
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
        function back(): void { files.history.back() }
        function forward(): void { files.history.forward() }
        function maximize(): void { files.maximized = !files.maximized }
        function style(value: string): void { WindowLook.setStyle(value) }
        function mode(value: string): void { Theme.setDark(value === "dark") }
    }
}
