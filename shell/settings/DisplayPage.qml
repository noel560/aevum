import QtQuick
import Quickshell
import ".."

// Display. What this machine or session cannot do is not shown.
Page {
    id: page

    readonly property bool saturationAvailable: saturation.available
    readonly property bool screensAvailable: displays.outputs.length > 0

    // The screen being set; the primary one until another is picked.
    property string picked: ""
    readonly property var output: displays.outputs.find(o => o.name === picked) ?? displays.outputs[0] ?? null

    targets: ({ brightness: lightSection, saturation: colorSection, nightLight: colorSection,
                resolution: screenSection, refresh: screenSection, scale: screenSection })

    function refresh() {
        displays.refresh()
        saturation.refresh()
        Backlight.refresh()
        NightLight.refresh()
    }
    onVisibleChanged: if (visible) refresh()

    // Name of a screen for people: the built-in panel, or the model of the monitor.
    function screenName(output) {
        if (/^(eDP|LVDS|DSI)-/.test(output.name))
            return Tr.i18n("Built-in screen")
        const model = Quickshell.screens.find(s => s.name === output.name)?.model
        const twins = Quickshell.screens.filter(s => s.model === model).length > 1
        return !model ? output.name : twins ? model + " (" + output.name + ")" : model
    }

    Saturation { id: saturation }
    Displays { id: displays }

    RevertDialog {
        visible: displays.asking
        screen: Quickshell.screens.find(s => s.name === displays.changed) ?? Quickshell.screens[0]
        seconds: displays.left
        onKeep: displays.keep()
        onRevert: displays.revert()
    }

    Text {
        visible: !page.screensAvailable && !saturation.available && !Backlight.available && !NightLight.available
        width: parent.width
        topPadding: 14
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: Tr.i18n("There is nothing to set for the screen here.")
        color: Theme.sub
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }

    Section {
        id: lightSection
        visible: Backlight.available
        width: parent.width

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Brightness")
                LevelSlider {
                    width: 220
                    value: Backlight.level
                    onMoved: value => Backlight.set(value)
                }
            }
        }
    }

    Section {
        id: colorSection
        visible: saturation.available || NightLight.available
        width: parent.width
        title: Tr.i18nc("screen colors", "Colors")
        note: [saturation.available ? Tr.i18n("Saturation changes the colors of the whole screen at once, screenshots included.") : "",
               NightLight.available ? Tr.i18n("Night light makes the colors warmer, which is easier on the eyes in the evening.") : ""]
            .filter(t => t).join("\n")

        Column {
            width: parent.width
            spacing: 8

            // The effect acts on this window too, so this is a live preview as it is.
            Rectangle {
                visible: saturation.available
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
                    visible: saturation.available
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
                SettingRow {
                    visible: NightLight.available
                    text: Tr.i18n("Night light")
                    Toggle {
                        label: Tr.i18n("Night light")
                        checked: NightLight.on
                        onToggled: NightLight.toggle()
                    }
                }
            }
        }
    }

    Section {
        id: screenSection
        visible: page.screensAvailable
        width: parent.width
        title: Tr.i18nc("settings section: resolution and size", "Picture")
        note: displays.failed ? Tr.i18n("The screen did not accept this setting.")
            : Tr.i18n("Scaling makes text and everything else larger.")

        Column {
            width: parent.width
            spacing: 8

            Segmented {
                visible: displays.outputs.length > 1
                options: displays.outputs.map(o => ({ value: o.name, label: page.screenName(o) }))
                value: page.output?.name ?? ""
                onPicked: name => page.picked = name
            }

            Card {
                width: parent.width
                enabled: !displays.pending

                PickerRow {
                    text: Tr.i18n("Resolution")
                    options: page.output ? displays.resolutions(page.output).map(r => ({
                        value: r.width + "x" + r.height,
                        label: Tr.i18nc("screen resolution: width × height", "%1 × %2", String(r.width), String(r.height))
                    })) : []
                    value: page.output ? page.output.mode.width + "x" + page.output.mode.height : ""
                    onPicked: size => displays.setResolution(page.output, ...size.split("x").map(Number))
                    onExpanded: item => page.show(item)
                }
                PickerRow {
                    text: Tr.i18n("Refresh rate")
                    options: page.output ? displays.rates(page.output).map(m => ({
                        value: m.id, label: Tr.i18nc("refresh rate in hertz", "%1 Hz", displays.rateName(m.rate))
                    })) : []
                    value: page.output?.mode.id ?? ""
                    onPicked: id => displays.apply(page.output, page.output.modes.find(m => m.id === id), page.output.scale)
                    onExpanded: item => page.show(item)
                }
                PickerRow {
                    text: Tr.i18nc("size of text and controls on the screen", "Scaling")
                    options: page.output ? displays.scales(page.output).map(s => ({
                        value: s.toFixed(2),
                        label: Tr.i18nc("percentage", "%1%", Math.round(s * 100))
                    })) : []
                    value: page.output?.scale.toFixed(2) ?? ""
                    onPicked: scale => displays.apply(page.output, page.output.mode, Number(scale))
                    onExpanded: item => page.show(item)
                }
            }
        }
    }
}
