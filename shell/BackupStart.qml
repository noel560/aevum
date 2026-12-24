import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// When the computer was started from a backup (GRUB's "Saved states", session/mentes.md): says so,
// because changes to such a system are gone at the next start, and offers to make the backup the
// system for good (tools/restore). Only shell.qml creates this.
Scope {
    id: root

    // Only in the live service (aevum-shell.service); test instances give a file and a fake helper.
    readonly property string testCmdline: Quickshell.env("AEVUM_CMDLINE") || ""
    readonly property string testHelper: Quickshell.env("AEVUM_RESTORE_HELPER") || ""
    readonly property bool enabled: Quickshell.env("AEVUM_LOGIN_SYNC") === "1" || testCmdline !== ""

    // The backup's number; empty in the system itself, and then nothing here does anything.
    property string number: ""
    // "": nothing to show, ask, info (this backup cannot be restored), done, failed.
    property string stage: ""
    property string error: ""
    // Where "Not Now" goes: the notification brings the question back.
    property bool open: false

    function helper(args) {
        return testHelper ? [testHelper].concat(args)
            : ["pkexec", "--disable-internal-agent", "/usr/local/lib/aevum/aevum-restore"].concat(args)
    }
    function restore() {
        // The password dialog could not get the keyboard under ours.
        open = false
        run.running = true
    }
    function dismiss() {
        open = false
        if (stage !== "done")
            reminder.running = true
    }

    FileView {
        path: root.enabled ? root.testCmdline || "/proc/cmdline" : ""
        printErrors: false
        onLoaded: {
            // Written by grub-btrfs; the same rule as in tools/restore (backup.rs, started).
            const found = text().match(/\brootflags=(?:\S*,)?subvol=\/?@snapshots\/([1-9]\d*)\/snapshot(?:[,\s]|$)/)
            if (!found)
                return
            root.number = found[1]
            list.running = true
        }
    }

    // Whether this backup can be restored, and whether that has been done already. No password.
    Process {
        id: list
        command: root.helper(["list"])
        stdout: StdioCollector { id: rows }
        onExited: code => {
            const lines = code === 0 ? rows.text.split("\n").map(line => line.split("\t")) : []
            const own = lines.find(row => row[0] === "backup" && row[1] === root.number)
            root.stage = lines.some(row => row[0] === "pending") ? "done"
                : own && own[5] === "ok" ? "ask" : "info"
            root.open = true
        }
    }
    Process {
        id: run
        command: root.helper(["restore", root.number])
        stderr: StdioCollector { id: problem }
        onExited: code => {
            // 126: the password dialog was closed.
            if (code !== 126) {
                root.stage = code === 0 ? "done" : "failed"
                root.error = problem.text.trim()
            }
            root.open = true
        }
    }
    Process {
        id: reminder
        command: ["notify-send", "--app-name=" + Tr.i18n("Backup"), "--icon=drive-harddisk",
            "--hint=string:desktop-entry:" + NotificationApps.own,
            "--action=open=" + Tr.i18nc("button: opens the question about restoring", "Details"),
            Tr.i18n("Running from a saved state"),
            Tr.i18n("Changes to the system will be lost at the next restart.")]
        stdout: StdioCollector { id: answer }
        onExited: if (answer.text.trim() === "open") root.open = true
    }

    readonly property var texts: ({
        ask: { title: Tr.i18n("Restore this saved state?"),
            text: Tr.i18n("The computer was started from a saved state of the system. It works, but changes to the system will be lost at the next restart. If everything is fine now, restore it for good.")
                + "\n\n" + Tr.i18n("Apps, system settings, accounts and Wi-Fi networks added since then will be gone. Your files and passwords stay."),
            no: Tr.i18n("Not Now"), yes: Tr.i18n("Restore") },
        info: { title: Tr.i18n("Running from a saved state"),
            text: Tr.i18n("The computer was started from a saved state of the system. This one cannot be restored for good, and changes to the system will be lost at the next restart. Your files are safe."),
            no: "", yes: Tr.i18n("OK") },
        done: { title: Tr.i18n("The system was restored"),
            text: Tr.i18n("Restart the computer to finish. In the menu that appears first, choose the first line, or just wait."),
            no: Tr.i18n("Later"), yes: Tr.i18n("Restart") },
        failed: { title: Tr.i18n("The system could not be restored"),
            text: Tr.i18n("Nothing has changed. The reason:") + "\n" + error,
            no: Tr.i18n("Close"), yes: Tr.i18n("Try Again") }
    })
    readonly property var shown: texts[stage] ?? null

    function accept() {
        if (stage === "done") {
            open = false
            SessionActions.reboot.action()
        } else if (stage === "info") {
            open = false
        } else {
            restore()
        }
    }

    OverlayWindow {
        id: window
        screen: Quickshell.screens[0] ?? null
        visible: root.open && root.shown !== null

        // .scrim
        color: Qt.rgba(0, 8 / 255, 35 / 255, .35)
        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        // Button selected with the keyboard; none on open, so an accidental Enter restores nothing.
        property int selected: -1
        onVisibleChanged: if (visible) selected = -1

        Item {
            focus: true
            Keys.onEscapePressed: root.dismiss()
            Keys.onLeftPressed: window.selected = no.visible ? 0 : 1
            Keys.onRightPressed: window.selected = 1
            Keys.onTabPressed: window.selected = no.visible ? (window.selected + 1) % 2 : 1
            Keys.onReturnPressed: event => press(event)
            Keys.onEnterPressed: event => press(event)
            function press(event) {
                if (event.isAutoRepeat || window.selected < 0)
                    return
                window.selected === 1 ? root.accept() : root.dismiss()
            }
        }

        Glass {
            id: panel
            anchors.centerIn: parent
            width: Math.min(420, parent.width - 24)
            height: col.height + 48
            radius: 30
            level: "panel"
            textShadow: true

            Column {
                id: col
                x: 24
                y: 24
                width: parent.width - 48

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: root.shown?.title ?? ""
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: 18; weight: Font.Bold }
                }
                Text {
                    width: parent.width
                    topPadding: 8
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    text: root.shown?.text ?? ""
                    // Not the paler color of secondary text: this has to be read.
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: Theme.fontSize }
                }

                Item { width: 1; height: 20 }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    TextButton {
                        id: no
                        visible: text !== ""
                        text: root.shown?.no ?? ""
                        border { width: window.selected === 0 ? 2 : 0; color: Theme.accent }
                        onClicked: root.dismiss()
                    }
                    TextButton {
                        primary: true
                        text: root.shown?.yes ?? ""
                        border { width: window.selected === 1 ? 2 : 0; color: palette.windowText }
                        onClicked: root.accept()
                    }
                }
            }
        }
    }
}
