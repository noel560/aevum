import QtQuick

// One tray icon on the top bar: left button the program, right button its menu.
Rectangle {
    id: root
    required property var item
    property bool open: false
    signal menuRequested()

    implicitWidth: 28
    radius: height / 2
    color: mouse.containsMouse || open ? palette.midlight : "transparent"
    scale: mouse.pressed ? .95 : 1

    Image {
        anchors.centerIn: parent
        width: 18
        height: 18
        sourceSize: Qt.size(36, 36)
        source: root.item.icon
        mipmap: true
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: event => {
            if (root.item.hasMenu && (event.button === Qt.RightButton
                    || (event.button === Qt.LeftButton && root.item.onlyMenu)))
                root.menuRequested()
            else if (event.button === Qt.LeftButton)
                root.item.activate()
            else
                root.item.secondaryActivate()
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y)
                root.item.scroll(wheel.angleDelta.y, false)
            else
                root.item.scroll(wheel.angleDelta.x, true)
        }
    }
}
