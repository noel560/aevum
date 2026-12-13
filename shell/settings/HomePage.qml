import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Start page: greeting and every page as a tile, grouped like the sidebar.
Page {
    id: page

    // The pages of the window (SettingsWindow.qml); the home page itself has no category.
    property var pages: []
    signal picked(string id)

    readonly property var categories: pages.map(p => p.category)
        .filter((c, i, all) => c && all.indexOf(c) === i)

    // The full name of the account, the user name without one.
    property string name: Quickshell.env("USER") || ""
    Process {
        running: true
        command: ["sh", "-c", 'getent passwd "$(id -u)" | cut -d: -f5 | cut -d, -f1']
        stdout: StdioCollector { onStreamFinished: if (text.trim()) page.name = text.trim() }
    }

    Item {
        width: parent.width
        height: 68

        Rectangle {
            id: avatar
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            width: 52
            height: 52
            radius: 26
            color: Theme.accent
            Text {
                anchors.centerIn: parent
                text: page.name.charAt(0).toUpperCase()
                color: "white"
                font { family: Theme.font; pixelSize: 21; weight: Font.DemiBold }
            }
        }
        Column {
            anchors { left: avatar.right; leftMargin: 14; right: parent.right; verticalCenter: parent.verticalCenter }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: Tr.i18nc("greeting with the name of the user", "Hi, %1!", page.name)
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: 19; weight: Font.Bold }
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: Tr.i18n("What would you like to set up?")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
        }
    }

    Repeater {
        model: page.categories

        Column {
            id: group
            required property string modelData
            width: parent.width
            spacing: 8
            bottomPadding: 6

            Text {
                text: group.modelData
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                leftPadding: 2
                topPadding: 4
            }
            Flow {
                id: tiles
                width: parent.width
                spacing: 8
                readonly property int columns: Math.max(1, Math.floor((width + spacing) / (190 + spacing)))

                Repeater {
                    model: page.pages.filter(p => p.category === group.modelData)

                    Tile {
                        required property var modelData
                        width: Math.floor((tiles.width - (tiles.columns - 1) * tiles.spacing) / tiles.columns)
                        title: modelData.name
                        note: modelData.note
                        icon: modelData.icon
                        chipColor: modelData.color
                        onClicked: page.picked(modelData.id)
                    }
                }
            }
        }
    }
}
