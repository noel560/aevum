//@ pragma AppId org.aevum.polkit
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Services.Polkit

// Aevum's password agent (polkit agent). A process separate from the shell (aevum-polkit.service),
// so that a shell failure or reload does not interrupt an authorization request. If it cannot
// register as an agent, it exits with an error: the service then starts KDE's agent.
ShellRoot {
    // Do not reload on save: a request in progress would be lost.
    Component.onCompleted: Quickshell.watchFiles = false

    PolkitAgent { id: agent }

    Timer {
        interval: 3000
        running: true
        onTriggered: if (!agent.isRegistered) {
            console.error("The polkit agent could not register.")
            Qt.exit(1)
        }
    }

    PolkitDialog { flow: agent.isActive ? agent.flow : null }
}
