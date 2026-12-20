import QtQuick
import Quickshell
import Quickshell.Wayland

// Super+P: how the screens are used. Pressing the keys again moves on, Enter or a click
// applies; the change has to be kept within the countdown like any other (Displays.qml).
Scope {
    id: scope
    property bool open: false
    // The screen it was asked for on.
    property string screenName
    property int selected: 0

    readonly property var choices: {
        if (displays.all.length < 2)
            return []
        const single = displays.ordered.map(o => ({
            value: "only:" + o.name, label: Tr.i18n("Only “%1”", displays.screenName(o)),
            icon: "M4 5h16v11H4zM9 20h6M12 16v4" }))
        return [{ value: "extend", label: Tr.i18nc("screens: one desktop over all of them", "Extend"),
                  icon: "M3 6h8v9H3zM13 6h8v9h-8zM7 19h10" },
                { value: "duplicate", label: Tr.i18nc("screens: the same picture on all of them", "Duplicate"),
                  icon: "M3 5h12v9H3zM9 10h12v9H9z" }].concat(single)
    }
    readonly property string current: displays.layout === "only" ? "only:" + displays.outputs[0]?.name
        : displays.layout

    // The keys, or qs ipc call display toggle.
    function request(name) {
        if (displays.pending)
            return
        if (open) {
            step(1)
            return
        }
        screenName = name
        open = true
        selected = Math.max(0, choices.findIndex(c => c.value === current))
        displays.refresh()
    }
    function step(by) {
        if (choices.length)
            selected = (selected + by + choices.length) % choices.length
    }
    function apply(index) {
        const choice = choices[index]?.value
        open = false
        if (!choice || choice === current)
            return
        if (choice === "extend")
            displays.extend()
        else if (choice === "duplicate")
            displays.duplicate()
        else
            displays.only(choice.slice(5))
    }

    function screenOf(name) {
        return Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
    }

    Displays {
        id: displays
        onLoaded: if (scope.open)
            scope.selected = Math.max(0, scope.choices.findIndex(c => c.value === scope.current))
    }

    RevertDialog {
        visible: displays.asking
        screen: scope.screenOf(displays.changed)
        seconds: displays.left
        onKeep: displays.keep()
        onRevert: displays.revert()
    }

    OverlayWindow {
        visible: scope.open
        screen: scope.screenOf(scope.screenName)
        color: Qt.rgba(0, 8 / 255, 35 / 255, .25)
        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        onVisibleChanged: if (visible) keys.forceActiveFocus()

        MouseArea { anchors.fill: parent; onClicked: scope.open = false }

        Item {
            id: keys
            focus: true
            Keys.onEscapePressed: scope.open = false
            Keys.onLeftPressed: scope.step(-1)
            Keys.onRightPressed: scope.step(1)
            Keys.onTabPressed: scope.step(1)
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) scope.apply(scope.selected) }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) scope.apply(scope.selected) }
        }

        Glass {
            id: panel
            anchors.centerIn: parent
            // All tiles in one row where they fit.
            width: Math.min(scope.choices.length ? scope.choices.length * 156 + 24 : 352, parent.width - 24)
            height: tiles.height + 32
            radius: 30
            level: "panel"
            textShadow: true

            MouseArea { anchors.fill: parent }

            Flow {
                id: tiles
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 8

                Text {
                    visible: !scope.choices.length
                    width: 320
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: Tr.i18n("Only one screen is connected.")
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                }

                Repeater {
                    model: scope.choices
                    Rectangle {
                        id: tile
                        required property var modelData
                        required property int index
                        width: 148
                        height: 104
                        radius: 18
                        color: scope.selected === index ? palette.midlight : palette.light
                        border.width: scope.selected === index ? 2 : 0
                        border.color: Theme.accent
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.label

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            spacing: 8
                            Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 34
                                height: 34
                                path: tile.modelData.icon
                            }
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                text: tile.modelData.label
                                textFormat: Text.PlainText
                                color: palette.windowText
                                font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                            }
                        }
                        // What is in use now.
                        Rectangle {
                            visible: tile.modelData.value === scope.current
                            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 6 }
                            width: 18
                            height: 3
                            radius: 1.5
                            color: Theme.accent
                        }
                        MouseArea { anchors.fill: parent; onClicked: scope.apply(tile.index) }
                    }
                }
            }
        }
    }
}
