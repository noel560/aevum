import QtQuick
import ".."

// One wallpaper on the Wallpaper page: a built-in gradient or a picture, with a remove button
// for the pictures the user added.
Item {
    id: root
    // A built-in name or the path of a picture.
    property string value
    property string label
    property bool removable: false
    readonly property bool picture: value.startsWith("/")
    readonly property bool hovered: hover.hovered
    signal removeRequested()

    width: card.width
    height: card.height

    // On the parent: the card's own mouse area would take the hover from the button.
    HoverHandler { id: hover }

    ChoiceCard {
        id: card
        label: root.label
        selected: Config.wallpaper === root.value
        onClicked: Config.setWallpaper(root.value)
        onMenuRequested: if (removeButton.visible) root.removeRequested()

        Backdrop {
            anchors.fill: parent
            visible: !root.picture
            dark: Theme.dark
            wallpaper: root.picture ? "aevum" : root.value
        }
        Image {
            anchors.fill: parent
            visible: root.picture
            source: root.picture ? "file://" + root.value.split("/").map(encodeURIComponent).join("/") : ""
            sourceSize: Qt.size(264, 160)
            fillMode: Image.PreserveAspectCrop
            autoTransform: true
            asynchronous: true
        }
    }

    // The one in use cannot be taken off the list.
    Rectangle {
        id: removeButton
        visible: root.removable && !card.selected && (root.hovered || activeFocus)
        x: card.width - width - 2
        y: 2
        width: 24
        height: 24
        radius: 12
        color: removeMouse.containsMouse ? Theme.press : Theme.popupGlass
        border.width: 1
        border.color: Theme.line
        activeFocusOnTab: root.removable
        Keys.onReturnPressed: root.removeRequested()
        Keys.onSpacePressed: root.removeRequested()
        Accessible.role: Accessible.Button
        Accessible.name: Tr.i18n("Remove from the list")

        Icon {
            anchors.centerIn: parent
            width: 12
            height: 12
            path: "M6 6l12 12M18 6L6 18"
        }
        MouseArea {
            id: removeMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.removeRequested()
        }
    }
}
