import QtQuick

// Round glass button (.corner button in the design). Reachable from the keyboard too.
Rectangle {
    id: root
    property alias path: glyph.path
    signal clicked()

    width: 42
    height: 42
    radius: width / 2
    color: Qt.rgba(1, 1, 1, area.containsMouse || activeFocus ? .32 : .18)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, activeFocus ? .7 : .25)
    activeFocusOnTab: true
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Glyph { id: glyph; anchors.centerIn: parent }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
