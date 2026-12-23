pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Whether this system can be updated and restored from the desktop: what the Update page, the
// commands of search and the Store's link to the page go by.
Singleton {
    id: root

    // For trying it with stand-ins: they are run as they are, without pkexec.
    readonly property string testUpdate: Quickshell.env("AEVUM_UPDATE_HELPER") || ""
    readonly property string testRestore: Quickshell.env("AEVUM_RESTORE_HELPER") || ""
    readonly property string updateHelper: testUpdate || "/usr/local/lib/aevum/aevum-update"
    readonly property string restoreHelper: testRestore || "/usr/local/lib/aevum/aevum-restore"

    // False until the answer is in (known).
    property bool available: false
    property bool known: false

    // The helpers are installed (install-backup.sh) and / is on Aevum's Btrfs layout: @, or
    // started from a backup, where / is an overlay and only the kernel command line tells.
    Process {
        running: true
        command: ["sh", "-c",
            '[ -n "$2" ] || case "$(findmnt -nro FSROOT -t btrfs --mountpoint /)" in /@*) ;; '
            + '*) grep -qE "rootflags=([^ ]*,)?subvol=/?@snapshots/[0-9]+/snapshot" /proc/cmdline || exit 1;; esac; '
            + '[ -x "$0" ] && [ -x "$1" ]',
            root.updateHelper, root.restoreHelper, root.testUpdate]
        onExited: code => {
            root.available = code === 0
            root.known = true
        }
    }
}
