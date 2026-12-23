import QtQuick
import ".."

Item {
    id: root
    required property var store
    signal picked(var card)

    AppGrid {
        anchors.fill: parent
        visible: root.store.installed.length > 0
        store: root.store
        cards: root.store.installed
        removable: true
        title: Tr.i18n("Installed apps")
        detail: Tr.i18np("%1 app from the Store", "%1 apps from the Store", root.store.installed.length)
        describe: card => [card.ended ? Tr.i18n("No longer gets updates") : "", root.store.sizeText(card.installedSize), card.developer]
            .filter(part => part).join(" · ")
        // One that Flathub does not have any more has no page.
        onPicked: card => { if (card.categories.length) root.picked(card) }
    }
    EmptyState {
        anchors.fill: parent
        visible: root.store.installedKnown && root.store.installed.length === 0
        icon: Icons.layoutGrid
        title: Tr.i18n("Nothing here yet")
        text: Tr.i18n("What you install from here, you find here.")
    }
}
