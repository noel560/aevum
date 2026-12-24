import QtQuick
import Quickshell
import Quickshell.Io

// The system updates while nobody has Settings open: every few hours it looks, downloads if that
// is turned on, and says once that there is something to install. Installing is always the
// user's (the Update page). Also says after login that an update was cut in half.
// Only shell.qml creates this.
Scope {
    id: root

    readonly property string testHelper: Quickshell.env("AEVUM_UPDATE_HELPER") || ""
    // Only in the live service (aevum-shell.service); test instances give a stand-in.
    readonly property bool enabled: Quickshell.env("AEVUM_LOGIN_SYNC") === "1" || testHelper !== ""
    readonly property string helper: testHelper || "/usr/local/lib/aevum/aevum-update"
    // What has been told about already, so that it is told once.
    readonly property string memory: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/aevum-update-told"

    property string found: ""    // the updates of the last check, as one line

    // Not at once after login; then again and again, as the network may not have allowed it.
    Timer {
        interval: root.testHelper ? 2000 : 10 * 60 * 1000
        running: root.enabled && Config.autoDownload
        repeat: true
        onTriggered: {
            interval = 4 * 3600 * 1000
            if (!checker.running && !download.running && !waiting.running)
                checker.running = true
        }
    }

    // Only for an administrator, who needs no password for it (org.aevum.update.rules): a password
    // question out of nowhere would be worse than no download. Never on a metered connection.
    Process {
        id: checker
        command: ["sh", "-c",
            '[ -x "$0" ] || exit 3; [ -n "$1" ] || id -nG | grep -qw wheel || exit 3; '
            + 'case "$(busctl get-property org.freedesktop.NetworkManager /org/freedesktop/NetworkManager org.freedesktop.NetworkManager Metered 2>/dev/null)" in "u 1"|"u 3") exit 3;; esac; '
            + 'exec "$0" check',
            root.helper, root.testHelper]
        stdout: StdioCollector { id: checked }
        onExited: code => {
            const rows = checked.text.split("\n").map(line => line.split("\t"))
            root.tellOld(Number(rows.find(row => row[0] === "old")?.[1] ?? 0))
            if (code !== 0)
                return
            const updates = rows.filter(row => row[0] === "update")
            // What needs a decision cannot be installed, so there is nothing to tell.
            if (!updates.length || rows.some(row => row[0] === "question"))
                return
            root.found = updates.map(row => row[1] + " " + row[3]).join(", ")
            if (Number(rows.find(row => row[0] === "size")?.[1] ?? 0) > 0)
                download.running = true
            else
                root.announce()
        }
    }
    Process {
        id: download
        command: root.testHelper ? [root.testHelper, "download"]
            : ["pkexec", "--disable-internal-agent", root.helper, "download"]
        onExited: code => { if (code === 0) waiting.running = true }
    }
    // The download goes on in its service.
    Process {
        id: waiting
        command: ["sh", "-c",
            'while s=$("$0" status); echo "$s" | grep -qE "^phase[[:space:]](checking|downloading)$"; do sleep 5; done; echo "$s"',
            root.helper]
        stdout: StdioCollector { id: ended }
        onExited: {
            if (/^job\tdownload$/m.test(ended.text) && /^phase\tdone$/m.test(ended.text))
                root.announce()
        }
    }

    FileView {
        id: told
        path: root.memory
        blockLoading: true
        printErrors: false
    }
    function announce() {
        if (told.text() === found)
            return
        told.setText(found)
        ready.running = true
    }

    // No new package list for long (the helper says from how many days): once a week.
    FileView {
        id: toldOld
        path: root.memory + "-old"
        blockLoading: true
        printErrors: false
    }
    function tellOld(days) {
        if (!days || Date.now() - Number(toldOld.text() || 0) < 7 * 86400 * 1000)
            return
        toldOld.setText(String(Date.now()))
        old.days = days
        old.running = true
    }

    // notify-send waits while its notification is there; the button opens the page.
    component Notice: Process {
        id: notice
        property string title
        property string body
        property string urgency: "normal"
        command: ["notify-send", "--app-name=" + Tr.i18n("Update"), "--icon=system-software-update",
            "--urgency=" + urgency, "--hint=string:desktop-entry:" + NotificationApps.own,
            "--action=open=" + Tr.i18nc("button: opens the Update page", "Open"), title, body]
        stdout: StdioCollector { id: answer }
        onExited: if (answer.text.trim() === "open") SettingsApp.open("update")
    }
    Notice {
        id: ready
        title: Tr.i18n("An update can be installed")
        body: Tr.i18n("Already downloaded. Start it when it suits you.")
    }
    Notice {
        id: old
        property int days
        title: Tr.i18n("No updates for a while")
        body: Tr.i18np("The last one came out %1 day ago. Your computer works fine, but it gets no security fixes for now. Check that it is connected to the internet.",
            "The last one came out %1 days ago. Your computer works fine, but it gets no security fixes for now. Check that it is connected to the internet.", days)
    }
    Notice {
        id: cut
        urgency: "critical"
        title: Tr.i18n("The update was cut in half")
        body: Tr.i18n("Finish it now, because some programs may fail until then.")
    }

    Process {
        running: root.enabled
        command: ["sh", "-c", '[ -x "$0" ] && "$0" status', root.helper]
        stdout: StdioCollector {
            onStreamFinished: {
                if (/^interrupted\t/m.test(text) && !/^phase\t(checking|downloading|backup|installing|finishing)$/m.test(text))
                    cut.running = true
            }
        }
    }
}
