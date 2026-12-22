import QtQuick
import ".."

// Desktop & Layout (design/layout.html): ready-made layouts and the kind of app bar first, then
// the main settings of the chosen bar and the top bar; the rarely needed ones are folded under
// "More options". The media control has its own page (MusicPage.qml), the window button side is
// on Appearance. The shell follows shell.json live (Config.qml); what follows from the settings is
// in Layout.qml.
Page {
    id: page
    readonly property bool hasBar: Layout.appBar !== "none"
    // "More options" is open.
    property bool more: false

    // A setting of a bar that is not chosen leads to where the bar is chosen.
    targets: ({ layouts: layoutSection, appBar: barSection,
                dockPosition: Layout.dock ? mainSection : barSection,
                dockSize: Layout.dock ? mainSection : barSection,
                dockHide: Layout.dock ? mainSection : barSection,
                magnify: Layout.dock ? moreSection : barSection,
                trash: Layout.dock ? moreSection : barSection,
                taskbar: Layout.taskbar ? mainSection : barSection,
                topBar: topSection, seconds: Config.barClock ? topSection : moreSection,
                pinned: hasBar ? pinnedSection : barSection, desktopIcons: iconSection })
    // The search words of these also name settings that are under "More options".
    onRevealing: id => {
        if (targets[id] !== barSection && (["magnify", "trash", "dockPosition", "taskbar", "topBar"].includes(id)
                                           || targets[id] === moreSection))
            more = true
    }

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
        id: mainSection
        visible: page.hasBar
        width: parent.width
        title: Layout.taskbar ? Tr.i18nc("settings section", "Taskbar") : Tr.i18nc("settings section: the dock", "Dock")
        note: Layout.taskbar ? (Layout.taskbarVertical ? Tr.i18n("Names fit only on a taskbar at the top or bottom.") : "")
            : Config.dockHide === "never" ? Tr.i18n("Maximized windows end beside the dock.")
            : Tr.i18n("Move the pointer to the edge of the screen to bring up a hidden dock.")

        Card {
            width: parent.width

            SettingRow {
                visible: Layout.dock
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
                visible: Layout.dock
                text: Tr.i18n("Dock size")
                LevelSlider {
                    width: 220
                    value: (Theme.dockIcon - 36) / 36
                    onMoved: value => Config.dockIcon = Math.round(36 + value * 36)
                }
            }
            SettingRow {
                visible: Layout.dock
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
                visible: Layout.taskbar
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
                visible: Layout.taskbar && !Layout.taskbarVertical
                text: Tr.i18n("Show names")
                detail: Tr.i18n("Next to the icons of open apps")
                Toggle {
                    label: Tr.i18n("Show names")
                    checked: Config.taskbarLabels
                    onToggled: on => Config.taskbarLabels = on
                }
            }
            SettingRow {
                visible: Layout.taskbar
                text: Tr.i18n("Shape")
                Segmented {
                    options: [{ value: "full", label: Tr.i18nc("taskbar shape", "Full width") },
                              { value: "float", label: Tr.i18nc("taskbar shape", "Floating") }]
                    value: Config.taskbarFloat ? "float" : "full"
                    onPicked: shape => Config.taskbarFloat = shape === "float"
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
                visible: Config.barClock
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
        id: iconSection
        width: parent.width
        title: Tr.i18nc("settings section", "Desktop icons")
        note: !Config.desktopIcons ? "" : Config.desktopArrange
            ? Tr.i18n("The icons of your Desktop folder, in order by name.")
            : Tr.i18n("The icons of your Desktop folder. Drag them where you want them.")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Show desktop icons")
                Toggle {
                    label: Tr.i18n("Show desktop icons")
                    checked: Config.desktopIcons
                    onToggled: on => Config.desktopIcons = on
                }
            }
            SettingRow {
                visible: Config.desktopIcons
                text: Tr.i18n("Icon size")
                Segmented {
                    options: [{ value: "small", label: Tr.i18nc("size of desktop icons, short", "Small") },
                              { value: "medium", label: Tr.i18nc("size of desktop icons, short", "Medium") },
                              { value: "large", label: Tr.i18nc("size of desktop icons, short", "Large") }]
                    value: ["small", "large"].includes(Config.desktopIconSize) ? Config.desktopIconSize : "medium"
                    onPicked: size => Config.desktopIconSize = size
                }
            }
            SettingRow {
                visible: Config.desktopIcons
                text: Tr.i18n("Auto arrange")
                Toggle {
                    label: Tr.i18n("Auto arrange")
                    checked: Config.desktopArrange
                    onToggled: on => Config.desktopArrange = on
                }
            }
            SettingRow {
                visible: Config.desktopIcons && !Config.desktopArrange
                text: Tr.i18n("Snap to grid")
                Toggle {
                    label: Tr.i18n("Snap to grid")
                    checked: Config.desktopSnap
                    onToggled: on => Config.desktopSnap = on
                }
            }
        }
    }

    Section {
        id: moreSection
        width: parent.width

        Card {
            width: parent.width

            // The header opens and closes the card; it names what is inside.
            Item {
                id: header
                width: parent.width
                height: 54
                activeFocusOnTab: true
                Keys.onReturnPressed: page.more = !page.more
                Keys.onSpacePressed: page.more = !page.more
                Accessible.role: Accessible.Button
                Accessible.name: Tr.i18n("More options")
                Accessible.onPressAction: page.more = !page.more

                Column {
                    anchors { left: parent.left; right: chevron.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 2

                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: Tr.i18n("More options")
                        color: header.activeFocus ? Theme.accentInk : Theme.txt
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    }
                    Text {
                        width: parent.width
                        elide: Text.ElideRight
                        text: Layout.dock ? Tr.i18n("Magnification, Trash, clock and more")
                            : Layout.taskbar ? Tr.i18n("Icon placement, thickness, clock and more")
                            : Layout.topBar ? Tr.i18n("Name of the active app, tray icons and clock")
                            : Tr.i18n("Tray icons and clock")
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }
                Icon {
                    id: chevron
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    color: Theme.sub
                    path: page.more ? Icons.chevronUp : Icons.chevronDown
                }
                MouseArea { anchors.fill: parent; onClicked: page.more = !page.more }
            }

            Column {
                visible: page.more
                width: parent.width

                SettingRow {
                    visible: Layout.dock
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
                    visible: Layout.dock
                    text: Tr.i18n("Magnification on the dock")
                    Toggle {
                        label: Tr.i18n("Magnification on the dock")
                        checked: Config.magnify
                        onToggled: on => Config.magnify = on
                    }
                }
                SettingRow {
                    visible: Layout.dock
                    text: Tr.i18n("Mark running apps")
                    Toggle {
                        label: Tr.i18n("Mark running apps")
                        checked: Config.dockDots
                        onToggled: on => Config.dockDots = on
                    }
                }
                SettingRow {
                    visible: Layout.dock
                    text: Tr.i18n("Trash on the dock")
                    Toggle {
                        label: Tr.i18n("Trash on the dock")
                        checked: Config.dockTrash
                        onToggled: on => Config.dockTrash = on
                    }
                }
                SettingRow {
                    visible: Layout.taskbar
                    text: Tr.i18n("Icons")
                    Segmented {
                        options: [{ value: "start", label: Tr.i18nc("icons on the taskbar", "At the start") },
                                  { value: "center", label: Tr.i18nc("icons on the taskbar", "In the middle") }]
                        value: Config.taskbarCenter ? "center" : "start"
                        onPicked: where => Config.taskbarCenter = where === "center"
                    }
                }
                SettingRow {
                    visible: Layout.taskbar
                    text: Tr.i18n("Thickness")
                    LevelSlider {
                        width: 220
                        value: (Layout.taskbarSize - 40) / 28
                        onMoved: value => Config.taskbarSize = Math.round(40 + value * 28)
                    }
                }
                SettingRow {
                    visible: Layout.topBar
                    text: Tr.i18n("Name of the active app")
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
            }
        }
    }

    Section {
        id: pinnedSection
        visible: page.hasBar
        width: parent.width
        title: Tr.i18n("Pinned applications")

        PinnedApps {
            width: parent.width
            onExpanded: item => page.show(item)
        }
    }
}
