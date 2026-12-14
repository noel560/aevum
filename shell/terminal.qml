//@ pragma AppId org.aevum.terminal
//@ pragma RespectSystemStyle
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
        function shot(path: string): void { terminal.view.grabToImage(r => r.saveToFile(path)) }
    }
}
