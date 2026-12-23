import QtQuick
import Quickshell.Services.Pipewire
import ".."

// Volume, mute and the choice of device for one direction (output or input).
Card {
    id: root
    property var devices: []
    property var current: null         // the default PwNode
    property var audio: null           // its volume and mute
    property bool feedback: false      // a sound when the slider is let go (output)
    signal picked(var node)

    Item {
        visible: root.audio !== null
        width: parent.width
        height: 46

        LevelSlider {
            anchors { left: parent.left; right: percent.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            value: root.audio ? root.audio.volume : 0
            opacity: root.audio?.muted ? .45 : 1
            onMoved: value => {
                root.audio.muted = false
                root.audio.volume = value
            }
            onReleased: if (root.feedback && root.audio.volume > 0) Sounds.play("volume")
        }
        Text {
            id: percent
            anchors { right: mute.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            width: 40
            horizontalAlignment: Text.AlignRight
            text: root.audio ? Math.round(root.audio.volume * 100) + "%" : ""
            color: Theme.txt
            font { family: Theme.font; pixelSize: 12; features: { "tnum": 1 } }
        }
        TextButton {
            id: mute
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            primary: root.audio?.muted ?? false
            text: root.audio?.muted ? Tr.i18nc("button: the device is muted", "Muted") : Tr.i18nc("button: mute the device", "Mute")
            onClicked: root.audio.muted = !root.audio.muted
        }
    }

    Repeater {
        model: root.devices

        Rectangle {
            id: device
            required property var modelData
            readonly property bool selected: root.current !== null && root.current.id === modelData.id
            width: parent.width
            height: 36
            radius: 10
            color: mouse.containsMouse ? Theme.hover : "transparent"
            border.width: activeFocus ? 2 : 0
            border.color: Theme.accent
            activeFocusOnTab: true
            Keys.onReturnPressed: root.picked(modelData)
            Keys.onSpacePressed: root.picked(modelData)

            Text {
                anchors { left: parent.left; leftMargin: 6; right: check.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: device.modelData.description || device.modelData.nickname || device.modelData.name
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: device.selected ? Font.DemiBold : Font.Normal }
            }
            Icon {
                id: check
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                // Not `visible`: Icon reads that one while it is being made, before the ids out here
                // resolve, and the binding fails with a warning (as in WindowButtons.qml).
                opacity: device.selected ? 1 : 0
                color: Theme.accentInk
                path: Icons.check
            }
            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.picked(device.modelData) }
        }
    }
}
