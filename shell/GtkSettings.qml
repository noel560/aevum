import QtQuick
import Quickshell
import Quickshell.Io

// Hands the look of the session to GTK programs (Firefox among them), which read it from their own
// settings: the buttons of the title bar they draw themselves, the icons and the cursor. Under Plasma
// kded6 does this (kde-gtk-config), which does not run here; without it GTK's own default counts, a
// title bar with a close button only. Running programs follow at once.
// The theme (theme/gtk) and the color scheme go with the light and dark mode; aevum-gtk keeps what was
// there before and gives it back after the session.
Scope {
    id: root
    readonly property string buttons: WindowLook.buttonSide === "left" ? "close,maximize,minimize:" : ":minimize,maximize,close"
    onButtonsChanged: if (started) apply()
    property bool started: false
    Component.onCompleted: {
        started = true
        apply()
        look()
    }

    function apply() {
        writer.running = false
        writer.command = ["sh", "-c",
            'gsettings set org.gnome.desktop.wm.preferences button-layout "$1"; '
            + 'icons="$(kreadconfig6 --file kdeglobals --group Icons --key Theme)"; '
            + 'cursor="$(kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme)"; '
            + '[ -z "$icons" ] || gsettings set org.gnome.desktop.interface icon-theme "$icons"; '
            + '[ -z "$cursor" ] || gsettings set org.gnome.desktop.interface cursor-theme "$cursor"',
            "sh", buttons]
        writer.running = true
    }
    Process { id: writer }

    readonly property string mode: Theme.dark ? "dark" : "light"
    onModeChanged: if (started) look()
    // One after the other: a run is never cut off, it has the old values to keep.
    function look() {
        if (!themer.running) {
            themer.mode = mode
            themer.running = true
        }
    }
    Process {
        id: themer
        property string mode
        command: [Quickshell.env("AEVUM_GTK_HELPER") || "/usr/local/lib/aevum/aevum-gtk", "look", mode]
        onExited: if (mode !== root.mode) root.look()
    }
}
