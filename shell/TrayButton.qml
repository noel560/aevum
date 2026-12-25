import QtQuick

// One tray icon on the top bar: left button the program, right button its menu.
Rectangle {
    id: root
    required property var item
    property bool open: false
    signal menuRequested()
    signal activated()

    implicitWidth: 28
    radius: height / 2
    color: mouse.containsMouse || open ? palette.midlight : "transparent"
    scale: mouse.pressed ? .95 : 1

    // Readable on what is behind the tray icons, like the other buttons (PillButton.qml), but
    // decided for all of them together: side by side, white and black ones would look like a mistake.
    property Item row: root
    LocalTone { target: root; area: root.row }

    TrayIcon {
        anchors.centerIn: parent
        width: 18
        height: 18
        source: root.item.icon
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
            else {
                if (event.button === Qt.LeftButton)
                    root.item.activate()
                else
                    root.item.secondaryActivate()
                root.activated()
            }
        }
        onWheel: wheel => {
            if (wheel.angleDelta.y)
                root.item.scroll(wheel.angleDelta.y, false)
            else
                root.item.scroll(wheel.angleDelta.x, true)
        }
    }
}
