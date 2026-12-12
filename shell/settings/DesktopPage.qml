import QtQuick
import ".."

// Desktop & Dock: hiding, size and content of the dock, clock of the top bar. The shell follows
// shell.json live (Config.qml).
Page {
    id: page
    targets: ({ dockHide: dockSection, dockSize: dockSection, magnify: dockSection, trash: dockSection,
                pinned: pinnedSection, seconds: barSection })

    Section {
        id: dockSection
        width: parent.width
        title: Tr.i18nc("settings section: the dock", "Dock")
        note: Config.dockHide === "never" ? Tr.i18n("Maximized windows end above the dock.")
            : Tr.i18n("Move the pointer to the bottom of the screen to bring up a hidden dock.")

        Card {
            width: parent.width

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
        id: pinnedSection
        width: parent.width
        title: Tr.i18n("Pinned applications")

        PinnedApps {
            width: parent.width
            onExpanded: item => page.show(item)
        }
    }

    Section {
        id: barSection
        width: parent.width
        title: Tr.i18n("Top bar")

        Card {
            width: parent.width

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
}
