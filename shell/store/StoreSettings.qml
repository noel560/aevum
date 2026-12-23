import QtQuick
import ".."
import "../settings"

Page {
    id: page
    required property var store

    SectionTitle { topPadding: 2; text: Tr.i18nc("where apps come from", "Source") }
    Card {
        width: page.width
        SettingRow {
            text: "Flathub"
            detail: Tr.i18n("Apps that run apart from the system")
        }
        Text {
            width: parent.width
            bottomPadding: 6
            wrapMode: Text.Wrap
            text: Tr.i18n("The apps come from Flathub. Your search words are not sent anywhere.")
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }

    SectionTitle { text: Tr.i18nc("page of the store", "Updates") }
    Card {
        width: page.width
        SettingRow {
            text: Tr.i18n("Update apps automatically")
            detail: Tr.i18n("In the background, when online, not on a metered connection.")
            Toggle {
                label: Tr.i18n("Update apps automatically")
                checked: page.store.autoUpdate
                onToggled: on => page.store.setAutoUpdate(on)
            }
        }
    }

    SectionTitle { text: Tr.i18n("App list") }
    Card {
        width: page.width
        SettingRow {
            text: Tr.i18n("Refresh the app list")
            detail: page.store.refreshing ? Tr.i18n("Downloading… %1%", page.store.refreshProgress)
                : Tr.i18n("It also refreshes itself")
            TextButton {
                outlined: true
                enabled: !page.store.refreshing
                text: Tr.i18nc("button: the app list", "Refresh")
                activeFocusOnTab: true
                Keys.onReturnPressed: clicked()
                Keys.onSpacePressed: clicked()
                onClicked: page.store.refresh(true)
            }
        }
    }
}
