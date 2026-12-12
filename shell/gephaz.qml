//@ pragma AppId org.aevum.settings
//@ pragma RespectSystemStyle
//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import "settings"

// A gépház (az Aevum saját beállításai). A shelltől külön folyamat, hogy egy hibája ne
// rántsa magával az asztalt. Egy példány fut (org.aevum.settings.desktop).
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    SettingsWindow {}

    // qs -p shell/gephaz.qml ipc call gephaz …: próbákhoz.
    IpcHandler {
        target: "gephaz"
        function mode(value: string): void { Theme.setDark(value === "dark") }
        function wallpaper(value: string): void { Config.setWallpaper(value) }
    }
}
