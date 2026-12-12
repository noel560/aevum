import QtQuick
import Quickshell
import Quickshell.Wayland

// Naptár és értesítések (#cal a tervben) az óra gombja alatt: felül az értesítések, alul a
// hónap. A nyitást és zárást a KWin animálja, mint a vezérlőközpontét (névtér: utility).
PanelWindow {
    id: root
    property bool open: false
    property bool compact: false
    signal closeRequested()

    // Hány hónappal lapoztak el a maitól.
    property int monthOffset: 0
    readonly property date today: Clock.date
    readonly property date month: new Date(today.getFullYear(), today.getMonth() + monthOffset, 1)
    // Hétfői kezdés: ennyi üres hely van az elseje előtt.
    readonly property int lead: (month.getDay() + 6) % 7
    readonly property int days: new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()

    onOpenChanged: {
        if (open)
            monthOffset = 0
        Notifications.viewers += open ? 1 : -1
    }
    // Ha a kijelzőt nyitott panel mellett húzzák ki, a számláló ne ragadjon be.
    Component.onDestruction: if (open) Notifications.viewers--

    visible: open
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "utility"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.closeRequested()
    }

    Item {
        focus: true
        Keys.onEscapePressed: root.closeRequested()
        Keys.onLeftPressed: root.monthOffset--
        Keys.onRightPressed: root.monthOffset++
    }

    Glass {
        id: panel
        readonly property int pad: 14
        x: root.width - width - Theme.barSide
        y: root.compact ? Theme.barCompact + 8 : Theme.barZone + 4
        width: Math.min(320, root.width - 20)
        height: content.implicitHeight + pad * 2
        radius: 28
        color: Qt.alpha(Theme.glass, Math.min(.95, Theme.glass.a + .1))

        // A panelre kattintás ne zárja be.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

        Column {
            id: content
            x: panel.pad
            y: panel.pad
            width: panel.width - panel.pad * 2
            spacing: 10

            Text {
                visible: Notifications.history.length === 0
                width: parent.width
                height: 40
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "Nincs értesítés"
                color: Theme.sub
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }

            Item {
                visible: Notifications.history.length > 0
                width: parent.width
                height: 30

                Text {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Értesítések"
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                }
                TextButton {
                    anchors.right: parent.right
                    text: "Mind törlése"
                    onClicked: Notifications.clear()
                }
            }

            // Sok értesítésnél csak a lista görög, a naptár a helyén marad.
            Flickable {
                visible: Notifications.history.length > 0
                width: parent.width
                height: Math.min(list.implicitHeight, Math.max(120, root.height - 420))
                contentHeight: list.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: list
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: ScriptModel { values: Notifications.history }

                        Rectangle {
                            id: note
                            required property var modelData
                            width: list.width
                            height: card.implicitHeight
                            radius: 18
                            color: Theme.fill

                            NotificationCard {
                                id: card
                                width: parent.width
                                height: implicitHeight
                                notification: note.modelData
                                onActivated: if (defaultAction) root.closeRequested()
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.line
            }

            Item {
                width: parent.width
                height: 30

                Text {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: Clock.locale.toString(root.month, "yyyy. MMMM")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    // Vissza a mai hónapra.
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.monthOffset = 0 }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 6
                    RoundButton {
                        width: 30; height: 30; radius: 15
                        path: "M14.5 6l-6 6 6 6"
                        onClicked: root.monthOffset--
                    }
                    RoundButton {
                        width: 30; height: 30; radius: 15
                        path: "M9.5 6l6 6-6 6"
                        onClicked: root.monthOffset++
                    }
                }
            }

            // Mindig hat hét, hogy lapozáskor ne ugráljon a panel magassága.
            Grid {
                width: parent.width
                columns: 7
                rowSpacing: 2

                Repeater {
                    model: ["H", "K", "Sze", "Cs", "P", "Szo", "V"]
                    Text {
                        required property string modelData
                        width: content.width / 7
                        height: 24
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
                    }
                }
                Repeater {
                    model: 42
                    Item {
                        id: cell
                        required property int index
                        readonly property int day: index - root.lead + 1
                        readonly property bool inMonth: day >= 1 && day <= root.days
                        readonly property bool isToday: inMonth && root.monthOffset === 0 && day === root.today.getDate()
                        width: content.width / 7
                        height: 30

                        Rectangle {
                            visible: cell.isToday
                            anchors.centerIn: parent
                            width: 30
                            height: 30
                            radius: 15
                            color: Theme.accent
                        }
                        Text {
                            visible: cell.inMonth
                            anchors.centerIn: parent
                            text: cell.day
                            color: cell.isToday ? "white" : Theme.txt
                            font { family: Theme.font; pixelSize: Theme.fontSize
                                   weight: cell.isToday ? Font.Bold : Font.Normal
                                   features: { "tnum": 1 } }
                        }
                    }
                }
            }
        }
    }
}
