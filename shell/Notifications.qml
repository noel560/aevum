pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Értesítési szolgáltatás (org.freedesktop.Notifications). Plasmashell nélkül az Aevum
// munkamenetben a shell látja el. Az előzmények csak a memóriában vannak.
Singleton {
    id: root

    // Az előzmények, a legújabb elöl. Az átmenetinek jelölt nem kerül bele.
    readonly property var history: server.trackedNotifications.values.filter(n => !n.transient).reverse()
    // A most felugró értesítések, a legrégebbi elöl (a képernyőn felül).
    property var popups: []
    // A felugrók kijelzője; üres, amíg nem tudjuk.
    property string screenName: ""
    // Érkezett-e olyan, amit a naptárpanelben még nem láttak.
    property bool unread: false
    // Hány helyen van nyitva a naptárpanel.
    property int viewers: 0
    onViewersChanged: if (viewers > 0) {
        unread = false
        // A panelben úgyis látszanak.
        for (const n of popups.slice())
            hide(n)
    }
    onHistoryChanged: if (!history.length) unread = false

    readonly property int maxPopups: 3

    function critical(n) { return n.urgency === NotificationUrgency.Critical }

    function popup(n) {
        if (viewers > 0 || (Config.dnd && !critical(n))) {
            // Az átmeneti értesítésnek a felugrón kívül nincs helye.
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
        // Hely híján a legrégebbi nem kritikus megy, hogy a kritikus ne szoruljon ki.
        while (next.length > maxPopups) {
            const i = next.findIndex(p => !critical(p))
            dropped.push(...next.splice(Math.max(0, i), 1))
        }
        popups = next
        for (const old of dropped)
            if (old.transient)
                old.expire()
    }

    // Eltünteti a felugrót; a listában megmarad.
    function hide(n) {
        popups = popups.filter(p => p !== n)
        if (n.transient)
            n.expire()
    }

    function clear() {
        for (const n of history.slice())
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
            n.tracked = true
            // Újratöltés után a megmaradtak nem ugranak fel újra.
            if (n.lastGeneration)
                return
            if (!n.transient && root.viewers === 0)
                root.unread = true
            root.popup(n)
        }
    }

    // Lezáráskor a felugró is eltűnik. Ha az app a meglévő értesítést írja át (új üzenet
    // ugyanabban a beszélgetésben), az újra felugrik.
    Instantiator {
        model: server.trackedNotifications
        delegate: Connections {
            required property var modelData
            target: modelData
            function onClosed() { root.popups = root.popups.filter(p => p !== modelData) }
            function onSummaryChanged() { Qt.callLater(root.popup, modelData) }
            function onBodyChanged() { Qt.callLater(root.popup, modelData) }
        }
    }

    Process {
        id: output
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector { onStreamFinished: root.screenName = text.trim() }
    }
}
