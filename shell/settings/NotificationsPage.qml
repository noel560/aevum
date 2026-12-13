import QtQuick
import ".."

// Notifications: Do Not Disturb, full screen, and each app that has sent one.
Page {
    id: page

    targets: ({ dnd: quietSection, quietFull: quietSection, notifyApps: appSection })

    readonly property var muted: Array.from(Config.mutedApps)
    readonly property var apps: NotificationApps.apps.slice()
        .sort((a, b) => NotificationApps.nameOf(a).localeCompare(NotificationApps.nameOf(b)))

    function setAllowed(id, allowed) {
        Config.mutedApps = allowed ? muted.filter(m => m !== id) : muted.concat([id])
    }

    Section {
        id: quietSection
        width: parent.width

        Card {
            width: parent.width
            SettingRow {
                text: Tr.i18n("Do Not Disturb")
                detail: Tr.i18n("Nothing pops up; it stays in the list.")
                Toggle {
                    label: Tr.i18n("Do Not Disturb")
                    checked: Config.dnd
                    onToggled: on => Config.dnd = on
                }
            }
            SettingRow {
                text: Tr.i18n("Hide in full screen")
                detail: Tr.i18n("During games and videos.")
                Toggle {
                    label: Tr.i18n("Hide in full screen")
                    checked: Config.quietFull
                    onToggled: on => Config.quietFull = on
                }
            }
        }
    }

    Section {
        id: appSection
        width: parent.width
        title: Tr.i18n("Applications")
        note: page.apps.length ? Tr.i18n("A turned off application does not show up in the list either. Urgent warnings still appear.")
                               : Tr.i18n("An application appears here after its first notification.")

        Card {
            width: parent.width
            visible: page.apps.length > 0

            Repeater {
                model: page.apps

                Item {
                    id: row
                    required property var modelData
                    readonly property string name: NotificationApps.nameOf(modelData)

                    width: parent.width
                    height: 44

                    Image {
                        id: icon
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26
                        height: 26
                        source: NotificationApps.iconOf(row.modelData)
                        sourceSize: Qt.size(52, 52)
                        mipmap: true
                    }
                    IconChip {
                        anchors.centerIn: icon
                        visible: icon.status !== Image.Ready
                        size: 26
                        color: Theme.accent
                        icon: "M6 16v-5a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4"
                    }
                    Text {
                        anchors { left: icon.right; leftMargin: 10; right: allowed.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        elide: Text.ElideRight
                        text: row.name
                        textFormat: Text.PlainText
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    }
                    Toggle {
                        id: allowed
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        label: Tr.i18n("Notifications of %1", row.name)
                        checked: !page.muted.includes(row.modelData.id)
                        onToggled: on => page.setAllowed(row.modelData.id, on)
                    }
                }
            }
        }
    }
}
