import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// What fills the disks: the space of / (and of the home folder, if that is another file
// system), the pictures and videos, the trash and the downloads.
Scope {
    id: root

    // Bytes. root* and home*: size and used space of the file system.
    property var sizes: ({})
    property bool measured: false
    readonly property bool emptying: emptier.running
    property bool failed: false
    readonly property string downloads: paths.downloads ?? ""
    property var paths: ({})

    // df is quick; measuring the folders can take long.
    function loadDisks() { disks.running = true }
    function load() {
        loadDisks()
        folders.running = true
    }
    function emptyTrash() {
        failed = false
        emptier.running = true
    }

    function read(text) {
        const next = Object.assign({}, sizes), found = Object.assign({}, paths)
        for (const line of text.split("\n")) {
            const [key, ...rest] = line.split(" ")
            const value = rest.join(" ")
            if (key === "downloads")
                found.downloads = value
            else if (key)
                next[key] = Number(value) || 0
        }
        sizes = next
        paths = found
    }

    Process {
        id: disks
        command: ["sh", "-c",
            'set -- $(df -B1 --output=size,used,avail / | tail -n1); echo "rootSize $1"; echo "rootUsed $2"; echo "rootFree $3"; '
            + 'if [ "$(stat -c %d "$HOME")" != "$(stat -c %d /)" ]; then '
            + 'set -- $(df -B1 --output=size,used,avail "$HOME" | tail -n1); echo "homeSize $1"; echo "homeUsed $2"; echo "homeFree $3"; '
            + 'else echo "homeSize 0"; fi']
        stdout: StdioCollector { onStreamFinished: root.read(text) }
    }
    Process {
        id: folders
        command: ["sh", "-c",
            'b() { [ -d "$1" ] && nice du -sxB1 "$1" 2>/dev/null | cut -f1 || echo 0; }; '
            // A user folder that is not set up points at the home folder itself.
            + 'u() { d=$(xdg-user-dir $1 2>/dev/null); [ "$d" != "$HOME" ] && echo "$d"; }; '
            + 'echo "home $(b "$HOME")"; echo "pictures $(b "$(u PICTURES)")"; echo "videos $(b "$(u VIDEOS)")"; '
            + 'd=$(u DOWNLOAD); echo "downloads $d"; echo "downloaded $(b "$d")"; '
            + 't="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"; echo "trash $(b "$t/files")"; '
            + 'echo "trashed $(ls -A "$t/files" 2>/dev/null | wc -l)"']
        stdout: StdioCollector {
            onStreamFinished: {
                root.read(text)
                root.measured = true
            }
        }
    }
    // The trash of the home folder; other drives keep their own.
    Process {
        id: emptier
        command: ["sh", "-c",
            't="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"; s=0; '
            + 'for d in files info expunged; do [ ! -d "$t/$d" ] || find "$t/$d" -mindepth 1 -delete || s=1; done; '
            + 'rm -f "$t/directorysizes"; exit $s']
        onExited: code => {
            root.failed = code !== 0
            root.load()
        }
    }
}
