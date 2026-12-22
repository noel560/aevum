pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Notification service (org.freedesktop.Notifications). Without plasmashell the shell provides
// it in the Aevum session. History is kept in memory only.
Singleton {
    id: root

    // History, newest first. Ones marked transient are not included.
    readonly property var history: server.trackedNotifications.values.filter(n => !n.transient).reverse()
    // Toasts currently up, oldest first (top of the screen).
    property var popups: []
    // Screen of the toasts; empty until known.
    property string screenName: ""
    // Whether something arrived that has not been seen in the calendar panel yet.
    property bool unread: false
    // In how many places the calendar panel is open.
    property int viewers: 0
    onViewersChanged: if (viewers > 0) {
        unread = false
        // They are visible in the panel anyway.
        for (const n of popups.slice())
            hide(n)
    }
    onHistoryChanged: if (!history.length) unread = false

    readonly property int maxPopups: 3

    function critical(n) { return n.urgency === NotificationUrgency.Critical }
    // Something still going on: progress (the "value" hint, 0–100) or a file transfer waiting for
    // an answer. It is not closed by hand, only by its sender (its Stop button stays reachable),
    // and its changing text does not pop it up again.
    function running(n) { return n.resident && (n.hints?.value !== undefined || n.hints?.category === "transfer") }

    // The sound of a new or rewritten notification. Silent with Do Not Disturb (urgent ones too),
    // behind a full-screen window unless urgent, for progress, and when the sender asks so
    // (it plays its own).
    function announce(n) {
        if (Config.dnd || running(n) || n.hints?.["suppress-sound"])
            return
        if (!critical(n) && Config.quietFull && Quickshell.screens.some(
                s => Windows.fullScreenOn(Qt.rect(s.x, s.y, s.width, s.height))))
            return
        Sounds.play(critical(n) ? "warning" : "message")
    }

    function popup(n) {
        // A toast that is already up stays silent.
        if (!popups.includes(n))
            announce(n)
        if (viewers > 0 || (Config.dnd && !critical(n))) {
            // A transient notification has no place other than the toast.
            if (n.transient)
                n.expire()
            return
        }
        if (popups.includes(n))
            return
        if (!popups.length) {
            screenName = ""
            output.running = true
        }
        const next = popups.concat([n])
        const dropped = []
        // For lack of room the oldest non-critical one goes, so a critical one is not pushed out.
        while (next.length > maxPopups) {
            const i = next.findIndex(p => !critical(p))
            dropped.push(...next.splice(Math.max(0, i), 1))
        }
        popups = next
        for (const old of dropped)
            if (old.transient)
                old.expire()
    }

    // Removes the toast; it stays in the list.
    function hide(n) {
        popups = popups.filter(p => p !== n)
        if (n.transient)
            n.expire()
    }

    function clear() {
        for (const n of history.slice())
            if (!running(n))
                n.dismiss()
    }

    Connections {
        target: Config
        function onDndChanged() {
            if (Config.dnd)
                for (const n of root.popups.filter(p => !root.critical(p)))
                    root.hide(n)
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            // After a reload the remaining ones do not pop up again.
            if (n.lastGeneration) {
                n.tracked = true
                return
            }
            NotificationApps.record(n)
            // An app turned off in Settings leaves no trace; urgent warnings still get through.
            const app = NotificationApps.idOf(n)
            if (!root.critical(n) && !NotificationApps.isFixed(n) && Array.from(Config.mutedApps).includes(app))
                return
            n.tracked = true
            if (!n.transient && root.viewers === 0)
                root.unread = true
            root.popup(n)
        }
    }

    // On close the toast disappears too. If the app rewrites an existing notification (a new message
    // in the same conversation), it pops up again.
    Instantiator {
        model: server.trackedNotifications
        delegate: Connections {
            required property var modelData
            target: modelData
            function onClosed() { root.popups = root.popups.filter(p => p !== modelData) }
            function onSummaryChanged() { Qt.callLater(root.popup, modelData) }
            function onBodyChanged() {
                if (!root.running(modelData))
                    Qt.callLater(root.popup, modelData)
            }
        }
    }

    Process {
        id: output
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector { onStreamFinished: root.screenName = text.trim() }
    }
}
