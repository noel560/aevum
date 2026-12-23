import QtQuick
import ".."
import "../settings"
import "../accent.js" as Accent

// The button of an app (.get and .prog in the design): Install, its progress, Open or Update.
Item {
    id: root
    required property var store
    property var card
    // The big one on the app's page.
    property bool main: false
    // From a list the size is asked about first; on the app's page it is on screen already.
    property bool ask: true
    property bool blocked: false

    readonly property string at: card ? store.stateOf(card) : "none"
    readonly property var job: at === "busy" || at === "queued" ? store.jobs.find(j => j.ids.indexOf(card.id) !== -1) : null
    // Its own part of a job over many apps.
    readonly property int percent: !job ? 0 : job.target ? job.progress : job.current === card.id ? job.part : 0
    readonly property bool waiting: at === "queued" || !!job && (job.waiting || !job.target && job.current !== card.id)

    readonly property bool shown: at !== "installed" && at !== "system" || store.launcherOf(card) !== ""

    implicitWidth: !shown ? 0 : job ? (main ? 160 : 112) : Math.max(main ? 120 : 84, label.implicitWidth + 28)
    implicitHeight: main ? 36 : 30

    function press() {
        if (at === "installed" || at === "system")
            store.open(card)
        else if (at === "update")
            store.update(card)
        else if (at === "none" && !blocked) {
            if (ask)
                store.askInstall(card)
            else
                store.install(card)
        }
    }

    Rectangle {
        id: pill
        readonly property bool strong: root.at === "update" || root.at === "none" || root.at === "asking"
        readonly property bool plain: root.at === "installed" || root.at === "system"
        visible: root.shown && !root.job
        anchors.fill: parent
        radius: height / 2
        opacity: root.blocked && root.at === "none" || root.at === "asking" ? .5 : 1
        // Solid, so it reads as a button on the glass too; darkened until white text has 4.5:1.
        color: strong ? Accent.ink(String(Theme.accent), false) : plain ? palette.midlight : Theme.accentSoft
        border.width: activeFocus ? 2 : plain ? 1 : 0
        border.color: activeFocus ? (strong ? Theme.txt : Theme.accent) : palette.shadow
        activeFocusOnTab: visible
        Keys.onReturnPressed: root.press()
        Keys.onEnterPressed: root.press()
        Keys.onSpacePressed: root.press()
        Accessible.role: Accessible.Button
        Accessible.name: label.text

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: !mouse.containsMouse ? "transparent" : pill.strong ? Qt.rgba(1, 1, 1, .16) : palette.mid
        }
        Text {
            id: label
            anchors.centerIn: parent
            text: root.at === "installed" || root.at === "system" ? Tr.i18nc("button: start the app", "Open")
                : root.at === "update" ? Tr.i18nc("button of an app", "Update")
                : Tr.i18nc("button of an app", "Install")
            color: pill.strong ? "white" : pill.plain || Theme.dark ? Theme.txt : Theme.accentInk
            font { family: Theme.font; pixelSize: root.main ? 13 : 12; weight: Font.DemiBold }
        }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.press() }
    }

    Item {
        visible: !!root.job
        anchors.fill: parent

        Column {
            anchors { left: parent.left; right: cancel.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
            spacing: 3

            Rectangle {
                width: parent.width
                height: 5
                radius: 2.5
                color: palette.shadow
                clip: true
                Rectangle {
                    width: parent.width * root.percent / 100
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.job?.stopping ? Tr.i18n("Stopping…")
                    : root.waiting ? Tr.i18n("Waiting…")
                    : root.job?.kind === "remove" ? Tr.i18n("Removing…")
                    : Tr.i18nc("progress", "%1%", root.percent)
                color: Theme.sub
                font { family: Theme.font; pixelSize: 11 }
            }
        }
        SmallButton {
            id: cancel
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            // Removing is over at once; there is nothing to stop.
            enabled: !!root.job && !root.job.stopping && (root.job.kind !== "remove" || !root.job.started)
            path: Icons.x
            label: Tr.i18nc("button: stop installing", "Stop")
            onClicked: root.store.stop(root.job)
        }
    }
}
