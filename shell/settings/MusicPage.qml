import QtQuick
import ".."

// Music player: the media control (where it sits, how big, what it shows) and the card it
// opens. The settings are the media* keys of shell.json (Config.qml); the shell follows live.
Page {
    id: page
    targets: ({ media: mediaSection, mediaCard: cardSection, mediaTint: tintRow })

    Section {
        id: mediaSection
        width: parent.width
        title: Tr.i18n("Media control")
        note: Layout.mediaPlace === "desktop"
            ? Tr.i18n("On the desktop the player is a small window under the other windows: drag it anywhere.") : ""

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Show the media control")
                detail: Tr.i18n("When a program plays music or video.")
                Toggle {
                    label: Tr.i18n("Show the media control")
                    checked: Config.media
                    onToggled: on => Config.media = on
                }
            }
            Column {
                visible: Config.media
                width: parent.width

                PickerRow {
                    text: Tr.i18n("Place")
                    options: [{ value: "auto", label: Tr.i18nc("place of the media control", "Automatic") },
                              { value: "top", label: Tr.i18nc("place of the media control", "Top bar") },
                              { value: "taskbar", label: Tr.i18nc("place of the media control", "Taskbar") },
                              { value: "dock", label: Tr.i18nc("place of the media control", "Dock") },
                              { value: "desktop", label: Tr.i18nc("place of the media control", "Desktop") }]
                    value: Config.mediaPlace
                    onPicked: place => Config.mediaPlace = place
                    onExpanded: item => page.show(item)
                }
                SettingRow {
                    text: Tr.i18n("Size")
                    Segmented {
                        options: [{ value: "small", label: Tr.i18nc("size of the media control", "Cover only") },
                                  { value: "medium", label: Tr.i18nc("size of the media control", "Medium") },
                                  { value: "large", label: Tr.i18nc("size of the media control", "Wide") }]
                        value: Layout.mediaSize
                        onPicked: size => Config.mediaSize = size
                    }
                }
                Repeater {
                    model: [{ key: "mediaCover", label: Tr.i18n("Cover") },
                            { key: "mediaTitle", label: Tr.i18n("Title") },
                            { key: "mediaArtist", label: Tr.i18n("Artist") },
                            { key: "mediaPrevious", label: Tr.i18n("Previous button") }]

                    SettingRow {
                        id: flagRow
                        required property var modelData
                        text: modelData.label
                        enabled: Layout.mediaSize !== "small"
                        opacity: enabled ? 1 : .45
                        Toggle {
                            label: flagRow.text
                            checked: Config[modelData.key]
                            onToggled: on => Config[modelData.key] = on
                        }
                    }
                }
                SettingRow {
                    text: Tr.i18n("Orientation")
                    detail: Layout.mediaPlace === "desktop" ? "" : Tr.i18n("Only for the player on the desktop.")
                    enabled: Layout.mediaPlace === "desktop"
                    opacity: enabled ? 1 : .45
                    Segmented {
                        options: [{ value: "h", label: Tr.i18nc("orientation", "Landscape") },
                                  { value: "v", label: Tr.i18nc("orientation", "Portrait") }]
                        value: Config.mediaVertical ? "v" : "h"
                        onPicked: dir => Config.mediaVertical = dir === "v"
                    }
                }
            }
        }
    }

    Section {
        id: cardSection
        visible: Config.media
        width: parent.width
        title: Tr.i18n("Player that opens")
        note: Tr.i18n("Opens when you click the media control.")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Shape")
                Segmented {
                    options: [{ value: "compact", label: Tr.i18nc("shape of the media card", "Compact") },
                              { value: "tall", label: Tr.i18nc("shape of the media card", "Tall") },
                              { value: "large", label: Tr.i18nc("shape of the media card", "Large") },
                              { value: "none", label: Tr.i18nc("shape of the media card", "None") }]
                    value: Layout.mediaCard
                    onPicked: shape => Config.mediaCard = shape
                }
            }
            SettingRow {
                text: Tr.i18n("Seek bar")
                enabled: Layout.mediaCard !== "none"
                opacity: enabled ? 1 : .45
                Toggle {
                    label: Tr.i18n("Seek bar")
                    checked: Config.mediaSeek
                    onToggled: on => Config.mediaSeek = on
                }
            }
            SettingRow {
                id: tintRow
                text: Tr.i18n("Card color")
                detail: Tr.i18n("Also for the player on the desktop.")
                enabled: Layout.mediaCard !== "none" || Layout.mediaPlace === "desktop"
                opacity: enabled ? 1 : .45
                Segmented {
                    options: [{ value: "glass", label: Tr.i18nc("color of the media card", "Glass") },
                              { value: "cover", label: Tr.i18nc("color of the media card", "Cover color") }]
                    value: Config.mediaTint ? "cover" : "glass"
                    onPicked: color => Config.mediaTint = color === "cover"
                }
            }
        }
    }
}
