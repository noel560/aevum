import QtQuick
import ".."

// On/off switch (.sw in the design).
Rectangle {
    id: root
    property bool checked: false
    property string label     // for screen readers
    signal toggled(bool checked)

    width: 42
    height: 25
    radius: height / 2
    color: checked ? Theme.accent : Theme.dark ? Theme.fill2 : Qt.rgba(30 / 255, 45 / 255, 90 / 255, .2)
    border.width: activeFocus ? 2 : 0
    border.color: Theme.txt
    activeFocusOnTab: true
    Keys.onReturnPressed: toggled(!checked)
    Keys.onSpacePressed: toggled(!checked)
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.checked: checked
    Behavior on color { ColorAnimation { duration: 180 } }

    Rectangle {
        x: root.checked ? parent.width - width - 3 : 3
        anchors.verticalCenter: parent.verticalCenter
        width: 19
        height: 19
        radius: 9.5
        color: "white"
        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; onClicked: root.toggled(!root.checked) }
}
