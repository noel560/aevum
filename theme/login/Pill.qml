import QtQuick

// Small capsule in the top right corner.
Rectangle {
    id: root
    property alias text: label.text
    property bool arrow: false
    signal clicked()

    width: row.width + 28
    height: 34
    radius: 17
    color: Qt.rgba(1, 1, 1, area.containsMouse || activeFocus ? .32 : .18)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, activeFocus ? .7 : .25)
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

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
            path: "M6 9.5l6 6 6-6"
        }
    }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
