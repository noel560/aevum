import QtQuick
import Qt.labs.folderlistmodel
import Quickshell.Io
import Quickshell.Widgets
import ".."

// Wallpaper: a preview, the built-in ones, and the user's own pictures and folders. The choice
// goes to Config.wallpaper (wallpaper.conf): the shell, the lock screen and, through a copy
// (shell/WallpaperPipeline.qml), the login screen show it.
Page {
    id: page

    // Whether the installed lock and login screens show the wallpaper too.
    property bool lockFollows: false
    property bool loginFollows: false
    // The browser below the list: "" closed, "pictures" or "folder".
    property string adding: ""
    // Under the pointer: shown in the preview until the pointer leaves.
    property string hovered: ""
    readonly property string shown: hovered || Config.wallpaper

    readonly property var builtins: [
        { id: "spiral", label: Tr.i18nc("name of a wallpaper", "Glass Spiral") },
        { id: "rings", label: Tr.i18nc("name of a wallpaper", "Glass Rings") },
        { id: "aevum", label: Tr.i18nc("name of a wallpaper", "Wave") },
        { id: "dawn", label: Tr.i18nc("name of a wallpaper", "Dawn") },
        { id: "mint", label: Tr.i18nc("name of a wallpaper", "Mint") },
        { id: "dusk", label: Tr.i18nc("name of a wallpaper", "Dusk") },
        { id: "graphite", label: Tr.i18nc("name of a wallpaper", "Graphite") }
    ]
    function nameOf(value) {
        if (value.startsWith("/"))
            return value.slice(value.lastIndexOf("/") + 1)
        const found = builtins.find(b => b.id === value)
        return found ? found.label : ""
    }
    function hover(value, on) {
        if (on)
            hovered = value
        else if (hovered === value)
            hovered = ""
    }
    function baseName(path) { return path.slice(path.lastIndexOf("/") + 1) || path }
    function urlOf(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }

    targets: ({ wallpaper: previewSection, wallpaperOwn: ownSection })

    WallpaperLibrary { id: library }

    Process {
        running: true
        command: ["sh", "-c", '[ ! -e "${XDG_CONFIG_HOME:-$HOME/.config}/aevum/no-lockscreen" ] '
            + '&& grep -q wallpaper.conf /usr/local/share/aevum/lock/contents/lockscreen/LockScreen.qml']
        onExited: code => page.lockFollows = code === 0
    }
    Process {
        running: true
        command: ["sh", "-c", '[ -x /usr/local/lib/aevum/aevum-login-wallpaper ] '
            + '&& grep -q wallpaperDir /usr/share/sddm/themes/aevum/Main.qml '
            + '&& grep -qs "^Current=aevum" /etc/sddm.conf.d/10-aevum.conf']
        onExited: code => page.loginFollows = code === 0
    }

    // Brings the browser into view, once the column has grown.
    onAddingChanged: if (adding) scroll.restart()
    Timer { id: scroll; interval: 50; onTriggered: page.show(browser) }

    Section {
        id: previewSection
        width: parent.width
        note: page.lockFollows && page.loginFollows ? Tr.i18n("The lock screen and the login screen show this too.")
            : page.lockFollows ? Tr.i18n("The lock screen shows this too.")
            : page.loginFollows ? Tr.i18n("The login screen shows this too.") : ""

        Item {
            width: parent.width
            height: preview.height + 30

            // The desktop in small: the background, the two capsules of the top bar and the dock.
            ClippingRectangle {
                id: preview
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, 440)
                height: Math.round(width * 10 / 16)
                radius: 16
                color: Theme.fill
                border.width: 1
                border.color: Theme.line

                Backdrop {
                    anchors.fill: parent
                    dark: Theme.dark
                    wallpaper: page.shown
                    fade: true
                }
                Repeater {
                    model: [[.025, .16], [.735, .24]]
                    Rectangle {
                        required property var modelData
                        x: preview.width * modelData[0]
                        y: preview.height * .03
                        width: preview.width * modelData[1]
                        height: preview.height * .055
                        radius: height / 2
                        color: Theme.glass
                    }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: preview.height * .86
                    width: preview.width * .4
                    height: preview.height * .1
                    radius: height * .32
                    color: Theme.glass
                }
            }
            Text {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                width: preview.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
                textFormat: Text.PlainText
                text: page.nameOf(page.shown)
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
        }
    }

    Section {
        width: parent.width
        title: Tr.i18n("Built in")

        Flow {
            width: parent.width
            spacing: 12

            Repeater {
                model: page.builtins
                WallpaperCard {
                    required property var modelData
                    value: modelData.id
                    label: modelData.label
                    onHoveredChanged: page.hover(value, hovered)
                }
            }
        }
    }

    Section {
        id: ownSection
        width: parent.width
        title: Tr.i18n("Your pictures")

        Column {
            width: parent.width
            spacing: 12

            Text {
                visible: library.pictures.length === 0 && library.folders.length === 0
                width: parent.width
                wrapMode: Text.WordWrap
                text: Tr.i18n("Add pictures, or a whole folder of them, and choose from them here.")
                color: Theme.sub
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }

            Flow {
                width: parent.width
                spacing: 12
                visible: library.pictures.length > 0

                Repeater {
                    model: library.pictures
                    WallpaperCard {
                        required property string modelData
                        value: modelData
                        label: page.baseName(modelData)
                        removable: true
                        onHoveredChanged: page.hover(value, hovered)
                        onRemoveRequested: {
                            // The card goes away with the list item: names first (PickerRow.qml).
                            const path = modelData
                            page.hover(path, false)
                            library.remove(path)
                        }
                    }
                }
            }

            // Every picture of an added folder, as it is now (new ones show up by themselves).
            Repeater {
                model: library.folders

                Column {
                    id: folderGroup
                    required property string modelData
                    width: parent.width
                    spacing: 6

                    Row {
                        spacing: 6
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 15
                            height: 15
                            color: Theme.sub
                            path: Icons.folder
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: page.baseName(folderGroup.modelData)
                            textFormat: Text.PlainText
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: pictures.status === FolderListModel.Ready && pictures.count === 0
                            text: Tr.i18n("No pictures in this folder.")
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: 12 }
                        }
                        SmallButton {
                            anchors.verticalCenter: parent.verticalCenter
                            path: Icons.x
                            label: Tr.i18n("Remove the folder from the list")
                            onClicked: {
                                const path = folderGroup.modelData
                                library.removeFolder(path)
                            }
                        }
                    }

                    FolderListModel {
                        id: pictures
                        folder: page.urlOf(folderGroup.modelData)
                        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.bmp"]
                        caseSensitive: false
                        showDirs: false
                        showHidden: false
                    }
                    Flow {
                        width: parent.width
                        spacing: 12
                        Repeater {
                            model: pictures
                            WallpaperCard {
                                required property string filePath
                                required property string fileName
                                value: filePath
                                label: fileName
                                onHoveredChanged: page.hover(value, hovered)
                            }
                        }
                    }
                }
            }

            Row {
                spacing: 8
                TextButton {
                    outlined: true
                    primary: page.adding === "pictures"
                    text: page.adding === "pictures" ? Tr.i18nc("button: close the picture browser", "Done")
                                                     : Tr.i18n("Add pictures…")
                    onClicked: page.adding = page.adding === "pictures" ? "" : "pictures"
                }
                TextButton {
                    outlined: true
                    text: page.adding === "folder" ? Tr.i18nc("button of a confirmation", "Cancel")
                                                   : Tr.i18n("Add a folder…")
                    onClicked: page.adding = page.adding === "folder" ? "" : "folder"
                }
            }

            Text {
                visible: page.adding !== ""
                width: parent.width
                wrapMode: Text.WordWrap
                text: page.adding === "pictures" ? Tr.i18n("Click the pictures to add. A second click takes one off the list.")
                    : Tr.i18n("Open the folder, then press Add this folder. New pictures put in it later show up too.")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }

            FileBrowser {
                id: browser
                visible: page.adding !== ""
                width: parent.width
                chosen: page.adding === "pictures" ? library.pictures : []
                folderButton: page.adding === "folder"
                folderButtonText: Tr.i18n("Add this folder")
                onPicked: path => {
                    if (page.adding === "pictures")
                        library.toggle(path)
                }
                onFolderPicked: path => {
                    library.addFolder(path)
                    page.adding = ""
                }
            }
        }
    }
}
