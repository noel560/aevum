import QtQuick
import ".."

// One choice of a group. Space or a click picks it; the arrows move to the neighbour and pick
// that. Enter is left to the wizard (next step).
FocusScope {
    id: root
    property bool selected: false
    readonly property bool isChoice: true
    readonly property bool hovered: mouse.containsMouse
    property string label
    signal picked()

    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: label
    Accessible.checked: selected

    Keys.onSpacePressed: picked()
    Keys.onPressed: event => {
        const step = event.key === Qt.Key_Right || event.key === Qt.Key_Down ? 1
            : event.key === Qt.Key_Left || event.key === Qt.Key_Up ? -1 : 0
        if (!step)
            return
        event.accepted = true
        const other = nextItemInFocusChain(step > 0)
        if (other && other.isChoice) {
            other.forceActiveFocus(Qt.TabFocusReason)
            other.picked()
        }
    }
    MouseArea {
        id: mouse
        z: 1
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            root.forceActiveFocus()
            root.picked()
        }
    }
}
