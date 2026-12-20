import QtQuick
import Quickshell
import ".."

// Desktop & Layout (design/layout.html): ready-made layouts, dock or taskbar, the top bar,
// window buttons, pinned apps. The media control has its own page (MusicPage.qml). The shell follows
// shell.json live (Config.qml); what follows from the settings is in Layout.qml.
Page {
    id: page
    targets: ({ layouts: layoutSection, appBar: barSection, dockSize: dockSection, magnify: dockSection,
                dockHide: dockSection, trash: dockSection, dockPosition: dockSection,
                taskbar: taskbarSection, topBar: topSection, seconds: topSection,
                buttons: windowSection, pinned: pinnedSection })

    // The window button side can be set only with our own window frame (session/install-decoration.sh);
    // the session then puts its config folder in front of KWin.
    readonly property bool buttonsAvailable: (Quickshell.env("XDG_CONFIG_DIRS") || "").includes("/aevum/decoration-xdg")

    readonly property var presets: [
        { name: Tr.i18nc("ready-made layout", "Aevum"), values: {} },
        { name: Tr.i18nc("ready-made layout", "Taskbar"),
          values: { appBar: "taskbar", topBar: false, taskbarLabels: true, taskbarCenter: false } },
        { name: Tr.i18nc("ready-made layout", "Floating taskbar"),
          values: { appBar: "taskbar", topBar: false, taskbarFloat: true } },
        { name: Tr.i18nc("ready-made layout", "Top bar and taskbar"), values: { appBar: "taskbar" } }
    ]

    Section {
        id: layoutSection
        width: parent.width
        title: Tr.i18n("Ready-made layouts")
        note: Tr.i18n("A starting point: everything can be changed below.")

        Flow {
            width: parent.width
            spacing: 12

            Repeater {
                model: page.presets

                ChoiceCard {
                    required property var modelData
                    label: modelData.name
                    selected: Config.isLayout(modelData.values)
                    onClicked: Config.setLayout(modelData.values)
                    LayoutPreview { anchors.fill: parent; values: modelData.values }
                }
            }
        }
    }

    Section {
        id: barSection
        width: parent.width
        title: Tr.i18n("App bar")
        note: Layout.appBar === "none"
            ? Tr.i18n("Open apps from the launcher (Meta key) and switch windows with Alt+Tab.") : ""

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Kind")
                Segmented {
                    options: [{ value: "dock", label: Tr.i18nc("kind of app bar", "Dock") },
                              { value: "taskbar", label: Tr.i18nc("kind of app bar", "Taskbar") },
                              { value: "none", label: Tr.i18nc("kind of app bar", "None") }]
                    value: Layout.appBar
                    onPicked: kind => Config.appBar = kind
                }
            }
        }
    }

    Section {
        id: dockSection
        visible: Layout.dock
        width: parent.width
        title: Tr.i18nc("settings section: the dock", "Dock")
        note: Config.dockHide === "never" ? Tr.i18n("Maximized windows end beside the dock.")
            : Tr.i18n("Move the pointer to the edge of the screen to bring up a hidden dock.")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Launcher button")
                Segmented {
                    options: [{ value: "start", label: Tr.i18nc("launcher button on the dock", "First") },
                              { value: "end", label: Tr.i18nc("launcher button on the dock", "Last") },
                              { value: "none", label: Tr.i18nc("launcher button on the dock", "None") }]
                    value: Layout.dockLauncher
                    onPicked: where => Config.dockLauncher = where
                }
            }
            SettingRow {
                text: Tr.i18n("Dock position")
                Segmented {
                    options: [{ value: "left", label: Tr.i18nc("dock position", "Left") },
                              { value: "bottom", label: Tr.i18nc("dock position", "Bottom") },
                              { value: "right", label: Tr.i18nc("dock position", "Right") }]
                    value: Layout.dockEdge
                    onPicked: edge => Config.dockPosition = edge
                }
            }
            SettingRow {
                text: Tr.i18n("Dock size")
                LevelSlider {
                    width: 220
                    value: (Theme.dockIcon - 36) / 36
                    onMoved: value => Config.dockIcon = Math.round(36 + value * 36)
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
                text: Tr.i18n("Mark running apps")
                Toggle {
                    label: Tr.i18n("Mark running apps")
                    checked: Config.dockDots
                    onToggled: on => Config.dockDots = on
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
        id: taskbarSection
        visible: Layout.taskbar
        width: parent.width
        title: Tr.i18nc("settings section", "Taskbar")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Taskbar position")
                Segmented {
                    options: [{ value: "bottom", label: Tr.i18nc("taskbar position", "Bottom") },
                              { value: "top", label: Tr.i18nc("taskbar position", "Top") },
                              { value: "left", label: Tr.i18nc("taskbar position", "Left") },
                              { value: "right", label: Tr.i18nc("taskbar position", "Right") }]
                    value: Layout.taskbarEdge
                    onPicked: edge => Config.taskbarPosition = edge
                }
            }
            SettingRow {
                text: Tr.i18n("Windows")
                detail: Layout.taskbarVertical ? Tr.i18n("Names fit only on a taskbar at the top or bottom.") : ""
                enabled: !Layout.taskbarVertical
                opacity: enabled ? 1 : .45
                Segmented {
                    options: [{ value: "icons", label: Tr.i18n("Icons only") },
                              { value: "labels", label: Tr.i18n("Icons and names") }]
                    value: Config.taskbarLabels && !Layout.taskbarVertical ? "labels" : "icons"
                    onPicked: kind => Config.taskbarLabels = kind === "labels"
                }
            }
            SettingRow {
                text: Tr.i18n("Icons")
                Segmented {
                    options: [{ value: "start", label: Tr.i18nc("icons on the taskbar", "At the start") },
                              { value: "center", label: Tr.i18nc("icons on the taskbar", "In the middle") }]
                    value: Config.taskbarCenter ? "center" : "start"
                    onPicked: where => Config.taskbarCenter = where === "center"
                }
            }
            SettingRow {
                text: Tr.i18n("Shape")
                Segmented {
                    options: [{ value: "full", label: Tr.i18nc("taskbar shape", "Full width") },
                              { value: "float", label: Tr.i18nc("taskbar shape", "Floating") }]
                    value: Config.taskbarFloat ? "float" : "full"
                    onPicked: shape => Config.taskbarFloat = shape === "float"
                }
            }
            SettingRow {
                text: Tr.i18n("Thickness")
                LevelSlider {
                    width: 220
                    value: (Layout.taskbarSize - 40) / 28
                    onMoved: value => Config.taskbarSize = Math.round(40 + value * 28)
                }
            }
        }
    }

    Section {
        id: topSection
        width: parent.width
        title: Tr.i18n("Top bar")
        note: Layout.topBar ? ""
            : Layout.taskbar ? Tr.i18n("The clock, tray icons, search and control center are on the taskbar.")
            : Tr.i18n("The clock, tray icons, search and control center are in a small capsule in the corner.")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Show the top bar")
                Toggle {
                    label: Tr.i18n("Show the top bar")
                    checked: Config.topBar
                    onToggled: on => Config.topBar = on
                }
            }
            SettingRow {
                text: Tr.i18n("Name of the active app")
                enabled: Layout.topBar
                opacity: enabled ? 1 : .45
                Toggle {
                    label: Tr.i18n("Name of the active app")
                    checked: Config.barAppName
                    onToggled: on => Config.barAppName = on
                }
            }
            SettingRow {
                text: Tr.i18n("Tray icons")
                detail: Config.barTray ? "" : Tr.i18n("Behind one button that shows them.")
                Toggle {
                    label: Tr.i18n("Tray icons")
                    checked: Config.barTray
                    onToggled: on => Config.barTray = on
                }
            }
            SettingRow {
                text: Tr.i18n("Clock")
                detail: Config.barClock ? "" : Tr.i18n("A calendar icon opens the calendar and notifications.")
                Toggle {
                    label: Tr.i18n("Clock")
                    checked: Config.barClock
                    onToggled: on => Config.barClock = on
                }
            }
            SettingRow {
                text: Tr.i18n("Seconds on the clock")
                enabled: Config.barClock
                opacity: enabled ? 1 : .45
                Toggle {
                    label: Tr.i18n("Seconds on the clock")
                    checked: Config.clockSeconds
                    onToggled: on => Config.clockSeconds = on
                }
            }
        }
    }

    Section {
        id: windowSection
        visible: page.buttonsAvailable
        width: parent.width
        title: Tr.i18n("Windows")
        note: Tr.i18n("The button side has no effect on programs that draw their own title bar (such as Firefox).")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Window button side")
                Segmented {
                    options: [{ value: "left", label: Tr.i18nc("side of the window buttons", "Left") },
                              { value: "right", label: Tr.i18nc("side of the window buttons", "Right") }]
                    value: WindowLook.buttonSide
                    onPicked: side => WindowLook.setButtonSide(side)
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
