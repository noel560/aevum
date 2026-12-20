import QtQuick
import Quickshell

// Wi-Fi networks in the control center: connect, password, disconnect, forget.
Column {
    id: root
    property real maxHeight: 400
    // Name of the expanded network, and what went wrong.
    property string selected: ""
    property string error: ""
    signal back()

    function reset() {
        selected = ""
        error = ""
    }

    spacing: 10

    Item {
        width: parent.width
        height: 36

        RoundButton {
            path: "M14.5 6l-6 6 6 6"
            onClicked: root.back()
        }
        Text {
            x: 46
            anchors.verticalCenter: parent.verticalCenter
            text: Tr.i18n("Wi-Fi networks")
            color: palette.windowText
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
    }

    Text {
        visible: !Net.wifiOn || rows.count === 0
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        topPadding: 8
        bottomPadding: 8
        text: Net.blocked ? Tr.i18n("Wi-Fi is disabled by a hardware switch.")
            : !Net.wifiOn ? Tr.i18n("Wi-Fi is turned off.") : Tr.i18n("Searching for networks…")
        color: palette.placeholderText
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }

    Flickable {
        visible: Net.wifiOn && rows.count > 0
        width: parent.width
        height: Math.min(list.implicitHeight, root.maxHeight)
        contentHeight: list.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: list
            width: parent.width

            Repeater {
                id: rows
                // ScriptModel keeps the rows when the list is reordered: the typed password is not lost.
                model: ScriptModel { values: Net.networks }

                NetworkRow {
                    width: list.width
                    owner: root
                }
            }
        }
    }
}
