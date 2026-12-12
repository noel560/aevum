import QtQuick
import Quickshell
import Quickshell.Wayland

// „Mit szeretnél?” (powerDialog a tervben): alvás, újraindítás, leállítás, kijelentkezés.
// A rendszermenü és az indítópult nyitja. A nyitást és zárást a KWin animálja.
Scope {
    id: scope
    required property var screen
    property bool open: false
    signal closeRequested()

    readonly property var choices: [SessionActions.suspend, SessionActions.reboot,
                                    SessionActions.poweroff, SessionActions.logout]
    // Billentyűzettel kijelölt gomb; nyitáskor egyik sincs, hogy egy véletlen Enter ne hasson.
    property int selected: -1
    onOpenChanged: if (open) selected = -1

    function step(by) {
        selected = selected < 0 ? (by > 0 ? 0 : choices.length - 1)
            : (selected + by + choices.length) % choices.length
    }
    function run(index) {
        if (index < 0)
            return
        closeRequested()
        choices[index].action()
    }

    PanelWindow {
        screen: scope.screen

        visible: scope.open
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        // .scrim
        color: Qt.rgba(0, 8 / 255, 35 / 255, .35)
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "utility"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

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
            width: Math.min(380, parent.width - 24)
            height: col.height + 48
            radius: 30
            color: Qt.alpha(Theme.glass, Math.min(.95, Theme.glass.a + .1))

            // A panelre kattintás ne zárja be.
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

            Column {
                id: col
                x: 24
                y: 24
                width: parent.width - 48

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "Mit szeretnél?"
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 18; weight: Font.Bold }
                }
                Text {
                    width: parent.width
                    topPadding: 6
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "A megnyitott alkalmazások be fognak zárulni."
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: Theme.fontSize }
                }

                Item { width: 1; height: 20 }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14

                    Repeater {
                        model: scope.choices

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
                                color: choice.current ? Theme.accent : Theme.fill2
                                Icon {
                                    anchors.centerIn: parent
                                    width: 20
                                    height: 20
                                    path: choice.modelData.icon
                                    color: choice.current ? "white" : Theme.txt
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
                                color: Theme.txt
                                font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                            }
                        }
                    }
                }

                Item { width: 1; height: 22 }

                TextButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Mégse"
                    onClicked: scope.closeRequested()
                }
            }
        }
    }
}
