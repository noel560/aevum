import QtQuick
import Quickshell.Io
import ".."

// Wallpaper: the built-in ones or a picture of the user.
Page {
    id: page

    // Whether the installed lock screen shows the wallpaper too.
    property bool lockFollows: false
    property bool browsing: false
    readonly property bool custom: Config.wallpaper.startsWith("/")

    targets: ({ wallpaper: wallpaperSection })

    Process {
        running: true
        command: ["sh", "-c", "[ ! -e \"${XDG_CONFIG_HOME:-$HOME/.config}/aevum/no-lockscreen\" ] "
            + "&& grep -q wallpaper.conf /usr/local/share/aevum/lock/contents/lockscreen/LockScreen.qml"]
        onExited: code => page.lockFollows = code === 0
    }

    // Brings the grid into view, once the column has grown.
    onBrowsingChanged: if (browsing) scroll.restart()
    Timer { id: scroll; interval: 50; onTriggered: page.show(browser) }

    Section {
        id: wallpaperSection
        width: parent.width
        note: page.lockFollows ? Tr.i18n("The lock screen shows this too.") : ""

        Column {
            width: parent.width
            spacing: 12

            Flow {
                width: parent.width
                spacing: 12

                Repeater {
                    model: [
                        { id: "aevum", label: Tr.i18nc("name of a wallpaper", "Wave") },
                        { id: "dawn", label: Tr.i18nc("name of a wallpaper", "Dawn") },
                        { id: "mint", label: Tr.i18nc("name of a wallpaper", "Mint") }
                    ]
                    ChoiceCard {
                        required property var modelData
                        label: modelData.label
                        selected: Config.wallpaper === modelData.id
                        onClicked: Config.setWallpaper(modelData.id)

                        Backdrop {
                            anchors.fill: parent
                            dark: Theme.dark
                            wallpaper: modelData.id
                        }
                    }
                }

                ChoiceCard {
                    label: Tr.i18n("Your picture…")
                    selected: page.custom
                    onClicked: page.browsing = !page.browsing

                    Icon {
                        anchors.centerIn: parent
                        width: 26
                        height: 26
                        color: Theme.sub
                        path: "M12 5v14M5 12h14"
                    }
                    Image {
                        anchors.fill: parent
                        visible: status === Image.Ready
                        source: page.custom ? "file://" + Config.wallpaper.split("/").map(encodeURIComponent).join("/") : ""
                        sourceSize: Qt.size(264, 160)
                        fillMode: Image.PreserveAspectCrop
                        autoTransform: true
                        asynchronous: true
                    }
                }
            }

            ImageBrowser {
                id: browser
                visible: page.browsing
                width: parent.width
                current: page.custom ? Config.wallpaper : ""
                onPicked: path => Config.setWallpaper(path)
            }
        }
    }
}
