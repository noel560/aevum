import QtQuick

// Small capsule in the top right corner.
Rectangle {
    id: root
    property alias text: label.text
    property bool arrow: false
    signal clicked()
    // The login screen's glass; without a ground (the lock screen) the plain color stays.
    property Item ground: null
    readonly property bool glass: pane.item?.ready ?? false

    width: row.width + 28
    height: 34
    radius: 17
    color: glass ? "transparent" : Qt.rgba(1, 1, 1, area.containsMouse || activeFocus ? .3 : .14)
    border.width: glass ? 0 : 1
    border.color: Qt.rgba(1, 1, 1, activeFocus ? .7 : .25)
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Loader {
        id: pane
        anchors.fill: parent
        active: !!root.ground
        sourceComponent: ScreenGlass {
            ground: root.ground
            radius: root.radius
            lift: area.containsMouse || root.activeFocus ? .1 : 0
            ring: root.activeFocus ? .7 : 0
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        ScreenText { id: label; font.weight: Font.DemiBold }
        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.arrow
            width: 13
            height: 13
            path: "M6 9l6 6 6-6"
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
