import QtQuick
import ".."

// The backups that can be restored: those made before a change and complete enough to start.
Page {
    id: page

    required property UpdateData data
    // The question is the Update page's; it shows the result too.
    signal picked(var backup)

    readonly property var usable: data.backups.filter(b => b.kind !== "post" && b.usable)
    readonly property bool locked: data.busy || data.pending

    Item {
        width: parent.width
        height: intro.height + 12
        Text {
            id: intro
            x: 14
            y: 4
            width: parent.width - 28
            wrapMode: Text.Wrap
            text: Tr.i18n("Before an update and an installation the computer makes a backup by itself. It holds the system and its programs, not your files, so keep a copy of those somewhere else.")
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }

    Card {
        visible: page.usable.length > 0
        width: parent.width

        Repeater {
            model: page.usable
            SettingRow {
                required property var modelData
                required property int index
                text: UpdateTexts.backupName(modelData.description)
                detail: index === 0 ? Tr.i18nc("%1 is like 'today, 14:05'", "%1 · latest", UpdateTexts.when(modelData.time))
                    : UpdateTexts.when(modelData.time)
                ActionButton {
                    height: 30
                    enabled: !page.locked
                    text: Tr.i18nc("button: restores a backup", "Restore")
                    onClicked: page.picked(modelData)
                }
            }
        }
    }

    Text {
        visible: page.data.listLoaded && !page.usable.length
        x: 14
        width: parent.width - 28
        wrapMode: Text.Wrap
        text: Tr.i18n("There is no backup to go back to yet.")
        color: Theme.txt
        font { family: Theme.font; pixelSize: 13 }
    }

    Item {
        width: parent.width
        height: note.height + 16
        Text {
            id: note
            x: 14
            y: 10
            width: parent.width - 28
            wrapMode: Text.Wrap
            text: Tr.i18n("If the desktop does not even start: turn the computer on, and choose “Saved states” in the menu that appears first.")
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
}
