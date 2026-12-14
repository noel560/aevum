import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "files.js" as Files

// The drives of the sidebar (lsblk), read again when UDisks reports a change. Mounting and
// safe removal with udisksctl; a password, when needed, is asked by our polkit agent. An
// encrypted drive is unlocked by UnlockDialog (the helper's unlock), and locked again on removal.
Item {
    id: root

    // files.js drives(): the system drive first.
    property var list: []
    // A message for the window: what went wrong.
    signal failed(string text)
    // Mounted on request, at this folder.
    signal mounted(string path)
    // Unmounted, can be pulled out.
    signal ejected(var drive)

    function reload() { reader.running = true }

    Process {
        id: reader
        running: true
        command: ["lsblk", "-J", "-b", "-o",
                  "NAME,PATH,PKNAME,LABEL,PARTLABEL,MODEL,SIZE,FSTYPE,FSSIZE,FSAVAIL,MOUNTPOINTS,RM,HOTPLUG,TYPE,PARTTYPENAME"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.list = Files.drives(JSON.parse(text))
                } catch (e) {
                    root.list = []
                }
            }
        }
    }

    // Every change of a disk, mount or file system prints lines here.
    Process {
        running: true
        command: ["udisksctl", "monitor"]
        stdout: SplitParser { onRead: settle.restart() }
    }
    Timer {
        id: settle
        interval: 500
        onTriggered: root.reload()
    }
    // The free space changes without UDisks noticing.
    Timer {
        interval: 30000
        repeat: true
        running: true
        onTriggered: root.reload()
    }

    function mount(drive) {
        mounter.device = drive.device
        mounter.running = true
    }
    Process {
        id: mounter
        property string device
        command: ["udisksctl", "mount", "-b", device]
        stdout: StdioCollector {
            id: mountOutput
        }
        stderr: StdioCollector { id: mountError }
        onExited: code => {
            root.reload()
            // "Mounted /dev/sdb1 at /run/media/user/USB"
            const found = mountOutput.text.match(/ at (\/.*?)\.?\s*$/)
            if (code === 0 && found)
                root.mounted(found[1])
            else if (!/dismissed|cancel/i.test(mountError.text))
                root.failed(Tr.i18n("The drive could not be opened."))
        }
    }

    // Unmounts, locks an encrypted one, then powers off the drive, when it can be pulled out.
    function eject(drive) {
        ejecter.drive = drive
        ejecter.running = true
    }
    Process {
        id: ejecter
        property var drive: ({})
        // A disk image is detached instead of powered off.
        command: ["sh", "-c", 'udisksctl unmount -b "$1" || exit 1; if [ -n "$4" ]; then udisksctl lock -b "$4" || exit 1; fi; '
                  + 'case "$2" in /dev/loop*) udisksctl loop-delete -b "$2" ;; *) [ "$3" = 1 ] && udisksctl power-off -b "$2" ;; esac; exit 0',
                  "sh", drive.device ?? "", drive.disk ?? "", drive.removable ? "1" : "0", drive.container ?? ""]
        stderr: StdioCollector { id: ejectError }
        onExited: code => {
            root.reload()
            if (code === 0)
                root.ejected(ejecter.drive)
            else
                root.failed(/busy/i.test(ejectError.text)
                    ? Tr.i18n("The drive is still in use by a program. Close it and try again.")
                    : Tr.i18n("The drive could not be removed safely."))
        }
    }
}
