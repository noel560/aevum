import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The cursor theme and KWin's "shake to find" effect. The theme is in kcminputrc, which KWin reads
// (ours is the default, session/defaults/kcminputrc); the themes are listed, added and removed by the
// helper of Files (tools/files/src/cursors.rs).
Scope {
    id: root

    readonly property string defaultTheme: "Aevum-Cursors"
    // { id, name, imported, picture }; empty with a helper too old to tell.
    property var themes: []
    property string theme: defaultTheme
    // Whether this KWin has the effect, and whether it is on.
    property bool canShake: false
    property bool shake: true
    readonly property bool busy: importer.running
    // "": no error; otherwise why the last theme was not added or removed.
    property string failed
    signal added()

    function load() {
        lister.running = true
        reader.running = true
    }

    function setShake(on) {
        shake = on
        // The effect is loaded at the next start by its setting, and now by hand.
        Quickshell.execDetached(["sh", "-c",
            'kwriteconfig6 --file kwinrc --group Plugins --key shakecursorEnabled --type bool "$1"; '
            + 'exec busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects "$2" s shakecursor',
            "sh", String(on), on ? "loadEffect" : "unloadEffect"])
    }

    function setTheme(id) {
        theme = id
        // KWin reads the file again at this old signal of KDE (5: the cursor). GTK programs have a
        // setting of their own; X11 programs take the name from the environment when they start.
        Quickshell.execDetached(["sh", "-c",
            'kwriteconfig6 --file kcminputrc --group Mouse --key cursorTheme -- "$1"; '
            + 'busctl --user emit /KGlobalSettings org.kde.KGlobalSettings notifyChange ii 5 0; '
            + 'gsettings set org.gnome.desktop.interface cursor-theme "$1"; '
            + '[ -z "$XCURSOR_THEME" ] || exec dbus-update-activation-environment --systemd "XCURSOR_THEME=$1"',
            "sh", id])
    }

    function add(path) {
        if (importer.running)
            return
        failed = ""
        importer.command = [FilesApp.helper, "cursor-import", path]
        importer.running = true
    }
    function remove(id) {
        failed = ""
        // Not the one in use.
        if (theme === id)
            setTheme(defaultTheme)
        remover.command = [FilesApp.helper, "cursor-remove", id]
        remover.running = true
    }

    function problem(why) {
        switch (why) {
        case "nocursors": return Tr.i18n("No cursor theme was found in it. Cursors made for Windows (.cur, .ani) cannot be used.")
        case "damaged": return Tr.i18n("This is not a ZIP or tar archive, or it is damaged.")
        case "password": return Tr.i18n("Archives with a password cannot be opened.")
        case "toolarge":
        case "space": return Tr.i18n("It is too large for a cursor theme, or there is not enough free space.")
        case "denied": return Tr.i18n("You are not allowed to read it.")
        default: return Tr.i18n("The cursor theme could not be added.")
        }
    }

    Process {
        id: lister
        command: [FilesApp.helper, "cursor-themes"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                for (const line of text.split("\n")) {
                    try { found.push(JSON.parse(line)) } catch (e) {}
                }
                const own = found.find(t => t.id === root.defaultTheme)
                if (own)
                    own.name = "Aevum"
                // Ours first, then by name.
                root.themes = found.sort((a, b) => (b === own) - (a === own) || a.name.localeCompare(b.name))
            }
        }
    }
    Process {
        id: reader
        command: ["sh", "-c",
            'kreadconfig6 --file kcminputrc --group Mouse --key cursorTheme; '
            + 'busctl --user get-property org.kde.KWin /Effects org.kde.kwin.Effects listOfEffects; '
            + 'busctl --user call org.kde.KWin /Effects org.kde.kwin.Effects isEffectLoaded s shakecursor']
        stdout: StdioCollector {
            onStreamFinished: {
                const [theme, effects, loaded] = text.split("\n")
                root.theme = theme.trim() || root.defaultTheme
                root.canShake = (effects ?? "").includes('"shakecursor"')
                root.shake = (loaded ?? "").trim() === "b true"
            }
        }
    }
    Process {
        id: importer
        stdout: StdioCollector {
            onStreamFinished: {
                let result = {}
                try { result = JSON.parse(text) } catch (e) {}
                if (result.added?.length) {
                    root.setTheme(result.added[0])
                    root.added()
                } else {
                    root.failed = root.problem(result.error)
                }
                lister.running = true
            }
        }
    }
    Process {
        id: remover
        onExited: code => {
            if (code !== 0)
                root.failed = Tr.i18n("The cursor theme could not be removed.")
            lister.running = true
        }
    }
}
