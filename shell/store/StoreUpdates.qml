import QtQuick
import ".."
import "../settings"

Item {
    id: root
    required property var store
    signal picked(var card)

    readonly property var all: store.jobs.find(job => job.kind === "update" && !job.target) ?? null
    readonly property bool any: store.updates.length > 0 || store.updateSteps > 0
    // The system's updates are on a page of Settings, where there is one.
    readonly property bool linked: SystemUpdate.available && !!SettingsApp.entry

    Item {
        id: head
        visible: root.any
        width: parent.width
        height: visible ? Math.max(48, words.height + 8) : 0

        Column {
            id: words
            anchors { left: parent.left; leftMargin: 16; right: button.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: Tr.i18nc("page of the store", "Updates")
                color: Theme.txt
                font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: (root.store.updates.length
                       ? Tr.i18np("%1 app can be updated", "%1 apps can be updated", root.store.updates.length)
                       : Tr.i18n("Shared parts of the apps can be updated"))
                    + " · " + Tr.i18n("download: %1", root.store.upTo(root.store.updateDownload))
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
        }
        TextButton {
            id: button
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            primary: true
            text: !root.all ? Tr.i18n("Update all")
                : root.all.stopping ? Tr.i18n("Stopping…")
                : root.all.started ? Tr.i18nc("button: stop updating", "Stop (%1%)", root.all.progress)
                : Tr.i18nc("button: stop installing", "Stop")
            activeFocusOnTab: true
            border { width: activeFocus ? 2 : 0; color: Theme.txt }
            Keys.onReturnPressed: clicked()
            Keys.onSpacePressed: clicked()
            onClicked: root.all ? root.store.stop(root.all) : root.store.updateAll()
        }
    }

    AppGrid {
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom }
        anchors.bottomMargin: root.linked ? system.height : 0
        visible: root.store.updates.length > 0
        store: root.store
        cards: root.store.updates
        describe: card => [card.version ? Tr.i18n("version %1", card.version) : "",
                           card.download ? root.store.upTo(card.download) : ""].filter(part => part).join(" · ")
        onPicked: card => { if (card.categories?.length) root.picked(card) }
    }

    EmptyState {
        anchors.fill: parent
        anchors.bottomMargin: root.linked ? system.height : 0
        visible: !root.any
        icon: root.store.updateProblem === "offline" ? Icons.wifiOff : Icons.refreshCw
        title: root.store.checking ? Tr.i18n("Looking for updates…")
            : root.store.updateProblem === "offline" ? Tr.i18n("No internet connection")
            : root.store.updateProblem ? Tr.i18n("The updates could not be checked")
            : Tr.i18n("All apps are up to date")
        text: root.store.checking ? ""
            : root.store.updateProblem === "offline" ? Tr.i18n("Updates can be looked for when the computer is online again.")
            : root.store.updateProblem ? root.store.sentence(root.store.updateProblem)
            : root.store.checked ? Tr.i18n("Last checked at %1", root.store.checkedAt) : ""
        button: root.store.checking ? "" : Tr.i18n("Check now")
        onClicked: root.store.checkUpdates()
    }

    Column {
        id: system
        visible: root.linked
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        anchors { leftMargin: 14; rightMargin: 14 }
        bottomPadding: 12

        SectionTitle { text: Tr.i18nc("section of the store", "The system") }
        Card {
            width: parent.width
            SettingRow {
                text: Tr.i18n("System updates are in Settings")
                detail: Tr.i18n("The Store only updates apps.")
                TextButton {
                    outlined: true
                    text: Tr.i18n("Open Settings")
                    activeFocusOnTab: true
                    Keys.onReturnPressed: clicked()
                    Keys.onSpacePressed: clicked()
                    onClicked: SettingsApp.open("update")
                }
            }
        }
    }
}
