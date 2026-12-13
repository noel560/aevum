import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Desktop & Dock: size, hiding and content of the dock, window buttons, clock of the top bar.
// The shell follows shell.json live (Config.qml).
Page {
    id: page
    targets: ({ dockSize: dockSection, magnify: dockSection, dockHide: dockSection, trash: dockSection,
                buttons: windowSection, seconds: windowSection, pinned: pinnedSection })

    // The window button side can be set only with our own window frame (session/install-decoration.sh);
    // the session then puts its config folder in front of KWin.
    readonly property bool buttonsAvailable: (Quickshell.env("XDG_CONFIG_DIRS") || "").includes("/aevum/decoration-xdg")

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

    Section {
        id: dockSection
        width: parent.width
        title: Tr.i18nc("settings section: the dock", "Dock")
        note: Config.dockHide === "never" ? Tr.i18n("Maximized windows end above the dock.")
            : Tr.i18n("Move the pointer to the bottom of the screen to bring up a hidden dock.")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Dock size")
                LevelSlider {
                    width: 220
                    value: (Theme.dockIcon - 40) / 22
                    onMoved: value => Config.dockIcon = Math.round(40 + value * 22)
                }
            }
            SettingRow {
                text: Tr.i18n("Magnification on the dock")
                Toggle {
                    label: Tr.i18n("Magnification on the dock")
                    checked: Config.magnify
                    onToggled: on => Config.magnify = on
                }
            }
            SettingRow {
                text: Tr.i18n("Hide the dock automatically")
                Segmented {
                    options: [
                        { value: "never", label: Tr.i18nc("hide the dock automatically", "Never") },
                        { value: "smart", label: Tr.i18nc("hide the dock automatically", "If a window is there") },
                        { value: "always", label: Tr.i18nc("hide the dock automatically", "Always") }
                    ]
                    value: Config.dockHide
                    onPicked: mode => Config.dockHide = mode
                }
            }
            SettingRow {
                text: Tr.i18n("Trash on the dock")
                Toggle {
                    label: Tr.i18n("Trash on the dock")
                    checked: Config.dockTrash
                    onToggled: on => Config.dockTrash = on
                }
            }
        }
    }

    Section {
        id: windowSection
        width: parent.width
        title: Tr.i18n("Windows")
        note: page.buttonsAvailable
            ? Tr.i18n("The button side has no effect on programs that draw their own title bar (such as Firefox).") : ""

        Card {
            width: parent.width

            SettingRow {
                visible: page.buttonsAvailable
                text: Tr.i18n("Window button side")
                Segmented {
                    options: [{ value: "left", label: Tr.i18nc("side of the window buttons", "Left") },
                              { value: "right", label: Tr.i18nc("side of the window buttons", "Right") }]
                    value: page.buttonSide
                    onPicked: side => page.setButtonSide(side)
                }
            }
            SettingRow {
                text: Tr.i18n("Seconds on the clock")
                Toggle {
                    label: Tr.i18n("Seconds on the clock")
                    checked: Config.clockSeconds
                    onToggled: on => Config.clockSeconds = on
                }
            }
        }
    }

    Section {
        id: pinnedSection
        width: parent.width
        title: Tr.i18n("Pinned applications")

        PinnedApps {
            width: parent.width
            onExpanded: item => page.show(item)
        }
    }
}
