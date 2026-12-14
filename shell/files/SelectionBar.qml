import QtQuick
import ".."

// .selbar in the design: at the bottom while something is selected, the count and size of the
// selection and its usual actions; in the Trash, restoring and deleting for good.
Rectangle {
    id: root

    required property var win
    readonly property var selection: win.selection
    readonly property bool open: selection.length > 0 && win.renaming === ""

    // Centered under the files (FilesWindow sets `area`), but never off the left edge.
    property Item area: parent
    // Without the words on the buttons when the files are narrow (details panel open).
    readonly property bool compact: area.width < 620
    x: Math.max(area.x + 8, area.x + (area.width - width) / 2)
    y: parent.height - height - (open ? 12 : 0)
    opacity: open ? 1 : 0
    visible: opacity > 0
    width: row.implicitWidth + 8
    height: 38
    radius: 19
    color: root.win.floatColor
    border.width: 1
    border.color: Theme.line
    Behavior on opacity { NumberAnimation { duration: 200 } }
    Behavior on y { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease } }

    // Clicks on the bar do not reach the files below.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Row {
        id: row
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 12
            rightPadding: 8
            text: {
                const count = Tr.i18np("%1 selected", "%1 selected", root.selection.length)
                const bytes = root.selection.filter(e => !e.d).reduce((sum, e) => sum + e.s, 0)
                return bytes > 0 ? count + " · " + root.win.sizeText(bytes) : count
            }
            color: Theme.txt
            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold; features: { "tnum": 1 } }
        }
        BarButton {
            visible: !root.win.inTrash
            text: Tr.i18nc("action on the selection", "Copy")
            icon: root.win.actions.copyIcon
            hint: "Ctrl+C"
            onClicked: root.win.actions.copy(root.win.selectedPaths(), false)
        }
        BarButton {
            visible: !root.win.inTrash
            text: Tr.i18nc("action on the selection", "Cut")
            icon: "M6.5 4.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5zM6.5 14.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5zM8.6 8.2L19 17M8.6 15.8L19 7"
            hint: "Ctrl+X"
            onClicked: root.win.actions.copy(root.win.selectedPaths(), true)
        }
        BarButton {
            visible: !root.win.inTrash && root.selection.length === 1
            text: Tr.i18nc("action on the selection", "Rename")
            icon: root.win.actions.penIcon
            hint: "F2"
            onClicked: root.win.startRename(root.selection[0])
        }
        BarButton {
            visible: !root.win.showDetails
            text: Tr.i18n("Details")
            icon: root.win.icons.info
            hint: "Alt+Enter"
            onClicked: root.win.openDetails()
        }
        BarButton {
            visible: root.win.inTrash
            text: Tr.i18nc("action on the selection in the Trash", "Restore")
            icon: "M4.5 12a7.5 7.5 0 1 0 2.2-5.3M4.5 4.5v4h4"
            onClicked: root.win.actions.restore(root.win.selectedPaths())
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 18
            color: Theme.line
        }
        BarButton {
            danger: true
            text: root.win.inTrash ? Tr.i18nc("action on the selection in the Trash", "Delete for good")
                                   : Tr.i18nc("action on the selection", "Move to Trash")
            icon: root.win.actions.trashIcon
            hint: "Delete"
            onClicked: root.win.deleteSelection(false)
        }
        BarButton {
            icon: "M6 6l12 12M18 6L6 18"
            hint: Tr.i18nc("tooltip of the button closing the selection bar", "Clear the selection (Esc)")
            onClicked: root.win.clearSelection()
        }
    }

    component BarButton: Rectangle {
        id: button
        property string text
        property string icon
        property string hint
        property bool danger: false
        signal clicked()

        anchors.verticalCenter: parent?.verticalCenter
        width: line.implicitWidth + (text && !root.compact ? 22 : 16)
        height: 30
        radius: 15
        color: mouse.containsMouse ? Theme.hover : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: text || hint

        Row {
            id: line
            anchors.centerIn: parent
            spacing: 6
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: 15
                height: 15
                path: button.icon
                color: button.danger ? "#d93a40" : Theme.txt
            }
            Text {
                visible: button.text !== "" && !root.compact
                anchors.verticalCenter: parent.verticalCenter
                text: button.text
                color: button.danger ? "#d93a40" : Theme.txt
                font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: button.clicked()
        }
        ToolTip_ {
            show: mouse.containsMouse && (button.hint !== "" || root.compact)
            text: root.compact && button.text ? (button.hint ? button.text + " (" + button.hint + ")" : button.text) : button.hint
        }
    }

    // A small label above the button after a moment.
    component ToolTip_: Rectangle {
        id: tip
        property bool show
        property string text
        visible: opacity > 0
        opacity: show && delay.done ? 1 : 0
        anchors { bottom: parent.top; bottomMargin: 8; horizontalCenter: parent.horizontalCenter }
        width: tipText.implicitWidth + 16
        height: 24
        radius: 8
        color: root.win.floatColor
        border.width: 1
        border.color: Theme.line
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Text {
            id: tipText
            anchors.centerIn: parent
            text: tip.text
            color: Theme.sub
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }
        Timer {
            id: delay
            property bool done: false
            interval: 600
            running: tip.show
            onTriggered: done = true
        }
        onShowChanged: if (!show) delay.done = false
    }
}
