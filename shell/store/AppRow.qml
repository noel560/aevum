import QtQuick
import ".."
import "../settings"

// An app in a list (.app in the design).
CardFrame {
    id: root
    required property var store
    property var card
    // In place of the app's own summary.
    property string detail
    property bool removable: false
    signal picked(var card)

    height: 68
    label: card?.name ?? ""
    onClicked: picked(card)

    AppIcon {
        id: picture
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        source: root.card?.icon ?? ""
    }
    Column {
        anchors { left: picture.right; leftMargin: 12; right: trash.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 2
        AppName { width: parent.width; card: root.card }
        Text {
            width: parent.width
            elide: Text.ElideRight
            maximumLineCount: 1
            text: root.detail || (root.card?.summary ?? "")
            textFormat: Text.PlainText
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
    SmallButton {
        id: trash
        readonly property bool there: root.removable && root.card && !root.store.jobOf(root.card.id)
        visible: there
        width: there ? 28 : 0
        anchors { right: get.left; rightMargin: there ? 6 : 0; verticalCenter: parent.verticalCenter }
        path: Icons.trash2
        label: Tr.i18n("Remove")
        onClicked: root.store.askRemove(root.card)
    }
    GetButton {
        id: get
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        store: root.store
        card: root.card
    }
}
