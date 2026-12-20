import QtQuick
import Quickshell
import Quickshell.Wayland

// "Keep these display settings?" over the screen that changed, with the countdown of the
// guard (Displays.qml). Used by Settings and by the shell. KWin animates opening and closing.
OverlayWindow {
    id: window
    property int seconds: 0
    signal keep()
    signal revert()

    // .scrim
    color: Qt.rgba(0, 8 / 255, 35 / 255, .35)
    BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

    // Button selected with the keyboard; none on open, so an accidental Enter keeps nothing.
    property int selected: -1
    onVisibleChanged: if (visible) selected = -1

    Item {
        focus: true
        Keys.onEscapePressed: window.revert()
        Keys.onLeftPressed: window.selected = 0
        Keys.onRightPressed: window.selected = 1
        Keys.onTabPressed: window.selected = (window.selected + 1) % 2
        Keys.onReturnPressed: event => {
            if (event.isAutoRepeat || window.selected < 0)
                return
            window.selected === 1 ? window.keep() : window.revert()
        }
    }

    Glass {
        id: panel
        anchors.centerIn: parent
        width: Math.min(380, parent.width - 24)
        height: col.height + 48
        radius: 30
        level: "panel"
        textShadow: true

        Column {
            id: col
            x: 24
            y: 24
            width: parent.width - 48

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Tr.i18n("Keep these display settings?")
                color: palette.windowText
                font { family: Theme.font; pixelSize: 18; weight: Font.Bold }
            }
            Text {
                width: parent.width
                topPadding: 6
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Tr.i18np("The previous settings come back in %1 second.",
                               "The previous settings come back in %1 seconds.", window.seconds)
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }

            Item { width: 1; height: 20 }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8

                TextButton {
                    text: Tr.i18nc("button: back to the previous display settings", "Revert")
                    border { width: window.selected === 0 ? 2 : 0; color: Theme.accent }
                    onClicked: window.revert()
                }
                TextButton {
                    primary: true
                    text: Tr.i18nc("button: keep the new display settings", "Keep")
                    border { width: window.selected === 1 ? 2 : 0; color: palette.windowText }
                    onClicked: window.keep()
                }
            }
        }
    }
}
