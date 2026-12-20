import QtQuick
import Quickshell
import Quickshell.Wayland

// Calendar and notifications (#cal in the design) under the clock button: notifications on top,
// the month below. KWin animates opening and closing, like the control center (namespace: utility).
OverlayWindow {
    id: root
    property bool open: false
    property bool compact: false
    // Where it opens: next to the button that opened it ({ edge, inset, along }, Layout.place);
    // null: at the top right, under the top bar.
    property var anchor: null
    function placed(width, height) {
        return Layout.place(anchor ?? { edge: "top", inset: compact ? Theme.barCompact + 8 : Theme.barZone + 4, along: screen.width },
                            width, height, screen.width, screen.height)
    }
    signal closeRequested()

    // How many months away from the current one.
    property int monthOffset: 0
    readonly property date today: Clock.date
    readonly property date month: new Date(today.getFullYear(), today.getMonth() + monthOffset, 1)
    // The week starts as set, otherwise as usual in the locale (0 = Sunday); this many empty
    // cells before the 1st.
    readonly property int firstDay: Config.weekStart >= 0 ? Config.weekStart : Clock.locale.firstDayOfWeek
    readonly property int lead: (month.getDay() - firstDay + 7) % 7
    readonly property int days: new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate()

    onOpenChanged: {
        if (open)
            monthOffset = 0
        Notifications.viewers += open ? 1 : -1
    }
    // If the screen is unplugged with the panel open, the counter must not get stuck.
    Component.onDestruction: if (open) Notifications.viewers--

    visible: open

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
        // From the screen size: the window is not sized yet when it opens.
        readonly property point at: root.placed(width, height)
        x: at.x
        y: at.y
        width: Math.min(320, root.width - 20)
        height: content.implicitHeight + pad * 2
        radius: 28
        level: "panel"
        textShadow: true

        // A click on the panel must not close it.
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
                text: Tr.i18n("No notifications")
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }

            Item {
                visible: Notifications.history.length > 0
                width: parent.width
                height: 30

                Text {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.i18n("Notifications")
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                }
                TextButton {
                    anchors.right: parent.right
                    text: Tr.i18n("Clear All")
                    onClicked: Notifications.clear()
                }
            }

            // With many notifications only the list scrolls, the calendar stays in place.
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
                            color: palette.light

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
                color: palette.shadow
            }

            Item {
                width: parent.width
                height: 30

                Text {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: Clock.locale.toString(root.month, Tr.i18nc("month heading of the calendar, Qt date format", "MMMM yyyy"))
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    // Back to the current month.
                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.monthOffset = 0 }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 6
                    RoundButton {
                        width: 30; height: 30; radius: 15
                        path: Icons.chevronLeft
                        onClicked: root.monthOffset--
                    }
                    RoundButton {
                        width: 30; height: 30; radius: 15
                        path: Icons.chevronRight
                        onClicked: root.monthOffset++
                    }
                }
            }

            // Always six weeks, so the panel height does not jump when paging.
            Grid {
                width: parent.width
                columns: 7
                rowSpacing: 2

                Repeater {
                    model: [0, 1, 2, 3, 4, 5, 6].map(i => Clock.locale.dayName((root.firstDay + i) % 7, Locale.ShortFormat))
                    Text {
                        required property string modelData
                        width: content.width / 7
                        height: 24
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: palette.placeholderText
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
                            color: cell.isToday ? "white" : palette.windowText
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
