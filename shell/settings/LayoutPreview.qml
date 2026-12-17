import QtQuick
import ".."

// Small drawing of a layout for the ready-made layouts (132 × 80): top bar, dock or taskbar.
Item {
    id: root
    // Layout keys (Config.layoutDefaults) that differ from the defaults.
    property var values: ({})
    readonly property var v: Object.assign({}, Config.layoutDefaults, values)
    readonly property color ink: Theme.dark ? Qt.rgba(1, 1, 1, .55) : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .45)
    readonly property color soft: Theme.dark ? Qt.rgba(1, 1, 1, .22) : Qt.rgba(1, 1, 1, .9)

    width: 132
    height: 80

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.dark ? "#2a3566" : "#bcd3ff" }
            GradientStop { position: 1; color: Theme.dark ? "#3b2d64" : "#e5d3ff" }
        }
    }
    // Top bar: two capsules.
    Rectangle { visible: root.v.topBar; x: 5; y: 4; width: 26; height: 7; radius: 3.5; color: root.soft }
    Rectangle { visible: root.v.topBar; x: parent.width - 39; y: 4; width: 34; height: 7; radius: 3.5; color: root.soft }
    // Dock.
    Rectangle {
        visible: root.v.appBar === "dock"
        x: (parent.width - width) / 2
        y: parent.height - height - 4
        width: 56
        height: 11
        radius: 4
        color: root.soft
        Row {
            anchors.centerIn: parent
            spacing: 3
            Repeater {
                model: 6
                Rectangle { width: 6; height: 6; radius: 2; color: root.ink }
            }
        }
    }
    // Taskbar.
    Rectangle {
        visible: root.v.appBar === "taskbar"
        readonly property bool floating: root.v.taskbarFloat
        x: floating ? 6 : 0
        y: parent.height - height - (floating ? 4 : 0)
        width: parent.width - (floating ? 12 : 0)
        height: 11
        radius: floating ? 4 : 0
        color: root.soft
        Rectangle { x: 4; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 2; color: Theme.accent }
        Row {
            x: root.v.taskbarCenter ? (parent.width - width) / 2 : 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Repeater {
                model: 4
                Rectangle { width: root.v.taskbarLabels ? 16 : 6; height: 6; radius: 2; color: root.ink }
            }
        }
        // The top bar's buttons, when there is no top bar.
        Rectangle {
            visible: !root.v.topBar
            anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
            width: 18
            height: 5
            radius: 2.5
            color: root.ink
        }
    }
}
