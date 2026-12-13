import QtQuick
import ".."

// Display. What this machine or session cannot do is not shown.
Page {
    id: page

    readonly property bool saturationAvailable: saturation.available

    targets: ({ saturation: saturationSection })

    onVisibleChanged: if (visible) saturation.refresh()

    Saturation { id: saturation }

    Text {
        visible: !saturation.available
        width: parent.width
        topPadding: 14
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: Tr.i18n("There is nothing to set for the screen here.")
        color: Theme.sub
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }

    Section {
        id: saturationSection
        visible: saturation.available
        width: parent.width
        title: Tr.i18nc("screen colors", "Colors")
        note: Tr.i18n("Changes the colors of the whole screen at once, screenshots included.")

        Column {
            width: parent.width
            spacing: 8

            // The effect acts on this window too, so this is a live preview as it is.
            Rectangle {
                width: parent.width
                height: 96
                radius: 18
                border.width: 1
                border.color: Theme.line
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#d9443a" }
                    GradientStop { position: .13; color: "#ef8a1f" }
                    GradientStop { position: .26; color: "#e8c51c" }
                    GradientStop { position: .39; color: "#3fa34d" }
                    GradientStop { position: .52; color: "#1677ff" }
                    GradientStop { position: .65; color: "#5b50d6" }
                    GradientStop { position: .76; color: "#d8489a" }
                    // Muted colors, where the difference shows the most.
                    GradientStop { position: .88; color: "#c98d6b" }
                    GradientStop { position: 1; color: "#8a9a7b" }
                }
            }

            Card {
                width: parent.width

                SettingRow {
                    text: Tr.i18n("Saturation")

                    Row {
                        spacing: 12

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 44
                            horizontalAlignment: Text.AlignRight
                            text: Tr.i18nc("percentage", "%1%", saturation.percent)
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: Theme.fontSize }
                        }
                        LevelSlider {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 220
                            value: (saturation.percent - saturation.minimum) / (saturation.maximum - saturation.minimum)
                            // Steps of 5%.
                            onMoved: value => saturation.set(5 * Math.round(
                                (saturation.minimum + value * (saturation.maximum - saturation.minimum)) / 5))
                        }
                        TextButton {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Tr.i18nc("button: back to the default value", "Reset")
                            enabled: saturation.percent !== 100
                            onClicked: saturation.set(100)
                        }
                    }
                }
            }
        }
    }
}
