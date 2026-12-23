import QtQuick
import ".."
import "../settings"

// Changes still going on when the window is closed go on: the window only hides, and the shell
// shows the one under way as a notification with progress and a Stop button; a click brings the
// window back. Each thing that happens meanwhile is said with a notification of its own (the
// sentences the window would show), and the Store quits when nothing is left. If no notification
// can be shown, the window comes back instead, so nothing goes on unseen.
Item {
    id: root

    required property var win
    required property var store
    // The window is closed and the work goes on.
    property bool active: false
    // The one rewritten while the work runs.
    property var running: null
    // The last words not out yet.
    property var endings: []

    readonly property string icon: "nx-software-center"

    // From the window when it is closed: true if it may quit at once.
    function close() {
        if (!store.jobs.length && !endings.length)
            return true
        active = true
        win.visible = false
        clicks.running = true
        update()
        return false
    }
    // The window again: it shows the work itself.
    function show() {
        active = false
        win.visible = true
        drop()
    }
    function drop() {
        running?.close()
        running = null
    }

    function title(job) {
        switch (job.kind) {
        case "install": return Tr.i18n("Installing %1", job.name)
        case "remove": return Tr.i18n("Removing %1", job.name)
        }
        return job.target ? Tr.i18n("Updating %1", job.name) : Tr.i18n("Updating apps")
    }

    // Brings the notification in line with the queue.
    function update() {
        if (!active)
            return
        const job = store.jobs[0]
        if (!job) {
            drop()
            if (!endings.length)
                Qt.quit()
            return
        }
        if (!running)
            running = noticeComponent.createObject(root)
        const more = store.jobs.length - 1
        running.send({
            summary: title(job),
            body: job.stopping ? Tr.i18n("Stopping…")
                : job.waiting ? Tr.i18n("Waiting for another change to finish")
                : more ? Tr.i18np("%1 more is waiting", "%1 more are waiting", more) : "",
            value: job.progress,
            stop: !job.stopping
        })
    }

    function say(text) {
        const notice = noticeComponent.createObject(root)
        endings = endings.concat(notice)
        notice.finish({ summary: Tr.i18nc("name of the app store", "Store"), body: text })
    }

    Connections {
        target: root.store
        function onMessage(text) {
            if (root.active)
                root.say(text)
        }
        function onJobsChanged() { Qt.callLater(root.update) }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        onTriggered: root.update()
    }

    NoticeClicks {
        id: clicks
        onClosed: id => {
            // The next update shows it anew.
            if (root.running?.id === id)
                root.running.id = 0
        }
        onInvoked: (id, action) => {
            if (!root.running || root.running.id !== id)
                return
            if (action === "stop" && root.store.jobs.length)
                root.store.stop(root.store.jobs[0])
            else if (action === "default")
                root.show()
        }
    }

    Component {
        id: noticeComponent

        Notice {
            id: notice
            appName: Tr.i18nc("name of the app store", "Store")
            appIcon: root.icon
            desktopEntry: "org.aevum.store"
            onFailed: root.show()
            onDelivered: {
                root.endings = root.endings.filter(other => other !== notice)
                notice.destroy()
                Qt.callLater(root.update)
            }
        }
    }
}
