import QtQuick
import Quickshell
import Quickshell.Io

// One notification of an app whose work goes on after its window was closed (files/JobNotices.qml,
// store/StoreNotices.qml), sent with busctl so that it can be rewritten. What it says is given to
// send(); while one is on its way only the newest waits.
Item {
    id: n

    property string appName
    property string appIcon
    property string desktopEntry
    // The id the server gave; 0 until known.
    property int id: 0
    property var pending: null
    property bool ending: false
    // Nothing more to send.
    readonly property bool settled: ending && !sender.running && !pending

    // It could not be shown.
    signal failed()
    // The last word is out.
    signal delivered()

    // { summary, body, value (0–100), stop (a button), asking (no Stop), error, last }
    function send(content) {
        pending = content
        flush()
    }
    function finish(content) {
        ending = true
        send(Object.assign({}, content, { last: true }))
    }
    function close() {
        pending = null
        if (id)
            Quickshell.execDetached(["busctl", "--user", "--", "call", "org.freedesktop.Notifications",
                "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "CloseNotification", "u", String(id)])
        n.destroy()
    }
    function flush() {
        if (sender.running || !pending)
            return
        const c = pending
        pending = null
        const actions = c.last ? [] : c.asking ? ["default", Tr.i18n("Show")]
            : ["default", Tr.i18n("Show")].concat(c.stop ? ["stop", Tr.i18n("Stop")] : [])
        const hints = [["desktop-entry", "s", n.desktopEntry]]
        if (c.value !== undefined)
            hints.push(["value", "i", String(c.value)])
        if (!c.last)
            hints.push(["resident", "b", "true"])
        hints.push(["category", "s", c.last ? (c.error ? "transfer.error" : "transfer.complete") : "transfer"])
        const args = ["busctl", "--user", "--", "call", "org.freedesktop.Notifications", "/org/freedesktop/Notifications",
            "org.freedesktop.Notifications", "Notify", "susssasa{sv}i",
            n.appName, String(n.id), n.appIcon, c.summary, c.body ?? "", String(actions.length)]
            .concat(actions)
            .concat([String(hints.length)])
        for (const h of hints)
            args.push(h[0], h[1], h[2])
        // Running ones stay; the last word goes like any other notification.
        args.push(c.last ? "-1" : "0")
        sender.command = args
        sender.running = true
    }

    Process {
        id: sender
        stdout: StdioCollector {
            onStreamFinished: {
                const got = /u (\d+)/.exec(text)
                if (got)
                    n.id = Number(got[1])
            }
        }
        onExited: code => {
            if (code !== 0) {
                n.failed()
                return
            }
            Qt.callLater(() => {
                n.flush()
                if (n.settled)
                    n.delivered()
            })
        }
    }
}
