import QtQuick
import ".."

// .undo in the design: after a change that can be undone, at the bottom for a while, with
// "Undo" (Ctrl+Z works later too). Gives way to the selection bar.
Rectangle {
    id: root

    required property var win
    readonly property var entry: win.actions.offered
    readonly property bool open: !!entry && win.selection.length === 0 && win.renaming === ""

    anchors.horizontalCenter: parent.horizontalCenter
    y: parent.height - height - (open ? 12 : 0)
    opacity: open ? 1 : 0
    visible: opacity > 0
    width: Math.min(parent.width - 40, row.implicitWidth + 12)
    height: 40
    radius: 20
    color: root.win.floatColor
    border.width: 1
    border.color: Theme.line
    Behavior on opacity { NumberAnimation { duration: 200 } }
    Behavior on y { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease } }

    onEntryChanged: if (entry) hide.restart()
    Timer {
        id: hide
        interval: 10000
        onTriggered: if (root.win.actions.offered === root.entry) root.win.actions.offered = null
    }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onContainsMouseChanged: if (containsMouse) hide.restart() }

    Row {
        id: row
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            path: root.entry?.icon ?? ""
            color: Theme.sub
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, root.win.width - 300)
            elide: Text.ElideMiddle
            text: root.entry?.text ?? ""
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: 13 }
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: undoRow.implicitWidth + 24
            height: 28
            radius: 14
            color: undoMouse.containsMouse ? Theme.hover : Theme.fill
            border.width: 1
            border.color: Theme.line
            Row {
                id: undoRow
                anchors.centerIn: parent
                spacing: 6
                Text {
                    text: Tr.i18n("Undo")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                }
                Text {
                    text: "Ctrl+Z"
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
                }
            }
            MouseArea {
                id: undoMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.win.actions.undo()
            }
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 26
            height: 26
            radius: 13
            color: closeMouse.containsMouse ? Theme.hover : "transparent"
            Icon {
                anchors.centerIn: parent
                width: 13
                height: 13
                path: "M6 6l12 12M18 6L6 18"
                color: Theme.sub
            }
            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                Accessible.name: Tr.i18n("Close")
                onClicked: root.win.actions.offered = null
            }
        }
    }
}
