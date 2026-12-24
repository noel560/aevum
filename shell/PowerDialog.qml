import QtQuick
import Quickshell
import Quickshell.Wayland

// "What would you like to do?" (powerDialog in the design): sleep, restart, shut down, log out.
// Opened by the power button. From the system menu and the launcher it gets a single action
// (choice) and then asks only about that. KWin animates opening and closing.
Scope {
    id: scope
    required property var screen
    property bool open: false
    // The action to confirm; null means any of the four can be chosen.
    property var choice: null
    signal closeRequested()

    readonly property var all: [SessionActions.suspend, SessionActions.reboot,
                                SessionActions.poweroff, SessionActions.logout]
    // When confirming, the first one is Cancel (null).
    readonly property var choices: choice ? [null, choice] : all
    // Button selected with the keyboard. A confirmation starts on the action, so Enter runs it
    // at once; the choice among all four starts on none, so an accidental Enter has no effect.
    property int selected: -1
    onOpenChanged: if (open) selected = choice ? 1 : -1

    function step(by) {
        selected = selected < 0 ? (by > 0 ? 0 : choices.length - 1)
            : (selected + by + choices.length) % choices.length
    }
    function run(index) {
        if (index < 0)
            return
        const picked = choices[index]
        closeRequested()
        picked?.action()
    }

    OverlayWindow {
        screen: scope.screen

        visible: scope.open
        // .scrim
        color: Qt.rgba(0, 8 / 255, 35 / 255, .35)

        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: scope.closeRequested()
        }

        Item {
            focus: true
            Keys.onEscapePressed: scope.closeRequested()
            Keys.onLeftPressed: scope.step(-1)
            Keys.onRightPressed: scope.step(1)
            Keys.onTabPressed: scope.step(1)
            Keys.onBacktabPressed: scope.step(-1)
            Keys.onReturnPressed: event => { if (!event.isAutoRepeat) scope.run(scope.selected) }
            Keys.onEnterPressed: event => { if (!event.isAutoRepeat) scope.run(scope.selected) }
        }

        Glass {
            id: panel
            anchors.centerIn: parent
            width: Math.min(scope.choice ? 320 : 380, parent.width - 24)
            height: col.height + 48
            radius: 30
            level: "panel"
            textShadow: true

            // A click on the panel must not close it.
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

            Column {
                id: col
                x: 24
                y: 24
                width: parent.width - 48

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: scope.choice?.question ?? Tr.i18n("What would you like to do?")
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: 18; weight: Font.Bold }
                }
                Text {
                    width: parent.width
                    topPadding: 6
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: Tr.i18n("Open applications will be closed.")
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: Theme.fontSize }
                }

                Item { width: 1; height: 20 }

                Row {
                    visible: scope.choice !== null
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    TextButton {
                        text: Tr.i18n("Cancel")
                        border { width: scope.selected === 0 ? 2 : 0; color: Theme.accent }
                        onClicked: scope.closeRequested()
                    }
                    TextButton {
                        primary: true
                        text: scope.choice?.label ?? ""
                        border { width: scope.selected === 1 ? 2 : 0; color: palette.windowText }
                        onClicked: scope.run(1)
                    }
                }

                Row {
                    visible: scope.choice === null
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14

                    Repeater {
                        model: scope.choice ? [] : scope.all

                        Column {
                            id: choice
                            required property var modelData
                            required property int index
                            readonly property bool current: ma.containsMouse || scope.selected === index
                            width: 68
                            spacing: 7

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 52
                                height: 52
                                radius: 26
                                color: choice.current ? Theme.accent : palette.midlight
                                Icon {
                                    anchors.centerIn: parent
                                    width: 20
                                    height: 20
                                    path: choice.modelData.icon
                                    color: choice.current ? "white" : palette.windowText
                                }
                                MouseArea {
                                    id: ma
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: scope.run(choice.index)
                                }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: choice.modelData.label
                                color: palette.windowText
                                font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                            }
                        }
                    }
                }

                Item { visible: scope.choice === null; width: 1; height: 22 }

                TextButton {
                    visible: scope.choice === null
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Tr.i18n("Cancel")
                    onClicked: scope.closeRequested()
                }
            }
        }
    }
}
