import QtQuick

// Minimize, maximize and close for a window that draws its own header (.lights in the design).
// The looks and the order follow our window frame (theme/decoration/): on the left side reversed.
Item {
    id: root
    property var target
    property bool reversed: false
    signal closeRequested()

    implicitWidth: row.width + 16
    implicitHeight: 30

    HoverHandler { id: hover }

    Row {
        id: row
        anchors.centerIn: parent

        Repeater {
            model: root.reversed ? ["close", "maximize", "minimize"] : ["minimize", "maximize", "close"]

            Item {
                id: button
                required property string modelData
                readonly property var looks: ({
                    close: { color: "#ff5f57", path: Icons.x, label: Tr.i18nc("window button", "Close") },
                    maximize: { color: "#28c840", path: Icons.plus, label: Tr.i18nc("window button", "Maximize") },
                    minimize: { color: "#febc2e", path: Icons.minus, label: Tr.i18nc("window button", "Minimize") }
                })[modelData]

                // 14 px circles, 9 px apart; the gap is clickable too.
                width: 23
                height: 30
                Accessible.role: Accessible.Button
                Accessible.name: looks.label

                function press() {
                    if (modelData === "close")
                        root.closeRequested()
                    else if (modelData === "maximize")
                        root.target.maximized = !root.target.maximized
                    else
                        root.target.minimized = true
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    radius: 7
                    // Gray on an inactive window while the pointer is not over the buttons.
                    color: !button.Window.active && !hover.hovered ? palette.shadow
                        : mouse.pressed ? Qt.darker(button.looks.color, 1.2) : button.looks.color
                    border.width: .5
                    border.color: Qt.rgba(0, 0, 0, .2)

                    Icon {
                        // Not `visible`: Icon reads that one while it is being made, before the
                        // ids out here resolve, and the binding fails with a warning.
                        opacity: hover.hovered ? 1 : 0
                        anchors.centerIn: parent
                        width: 9
                        height: 9
                        color: Qt.rgba(0, 0, 0, .6)
                        path: button.looks.path
                    }
                }
                MouseArea { id: mouse; anchors.fill: parent; onClicked: button.press() }
            }
        }
    }
}
