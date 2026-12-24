import QtQuick
import ".."

// Mouse, touchpad and the pointer. A section shows only with such a device, a row only if the device can do it.
Page {
    id: page

    targets: ({ mouseSpeed: mouseSection, mainButton: mouseSection, acceleration: mouseSection,
                cursorTheme: cursorSection, shake: cursorSection,
                touchpadSpeed: touchpadSection, tap: touchpadSection, naturalScroll: touchpadSection })

    property alias settings: pointer
    // A mouse can be plugged in while the page is open.
    Timer { running: page.visible; interval: 3000; repeat: true; onTriggered: pointer.load() }
    // Choosing the file of a cursor theme.
    property bool adding: false
    onVisibleChanged: {
        if (visible) {
            pointer.load()
            cursors.load()
        } else {
            adding = false
            cursors.failed = ""
        }
    }
    Component.onCompleted: {
        pointer.load()
        cursors.load()
    }

    PointerSettings { id: pointer }
    CursorSettings {
        id: cursors
        onAdded: page.adding = false
    }
    function askRemove(theme) {
        Confirm.ask({ title: Tr.i18n("Remove %1?", theme.name),
            text: Tr.i18n("This cursor theme is deleted. The files you added it from stay."),
            button: Tr.i18nc("button: remove a cursor theme", "Remove"), danger: true,
            accept: () => cursors.remove(theme.id) })
    }

    // KWin's speed is -1..1, in steps of a tenth here.
    component Speed: SettingRow {
        id: speed
        property var devices: []
        readonly property var device: pointer.find(devices, "supportsPointerAcceleration")

        visible: device !== null
        text: Tr.i18n("Pointer speed")

        LevelSlider {
            width: 220
            value: ((speed.device?.pointerAcceleration ?? 0) + 1) / 2
            onMoved: value => {
                const next = Math.round(value * 20 - 10) / 10
                if (next !== speed.device.pointerAcceleration)
                    pointer.set(speed.devices, "supportsPointerAcceleration", { pointerAcceleration: next })
            }
        }
    }

    Section {
        id: mouseSection
        visible: pointer.mice.length > 0
        width: parent.width
        title: Tr.i18n("Mouse")

        Card {
            width: parent.width

            Speed { devices: pointer.mice }

            SettingRow {
                id: mainButton
                readonly property var device: pointer.find(pointer.mice, "supportsLeftHanded")
                visible: device !== null
                text: Tr.i18n("Main button")
                detail: Tr.i18n("Right for left-handed use.")
                Segmented {
                    options: [{ value: "left", label: Tr.i18nc("mouse button", "Left") },
                              { value: "right", label: Tr.i18nc("mouse button", "Right") }]
                    value: mainButton.device?.leftHanded ? "right" : "left"
                    onPicked: value => pointer.set(pointer.mice, "supportsLeftHanded", { leftHanded: value === "right" })
                }
            }

            SettingRow {
                id: acceleration
                readonly property var device: pointer.find(pointer.mice, "supportsProfiles")
                visible: device !== null
                text: Tr.i18n("Pointer acceleration")
                detail: Tr.i18n("Turn it off for games.")
                Toggle {
                    label: Tr.i18n("Pointer acceleration")
                    checked: !acceleration.device?.pointerAccelerationProfileFlat
                    onToggled: on => pointer.set(pointer.mice, "supportsProfiles",
                        on ? { pointerAccelerationProfileAdaptive: true } : { pointerAccelerationProfileFlat: true })
                }
            }
        }
    }

    Section {
        id: touchpadSection
        visible: pointer.touchpads.length > 0
        width: parent.width
        title: Tr.i18n("Touchpad")

        Card {
            width: parent.width

            Speed { devices: pointer.touchpads }

            SettingRow {
                id: tap
                readonly property var device: pointer.find(pointer.touchpads, "supportsTap")
                visible: device !== null
                text: Tr.i18n("Tap to click")
                Toggle {
                    label: Tr.i18n("Tap to click")
                    checked: tap.device?.tapToClick ?? false
                    onToggled: on => pointer.set(pointer.touchpads, "supportsTap", { tapToClick: on })
                }
            }

            SettingRow {
                id: natural
                readonly property var device: pointer.find(pointer.touchpads, "supportsNaturalScroll")
                visible: device !== null
                text: Tr.i18n("Natural scrolling")
                detail: Tr.i18n("The content follows your finger.")
                Toggle {
                    label: Tr.i18n("Natural scrolling")
                    checked: natural.device?.naturalScroll ?? false
                    onToggled: on => pointer.set(pointer.touchpads, "supportsNaturalScroll", { naturalScroll: on })
                }
            }
        }
    }

    Section {
        id: cursorSection
        visible: cursors.canShake || cursors.themes.length > 0
        width: parent.width
        title: Tr.i18nc("settings section: the mouse pointer", "Pointer")
        note: cursors.failed || (cursors.themes.length ? Tr.i18n("Some programs show a new cursor theme only after you log in again.") : "")

        Flow {
            width: parent.width
            spacing: 12
            bottomPadding: cursors.themes.length ? 10 : 0

            Repeater {
                model: cursors.themes

                ChoiceCard {
                    id: choice
                    required property var modelData
                    label: modelData.name
                    selected: cursors.theme === modelData.id
                    onClicked: cursors.setTheme(modelData.id)

                    // Half dark, half light: white cursors show on one, black ones on the other.
                    Rectangle { width: parent.width / 2; height: parent.height; color: "#dfe4ec" }
                    Rectangle { x: parent.width / 2; width: parent.width / 2; height: parent.height; color: "#3a4152" }
                    Repeater {
                        model: 2
                        Image {
                            required property int index
                            x: choice.width / 4 * (index * 2 + 1) - 6 - width / 2 - index * 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 40
                            height: 40
                            fillMode: Image.PreserveAspectFit
                            source: choice.modelData.picture
                        }
                    }
                }
            }
        }
        Card {
            width: parent.width

            SettingRow {
                visible: cursors.canShake
                text: Tr.i18n("Shake to find the pointer")
                detail: Tr.i18n("The pointer grows while you shake the mouse.")
                Toggle {
                    label: Tr.i18n("Shake to find the pointer")
                    checked: cursors.shake
                    onToggled: on => cursors.setShake(on)
                }
            }
            Repeater {
                model: cursors.themes.filter(t => t.imported)

                SettingRow {
                    id: own
                    required property var modelData
                    text: modelData.name
                    detail: Tr.i18n("Added by you")
                    SmallButton {
                        path: Icons.trash2
                        label: Tr.i18n("Remove %1", own.modelData.name)
                        onClicked: page.askRemove(own.modelData)
                    }
                }
            }
            SettingRow {
                visible: cursors.themes.length > 0
                text: Tr.i18n("Your own cursor themes")
                detail: cursors.busy ? Tr.i18n("Adding…") : Tr.i18n("A folder, ZIP or tar archive.")
                TextButton {
                    outlined: true
                    enabled: !cursors.busy
                    activeFocusOnTab: true
                    Keys.onReturnPressed: clicked()
                    Keys.onSpacePressed: clicked()
                    text: page.adding ? Tr.i18n("Cancel") : Tr.i18n("Add cursor theme")
                    onClicked: {
                        cursors.failed = ""
                        page.adding = !page.adding
                    }
                }
            }
            // Made anew each time, so that it starts in the home folder with the files of now.
            Loader {
                id: chooser
                width: parent.width
                active: page.adding
                visible: active
                onHeightChanged: if (active) Qt.callLater(() => page.show(chooser))
                sourceComponent: FileBrowser {
                    pictures: false
                    filters: ["*.zip", "*.tar", "*.tar.gz", "*.tgz", "*.tar.xz", "*.txz", "*.tar.bz2", "*.tbz2", "*.tar.zst", "*.tzst"]
                    emptyText: Tr.i18n("No folders or archives here.")
                    folderButton: true
                    folderButtonText: Tr.i18n("Add this folder")
                    onPicked: path => cursors.add(path)
                    onFolderPicked: path => cursors.add(path)
                }
            }
        }
    }
}
