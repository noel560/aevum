import QtQuick
import ".."

// Mouse and touchpad. A section shows only with such a device, a row only if the device can do it.
Page {
    id: page

    targets: ({ mouseSpeed: mouseSection, mainButton: mouseSection, acceleration: mouseSection,
                touchpadSpeed: touchpadSection, tap: touchpadSection, naturalScroll: touchpadSection })

    property alias settings: pointer
    // A mouse can be plugged in while the page is open.
    Timer { running: page.visible; interval: 3000; repeat: true; onTriggered: pointer.load() }
    onVisibleChanged: if (visible) pointer.load()
    Component.onCompleted: pointer.load()

    PointerSettings { id: pointer }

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

    Text {
        x: 14
        width: parent.width - 28
        wrapMode: Text.WordWrap
        text: Tr.i18n("These apply to the Plasma session too.")
        color: Theme.sub
        font { family: Theme.font; pixelSize: 12 }
    }
}
