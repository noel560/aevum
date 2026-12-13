import QtQuick
import Quickshell
import ".."

// Wi-Fi: on/off and the networks around (NetworkManager, Net.qml). The page is only listed on
// a machine with a Wi-Fi adapter.
Page {
    id: page
    targets: ({ wifi: power, networks: networks })

    // The open network row and what went wrong (NetworkRow.qml).
    property string selected: ""
    property string error: ""

    // Looking for networks only while the page is shown.
    Binding { target: Net; property: "scanning"; value: page.visible && Net.wifiOn }
    onVisibleChanged: if (!visible) {
        selected = ""
        error = ""
    }

    Section {
        id: power
        width: parent.width
        note: Net.blocked ? Tr.i18n("Wi-Fi is disabled by a hardware switch.") : ""

        Card {
            width: parent.width
            SettingRow {
                text: "Wi-Fi"
                Toggle {
                    enabled: !Net.blocked
                    opacity: enabled ? 1 : .4
                    checked: Net.wifiOn && !Net.blocked
                    label: "Wi-Fi"
                    onToggled: Net.toggle()
                }
            }
        }
    }

    Section {
        id: networks
        visible: Net.wifiOn && !Net.blocked
        width: parent.width
        title: Tr.i18n("Networks")

        Card {
            width: parent.width

            Text {
                visible: !rows.count
                width: parent.width
                height: 44
                verticalAlignment: Text.AlignVCenter
                text: Tr.i18n("Searching for networks…")
                color: Theme.sub
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }

            Repeater {
                id: rows
                // ScriptModel keeps the rows when the list is reordered: the typed password is not lost.
                model: ScriptModel { values: Net.networks }

                NetworkRow {
                    // The card has its own margin, the row's highlight reaches into it.
                    x: -8
                    width: parent.width + 16
                    owner: page
                    detailed: true
                }
            }
        }
    }
}
