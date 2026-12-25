//@ pragma AppId org.aevum.chooser
//@ pragma RespectSystemStyle
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import "chooser"

// One file or "Open with" dialog for the desktop portal (tools/portal), a process per request.
// AEVUM_CHOOSER holds the request as JSON. The answer goes into the AEVUM_CHOOSER_RESULT file
// as lines (see tools/portal/src/main.rs); closing without one means cancelled.
ShellRoot {
    id: root
    Component.onCompleted: Quickshell.watchFiles = false

    readonly property var request: JSON.parse(Quickshell.env("AEVUM_CHOOSER") || '{"kind":"open"}')

    FileView {
        id: result
        path: Quickshell.env("AEVUM_CHOOSER_RESULT")
        preload: false
        blockWrites: true
    }
    function answer(lines) {
        if (result.path)
            result.setText(lines.join("\n") + "\n")
        else
            console.log(lines.join("\n"))
        Qt.quit()
    }

    LazyLoader {
        active: root.request.kind !== "apps"
        FileDialog {
            request: root.request
            onAnswered: lines => root.answer(lines)
        }
    }
    LazyLoader {
        active: root.request.kind === "apps"
        AppDialog {
            request: root.request
            onAnswered: lines => root.answer(lines)
        }
    }
}
