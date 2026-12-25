//@ pragma AppId org.aevum.settings
//@ pragma RespectSystemStyle
//@ pragma UseQApplication
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import "settings"

// Aevum Settings. A process separate from the shell, so a failure in it does not
// drag the desktop down. One instance runs (org.aevum.settings.desktop).
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    SettingsWindow { id: settings }

    // Which page to show, left by the shell's menus (SettingsApp.open). Emptied after reading.
    FileView {
        id: request
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/aevum-settings-page"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const page = text().trim()
            if (!page)
                return
            settings.show(page)
            setText("")
        }
        // Has to be created, otherwise there is nothing to watch.
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                setText("")
        }
    }

    // qs -p shell/gephaz.qml ipc call gephaz …: for testing.
    IpcHandler {
        target: "gephaz"
        function page(id: string): void { settings.show(id) }
        function setting(id: string): void { settings.openSetting(id) }
        function search(text: string): void { settings.search(text) }
        function style(value: string): void { WindowLook.setStyle(value) }
        function back(): void { settings.history.back() }
        function forward(): void { settings.history.forward() }
        function buttons(side: string): void { WindowLook.setButtonSide(side) }
        function minimize(): void { settings.minimized = true }
        function maximize(): void { settings.maximized = !settings.maximized }
        function mode(value: string): void { Theme.setDark(value === "dark") }
        function wallpaper(value: string): void { Config.setWallpaper(value) }
        // Test bench: applies a ready-made layout from JSON, like a click on its card.
        function layout(json: string): void { Config.setLayout(JSON.parse(json)) }
    }
}
