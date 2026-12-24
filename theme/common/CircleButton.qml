import QtQuick

// Round glass button (.corner button in the design). Reachable from the keyboard too.
Rectangle {
    id: root
    property alias path: glyph.path
    signal clicked()
    // The login screen's glass; without a ground (the lock screen) the plain color stays.
    property Item ground: null
    readonly property bool glass: pane.item?.ready ?? false

    width: 42
    height: 42
    radius: width / 2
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

    Glyph { id: glyph; anchors.centerIn: parent }
    MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.clicked() }
}
