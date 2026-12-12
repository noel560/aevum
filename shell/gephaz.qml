//@ pragma AppId org.aevum.settings
//@ pragma RespectSystemStyle
//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import "settings"

// Aevum Settings. A process separate from the shell, so a failure in it does not
// drag the desktop down. One instance runs (org.aevum.settings.desktop).
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    SettingsWindow {}

    // qs -p shell/gephaz.qml ipc call gephaz …: for testing.
    IpcHandler {
        target: "gephaz"
        function mode(value: string): void { Theme.setDark(value === "dark") }
        function wallpaper(value: string): void { Config.setWallpaper(value) }
    }
}
