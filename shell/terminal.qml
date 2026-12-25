//@ pragma AppId org.aevum.terminal
//@ pragma RespectSystemStyle
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import "terminal"

// Terminal, our terminal in place of Konsole. One process per window, started by
// aevum-terminal (session/), which passes the folder in AEVUM_TERM_DIR and the command in
// AEVUM_TERM_COMMAND (its words separated by \x1f).
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    TerminalWindow {
        id: terminal
        startDir: Quickshell.env("AEVUM_TERM_DIR") ?? ""
        startCommand: (Quickshell.env("AEVUM_TERM_COMMAND") ?? "").split("\x1f").filter(w => w)
    }

    // qs ipc --pid <pid> call terminal …: for testing.
    IpcHandler {
        target: "terminal"
        function state(): string { return JSON.stringify(terminal.state()) }
        // As if typed (\r for Enter).
        function type(text: string): void { terminal.view.session.sendText(text.replace(/\\r/g, "\r")) }
        function schemes(): string { return terminal.view.term.availableColorSchemes.join(",") }
        function scheme(name: string): void { terminal.view.term.colorScheme = name }
        // The mouse as if it were real (through TermView's MouseArea): kind press|move|release|double,
        // at pixel x, y of the terminal, with the left button.
        function mouse(kind: string, x: real, y: real): void {
            const area = terminal.view.mouseArea
            const m = { x: x, y: y, button: Qt.LeftButton, buttons: kind === "release" ? Qt.NoButton : Qt.LeftButton, modifiers: Qt.NoModifier }
            if (kind === "press") area.press(m)
            else if (kind === "move") area.move(m)
            else if (kind === "double") area.doubleClick(m)
            else area.release(m)
        }
        function menu(): void { terminal.contextMenu(terminal.view, Qt.point(200, 150)) }
        function close(): void { terminal.closeWindow() }
        function find(text: string): void { terminal.find.show(); terminal.find.query = text }
        function step(delta: int): void { terminal.find.step(delta) }
        function endFind(): void { terminal.find.close() }
        function settings(): void { terminal.preferences.show() }
        function set(key: string, value: string): void { terminal.prefs.set(key, key === "fontSize" || key === "history" ? Number(value) : value) }
        function more(): void { terminal.moreMenu(Qt.point(terminal.width, 56)) }
        function tab(index: int): void { terminal.showTab(index) }
        function shot(path: string): void { terminal.view.grabToImage(r => r.saveToFile(path)) }
    }
}
