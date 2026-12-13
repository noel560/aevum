import QtQuick
import Quickshell
import Quickshell.Io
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
                arrange: screensSection, orientation: screenSection, hdr: screenSection, colorProfile: screenSection,
                resolution: screenSection, refresh: screenSection, scale: screenSection })
    readonly property bool severalScreens: displays.all.length > 1
    readonly property bool hdrAvailable: displays.outputs.some(o => o.hdr !== "incapable")
    readonly property bool profileAvailable: displays.outputs.some(o => o.icc)

    // Installed color profiles, and whether a file of one is being looked for.
    property var profiles: []
    property bool choosing: false
    function profileOptions(output) {
        const list = [{ value: "sRGB", label: Tr.i18nc("color profile", "Standard (sRGB)") }]
        if (output.edid)
            list.push({ value: "EDID", label: Tr.i18nc("color profile", "From the monitor") })
        const files = profiles.slice()
        if (output.profile && files.indexOf(output.profile) < 0)
            files.push(output.profile)
        for (const path of files)
            list.push({ value: path, label: path.slice(path.lastIndexOf("/") + 1) })
        list.push({ value: "file", label: Tr.i18n("Choose a file…") })
        return list
    }
    Process {
        id: finder
        running: true
        command: ["sh", "-c", 'find /usr/share/color/icc "$HOME/.local/share/icc" "$HOME/.color/icc" '
                  + '-iname "*.ic[cm]" 2>/dev/null | sort']
        stdout: StdioCollector { onStreamFinished: page.profiles = text.split("\n").filter(p => p) }
    }

    function refresh() {
        finder.running = true
        displays.refresh()
        saturation.refresh()
        Backlight.refresh()
        NightLight.refresh()
    }
    onVisibleChanged: {
        choosing = false
        if (visible)
            refresh()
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
        id: screensSection
        visible: page.severalScreens
        width: parent.width
        title: Tr.i18nc("settings section: several monitors", "Screens")
        note: displays.layout === "extend"
            ? Tr.i18n("Drag the screens to where they stand. The one with the bar is the primary screen.")
            : Tr.i18n("Super+P switches between these quickly.")

        Column {
            width: parent.width
            spacing: 8

            Segmented {
                options: [
                    { value: "extend", label: Tr.i18nc("screens: one desktop over all of them", "Extend") },
                    { value: "duplicate", label: Tr.i18nc("screens: the same picture on all of them", "Duplicate") },
                    { value: "only", label: Tr.i18nc("screens: a single one in use", "Only one") }
                ]
                value: displays.layout
                onPicked: mode => {
                    if (mode === displays.layout)
                        return
                    if (mode === "extend")
                        displays.extend()
                    else if (mode === "duplicate")
                        displays.duplicate()
                    else
                        displays.only(page.output.name)
                }
            }

            ScreenArrangement {
                visible: displays.layout === "extend"
                width: parent.width
                displays: displays
                picked: page.output?.name ?? ""
                onPick: name => page.picked = name
            }

            Card {
                visible: displays.layout === "only"
                width: parent.width
                enabled: !displays.pending

                PickerRow {
                    text: Tr.i18n("Screen in use")
                    options: displays.ordered.map(o => ({ value: o.name, label: displays.screenName(o) }))
                    value: displays.outputs[0]?.name ?? ""
                    onPicked: name => displays.only(name)
                    onExpanded: item => page.show(item)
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
                options: displays.outputs.map(o => ({ value: o.name, label: displays.screenName(o) }))
                value: page.output?.name ?? ""
                onPicked: name => page.picked = name
            }

            Card {
                width: parent.width
                enabled: !displays.pending

                SettingRow {
                    visible: displays.outputs.length > 1 && displays.layout === "extend"
                    text: Tr.i18n("Primary screen")
                    Toggle {
                        readonly property bool primary: page.output?.name === displays.outputs[0]?.name
                        label: Tr.i18n("Primary screen")
                        // Another screen is made primary instead of switching this one off.
                        enabled: !primary
                        opacity: enabled ? 1 : .6
                        checked: primary
                        onToggled: displays.setPrimary(page.output.name)
                    }
                }
                PickerRow {
                    text: Tr.i18n("Orientation")
                    options: [
                        { value: "1", label: Tr.i18nc("screen orientation", "Landscape") },
                        { value: "2", label: Tr.i18nc("screen orientation", "Portrait (90°)") },
                        { value: "8", label: Tr.i18nc("screen orientation", "Portrait (270°)") },
                        { value: "4", label: Tr.i18nc("screen orientation", "Upside down") }
                    ]
                    value: String(page.output?.rotation ?? 1)
                    onPicked: turn => displays.setRotation(page.output, Number(turn))
                    onExpanded: item => page.show(item)
                }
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
                    onPicked: id => displays.setMode(page.output, id)
                    onExpanded: item => page.show(item)
                }
                PickerRow {
                    text: Tr.i18nc("size of text and controls on the screen", "Scaling")
                    options: page.output ? displays.scales(page.output).map(s => ({
                        value: s.toFixed(2),
                        label: Tr.i18nc("percentage", "%1%", Math.round(s * 100))
                    })) : []
                    value: page.output?.scale.toFixed(2) ?? ""
                    onPicked: scale => displays.setScale(page.output, Number(scale))
                    onExpanded: item => page.show(item)
                }
                SettingRow {
                    visible: !!page.output && page.output.hdr !== "incapable"
                    text: "HDR"
                    Toggle {
                        label: "HDR"
                        checked: page.output?.hdr === "enabled"
                        onToggled: checked => displays.setHdr(page.output, checked)
                    }
                }
                PickerRow {
                    visible: !!page.output?.icc
                    text: Tr.i18n("Color profile")
                    options: page.output?.icc ? page.profileOptions(page.output) : []
                    value: !page.output ? "" : page.output.source === "ICC" ? page.output.profile : page.output.source
                    onPicked: choice => {
                        if (choice === "file")
                            page.choosing = true
                        else if (choice === "sRGB" || choice === "EDID")
                            displays.setProfile(page.output, choice)
                        else
                            displays.setProfile(page.output, "ICC", choice)
                    }
                    onExpanded: item => page.show(item)
                }
            }

            Loader {
                active: page.choosing
                visible: active
                width: parent.width
                sourceComponent: FileBrowser {
                    id: chooser
                    pictures: false
                    filters: ["*.icc", "*.icm"]
                    emptyText: Tr.i18n("No color profiles in this folder.")
                    current: page.output?.profile ?? ""
                    onPicked: path => {
                        page.choosing = false
                        displays.setProfile(page.output, "ICC", path)
                    }
                    Component.onCompleted: Qt.callLater(() => page.show(chooser))
                }
            }
        }
    }
}
