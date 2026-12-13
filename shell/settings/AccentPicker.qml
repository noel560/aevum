import QtQuick
import ".."
import "../accent.js" as Accent

// The colors of the design as dots, and a picker for any other color: a saturation and
// brightness square, a hue strip and a hex field.
Card {
    id: root

    signal expanded()

    readonly property var presets: [
        { color: "#1677ff", name: Tr.i18nc("color", "Blue") },
        { color: "#7c5cff", name: Tr.i18nc("color", "Purple") },
        { color: "#e5467e", name: Tr.i18nc("color", "Pink") },
        { color: "#f07b12", name: Tr.i18nc("color", "Orange") },
        { color: "#0f9f8c", name: Tr.i18nc("color", "Green") }
    ]
    readonly property bool custom: !presets.some(preset => preset.color === Config.accent)
    property bool open: false

    // The color being edited in the picker.
    property real hue: 0
    property real saturation: 1
    property real value: 1
    readonly property string picked: String(Qt.hsva(hue, saturation, value, 1))
    readonly property string result: Accent.usable(picked)

    function load(color) {
        const c = Qt.color(color)
        hue = Math.max(0, c.hsvHue)
        saturation = c.hsvSaturation
        value = c.hsvValue
    }
    function apply() { Config.setAccent(picked) }
    function toggle() {
        open = !open
        if (open) {
            load(Config.accent)
            expanded()
        }
    }

    Column {
        width: parent.width
        topPadding: 6
        bottomPadding: 6
        spacing: 14

        Row {
            spacing: 12

            Repeater {
                model: root.presets
                Dot {
                    required property var modelData
                    name: modelData.name
                    fill: modelData.color
                    selected: Config.accent === modelData.color
                    onClicked: {
                        Config.setAccent(modelData.color)
                        root.open = false
                    }
                }
            }
            Dot {
                name: Tr.i18n("Custom color")
                fill: root.custom ? Config.accent : "transparent"
                rainbow: !root.custom
                selected: root.custom
                onClicked: root.toggle()
            }
        }

        Column {
            visible: root.open
            width: parent.width
            spacing: 12

            // Saturation from left to right, brightness from bottom to top.
            Item {
                width: Math.min(340, parent.width)
                height: 160

                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "white" }
                        GradientStop { position: 1; color: Qt.hsva(root.hue, 1, 1, 1) }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: "black" }
                    }
                }
                Knob {
                    x: root.saturation * parent.width - width / 2
                    y: (1 - root.value) * parent.height - height / 2
                    color: root.picked
                }
                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    function pick(mouse) {
                        root.saturation = Math.max(0, Math.min(1, mouse.x / width))
                        root.value = 1 - Math.max(0, Math.min(1, mouse.y / height))
                    }
                    onPressed: mouse => pick(mouse)
                    onPositionChanged: mouse => pick(mouse)
                    onReleased: root.apply()
                }
            }

            // Hue.
            Item {
                width: Math.min(340, parent.width)
                height: 18

                Rectangle {
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                    height: 10
                    radius: 5
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#ff0000" }
                        GradientStop { position: 1 / 6; color: "#ffff00" }
                        GradientStop { position: 2 / 6; color: "#00ff00" }
                        GradientStop { position: 3 / 6; color: "#00ffff" }
                        GradientStop { position: 4 / 6; color: "#0000ff" }
                        GradientStop { position: 5 / 6; color: "#ff00ff" }
                        GradientStop { position: 1; color: "#ff0000" }
                    }
                }
                Knob {
                    x: root.hue * parent.width - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: Qt.hsva(root.hue, 1, 1, 1)
                }
                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    // Just below 1: a hue of 1 is read back as 0.
                    function pick(mouse) { root.hue = Math.max(0, Math.min(.999, mouse.x / width)) }
                    onPressed: mouse => pick(mouse)
                    onPositionChanged: mouse => pick(mouse)
                    onReleased: root.apply()
                }
            }

            Row {
                spacing: 10

                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: root.result
                    border { width: 1; color: Theme.line }
                }
                Rectangle {
                    width: 104
                    height: 30
                    radius: 10
                    color: Theme.fill2
                    border { width: field.activeFocus ? 2 : 1; color: field.activeFocus ? Theme.accent : Theme.line }

                    TextInput {
                        id: field
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        verticalAlignment: TextInput.AlignVCenter
                        activeFocusOnTab: true
                        maximumLength: 7
                        clip: true
                        color: Theme.txt
                        selectionColor: Theme.accent
                        selectedTextColor: "white"
                        font { family: Theme.monoFont; pixelSize: 13 }
                        // Follows the picker, except while being typed into.
                        Binding on text {
                            when: !field.activeFocus
                            value: root.result
                            restoreMode: Binding.RestoreNone
                        }
                        onAccepted: {
                            const color = Accent.usable(text)
                            if (color) {
                                root.load(color)
                                root.apply()
                                text = color
                            }
                        }
                    }
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.WordWrap
                text: Tr.i18n("Colors that would be hard to read are made a little darker or lighter.")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
        }
    }

    component Knob: Rectangle {
        width: 18
        height: 18
        radius: 9
        border { width: 3; color: "white" }
    }

    component Dot: Item {
        id: dot
        property string name
        property color fill
        property bool rainbow: false
        property bool selected: false
        signal clicked()

        width: 34
        height: 34
        activeFocusOnTab: true
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Accessible.role: Accessible.Button
        Accessible.name: name

        // Ring around the chosen one.
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: dot.selected ? 2 : dot.activeFocus || mouse.containsMouse ? 1 : 0
            border.color: dot.selected || dot.activeFocus ? Theme.accent : Theme.sub
        }
        Rectangle {
            anchors.centerIn: parent
            width: 24
            height: 24
            radius: 12
            color: dot.fill
            border { width: 1; color: Theme.line }
            gradient: dot.rainbow ? rainbowFill : null

            Gradient {
                id: rainbowFill
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#e5467e" }
                GradientStop { position: .35; color: "#f0b412" }
                GradientStop { position: .65; color: "#12b58c" }
                GradientStop { position: 1; color: "#5c6cff" }
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: dot.clicked()
        }
    }
}
