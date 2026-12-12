import QtQuick
import QtQuick.Dialogs
import QtCore
import Quickshell
import Quickshell.Io
import ".."

// Appearance: mode, wallpaper, window button side. What has no effect on this machine is not shown.
Flickable {
    id: page

    // The window button side can be set only with our own window frame (session/install-decoration.sh);
    // the session then puts its config folder in front of KWin.
    readonly property bool buttonsAvailable: (Quickshell.env("XDG_CONFIG_DIRS") || "").includes("/aevum/decoration-xdg")
    // Whether the login screen follows the mode, and the installed lock screen the wallpaper.
    property bool loginFollows: false
    property bool lockFollows: false

    function reveal(id) {
        const section = id === "mode" ? modeSection : id === "wallpaper" ? wallpaperSection : buttonsSection
        contentY = Math.max(0, Math.min(section.y, contentHeight - height))
        section.flash()
    }

    contentWidth: width
    contentHeight: column.height + 12
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Process {
        running: true
        command: ["sh", "-c", "[ -x /usr/local/lib/aevum/aevum-login-mode ] "
            + "&& [ -f /usr/share/polkit-1/actions/org.aevum.login-mode.policy ] "
            + "&& grep -qx Current=aevum /etc/sddm.conf.d/10-aevum.conf"]
        onExited: code => page.loginFollows = code === 0
    }
    Process {
        running: true
        command: ["sh", "-c", "[ ! -e \"${XDG_CONFIG_HOME:-$HOME/.config}/aevum/no-lockscreen\" ] "
            + "&& grep -q wallpaper.conf /usr/local/share/aevum/lock/contents/lockscreen/LockScreen.qml"]
        onExited: code => page.lockFollows = code === 0
    }

    // ~/.config/aevum/decoration.conf (theme/decoration/). KWin reads it on reconfigure.
    property string buttonSide: "right"
    function setButtonSide(side) {
        buttonSide = side
        decoration.setText("buttons=" + side + "\n")
        Quickshell.execDetached(["qdbus6", "org.kde.KWin", "/KWin", "reconfigure"])
    }
    FileView {
        id: decoration
        path: Config.dir + "/decoration.conf"
        blockLoading: true
        // The file must be in place by the time KWin reads it.
        blockWrites: true
        printErrors: false
        onLoaded: page.buttonSide = /^buttons=left$/m.test(text()) ? "left" : "right"
    }

    FileDialog {
        id: picker
        title: Tr.i18n("Choose a wallpaper")
        currentFolder: StandardPaths.writableLocation(StandardPaths.PicturesLocation)
        nameFilters: [Tr.i18nc("file type filter", "Images") + " (*.png *.jpg *.jpeg *.webp *.bmp)"]
        onAccepted: {
            const url = selectedFile.toString()
            if (url.startsWith("file://"))
                Config.setWallpaper(decodeURIComponent(url.substring(7)))
        }
    }

    Column {
        id: column
        width: page.width
        spacing: 6

        Section {
            id: modeSection
            width: parent.width
            title: Tr.i18n("Light or dark mode")
            note: page.loginFollows ? Tr.i18n("The login screen follows this too.") : ""

            Row {
                spacing: 12
                Repeater {
                    model: [
                        { dark: false, label: Tr.i18n("Light"), from: "#8fc4ff", to: "#e8e4ff", window: "#d9ffffff" },
                        { dark: true, label: Tr.i18n("Dark"), from: "#10146a", to: "#3a2a9a", window: "#e614182c" }
                    ]
                    ChoiceCard {
                        id: card
                        required property var modelData
                        label: modelData.label
                        selected: Theme.dark === modelData.dark
                        onClicked: Theme.setDark(modelData.dark)

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: card.modelData.from }
                                GradientStop { position: 1; color: card.modelData.to }
                            }
                        }
                        // Small window and dock.
                        Rectangle {
                            x: 24; y: 16; width: 68; height: 42; radius: 6
                            color: card.modelData.window
                        }
                        Rectangle {
                            x: 40; y: 66; width: 52; height: 8; radius: 4
                            color: card.modelData.window
                        }
                    }
                }
            }
        }

        Section {
            id: wallpaperSection
            width: parent.width
            title: Tr.i18n("Wallpaper")
            note: page.lockFollows ? Tr.i18n("The lock screen shows this too.") : ""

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
                    readonly property bool custom: Config.wallpaper.startsWith("/")
                    label: Tr.i18n("Your picture…")
                    selected: custom
                    onClicked: picker.open()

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
                        source: parent && Config.wallpaper.startsWith("/")
                            ? "file://" + Config.wallpaper.split("/").map(encodeURIComponent).join("/") : ""
                        sourceSize: Qt.size(264, 160)
                        fillMode: Image.PreserveAspectCrop
                        autoTransform: true
                        asynchronous: true
                    }
                }
            }
        }

        Section {
            id: buttonsSection
            visible: page.buttonsAvailable
            width: parent.width
            title: Tr.i18n("Windows")
            note: Tr.i18n("Has no effect on programs that draw their own title bar (such as Firefox).")

            Rectangle {
                width: parent.width
                height: 52
                radius: 18
                color: Theme.dark ? Theme.fill : Qt.rgba(1, 1, 1, .6)
                border.width: 1
                border.color: Theme.line

                Text {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.i18n("Window button side")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                }
                Segmented {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    options: [{ value: "left", label: Tr.i18nc("side of the window buttons", "Left") }, { value: "right", label: Tr.i18nc("side of the window buttons", "Right") }]
                    value: page.buttonSide
                    onPicked: side => page.setButtonSide(side)
                }
            }
        }
    }
}
