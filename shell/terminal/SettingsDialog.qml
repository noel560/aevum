import QtQuick
import Quickshell.Io
import ".."
import "../settings"

// Terminal's settings, in plain words (Ctrl+, or the ⋯ menu): text size, font, colours and how
// far back one can scroll. Everything applies at once; Esc or a click beside it closes it.
Rectangle {
    id: root

    required property var win
    required property var settings
    property bool open: false

    visible: open
    color: Qt.rgba(0, 0, .06, .25)
    radius: win.corner

    function show() {
        open = true
        fonts.running = true
        Qt.callLater(() => root.forceActiveFocus())
    }
    function close() {
        if (!open)
            return
        open = false
        win.current?.focusTerm()
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            root.close()
            event.accepted = true
        }
    }

    // The fixed-width fonts that are installed. Ours comes first, under its plain name; the
    // variants of the same family and the old bitmap fonts are left out.
    property var families: []
    readonly property var choices: [{ value: "", label: "JetBrains Mono" }]
        .concat(families.map(f => ({ value: f, label: f })))
    Process {
        id: fonts
        command: ["fc-list", ":spacing=mono:scalable=true", "family"]
        stdout: StdioCollector {
            onStreamFinished: root.families = [...new Set(text.split("\n").map(line => line.split(",")[0].trim())
                .filter(f => f && !/JetBrains ?Mono|Nerd|Emoji|SignWriting/.test(f)))].sort()
        }
    }

    component Label: Text {
        width: parent.width
        wrapMode: Text.Wrap
        topPadding: 8
        color: Theme.sub
        font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.close()
        onWheel: wheel => wheel.accepted = true
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(400, parent.width - 24)
        height: Math.min(content.height + 32, parent.height - 24)
        radius: 22
        color: Theme.dark ? "#262b3d" : "#ffffff"
        border.width: 1
        border.color: Theme.line

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }

        Flickable {
            anchors { fill: parent; leftMargin: 20; rightMargin: 20; topMargin: 16; bottomMargin: 16 }
            contentWidth: width
            contentHeight: content.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: content
                width: parent.width
                spacing: 6

                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: Tr.i18n("Terminal settings")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
                }

                Label { text: Tr.i18n("Text size") }
                Row {
                    spacing: 10
                    SmallButton {
                        path: Icons.minus
                        label: Tr.i18n("Smaller text")
                        enabled: root.settings.fontSize > 6
                        onClicked: root.win.zoom(-1)
                    }
                    Text {
                        width: 32
                        height: 28
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: root.settings.fontSize
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                    }
                    SmallButton {
                        path: Icons.plus
                        label: Tr.i18n("Larger text")
                        enabled: root.settings.fontSize < 32
                        onClicked: root.win.zoom(1)
                    }
                }

                Label { text: Tr.i18n("Font") }
                // Each name in its own font.
                ListView {
                    width: parent.width
                    height: Math.min(contentHeight, 4 * 32)
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.choices

                    delegate: Rectangle {
                        id: choice
                        required property var modelData
                        readonly property bool selected: modelData.value === root.settings.font

                        width: ListView.view.width
                        height: 32
                        radius: 10
                        color: selected ? Theme.fill2 : mouse.containsMouse ? Theme.hover : "transparent"
                        border.width: activeFocus ? 2 : 0
                        border.color: Theme.accent
                        activeFocusOnTab: true
                        Keys.onReturnPressed: root.settings.set("font", modelData.value)
                        Keys.onSpacePressed: root.settings.set("font", modelData.value)
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.label
                        Accessible.checked: selected

                        Text {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: choice.modelData.label
                            color: Theme.txt
                            font { family: choice.modelData.value || Theme.termFont; pixelSize: 13 }
                        }
                        Icon {
                            visible: choice.selected
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            width: 14
                            height: 14
                            path: Icons.check
                            color: Theme.accentInk
                        }
                        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.settings.set("font", choice.modelData.value) }
                    }
                }

                Label { text: Tr.i18n("Colors") }
                Row {
                    id: swatches
                    width: parent.width
                    spacing: 6
                    readonly property var options: [
                        { value: "auto", label: Tr.i18nc("terminal colors that follow light or dark mode", "Automatic") },
                        { value: "light", label: Tr.i18nc("terminal colors", "Light") },
                        { value: "dark", label: Tr.i18nc("terminal colors", "Dark") },
                        { value: "black", label: Tr.i18nc("terminal colors", "Black") },
                        { value: "sepia", label: Tr.i18nc("terminal colors", "Sepia") }
                    ]

                    Repeater {
                        model: swatches.options

                        Column {
                            id: swatch
                            required property var modelData
                            readonly property bool selected: modelData.value === root.settings.colors
                            readonly property bool auto_: modelData.value === "auto"
                            readonly property var scheme: root.settings.schemes[auto_ ? "light" : modelData.value]
                            width: (swatches.width - 4 * swatches.spacing) / 5
                            spacing: 4

                            Rectangle {
                                width: parent.width
                                height: 40
                                radius: 10
                                color: swatch.scheme.background
                                border.width: swatch.selected || activeFocus ? 2 : 1
                                border.color: swatch.selected || activeFocus ? Theme.accent : Theme.line
                                activeFocusOnTab: true
                                Keys.onReturnPressed: root.settings.set("colors", swatch.modelData.value)
                                Keys.onSpacePressed: root.settings.set("colors", swatch.modelData.value)
                                Accessible.role: Accessible.RadioButton
                                Accessible.name: swatch.modelData.label
                                Accessible.checked: swatch.selected

                                // Automatic: light on the left, dark on the right.
                                Rectangle {
                                    visible: swatch.auto_
                                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 2 }
                                    width: parent.width / 2 - 2
                                    topRightRadius: 8
                                    bottomRightRadius: 8
                                    color: root.settings.schemes.dark.background
                                }
                                Text {
                                    x: (parent.width / (swatch.auto_ ? 2 : 1) - width) / 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Aa"
                                    color: swatch.scheme.text
                                    font { family: root.settings.font || Theme.termFont; pixelSize: 13 }
                                }
                                Text {
                                    visible: swatch.auto_
                                    x: parent.width * .75 - width / 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Aa"
                                    color: root.settings.schemes.dark.text
                                    font { family: root.settings.font || Theme.termFont; pixelSize: 13 }
                                }
                                MouseArea { anchors.fill: parent; onClicked: root.settings.set("colors", swatch.modelData.value) }
                            }
                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: swatch.modelData.label
                                color: swatch.selected ? Theme.txt : Theme.sub
                                font { family: Theme.font; pixelSize: 11 }
                            }
                        }
                    }
                }

                Column {
                    visible: !!root.win.scrollback
                    width: parent.width
                    spacing: 6

                    Label { text: Tr.i18n("Scroll back") }
                    Segmented {
                        value: String(root.settings.history)
                        options: [
                            { value: "1000", label: Tr.i18nc("how much earlier output is kept", "Short") },
                            { value: "10000", label: Tr.i18nc("how much earlier output is kept", "Normal") },
                            { value: "100000", label: Tr.i18nc("how much earlier output is kept", "Long") }
                        ]
                        onPicked: value => root.settings.set("history", Number(value))
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: Tr.i18n("Keeps the last %1 lines of each tab to scroll back to.",
                            root.settings.history.toLocaleString(Qt.locale(), "f", 0))
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 11 }
                    }
                }

                Item {
                    width: parent.width
                    height: 40
                    TextButton {
                        anchors { left: parent.left; bottom: parent.bottom }
                        outlined: true
                        text: Tr.i18n("Reset to defaults")
                        activeFocusOnTab: true
                        Keys.onReturnPressed: root.settings.reset()
                        Keys.onSpacePressed: root.settings.reset()
                        onClicked: root.settings.reset()
                    }
                    TextButton {
                        anchors { right: parent.right; bottom: parent.bottom }
                        primary: true
                        text: Tr.i18n("Done")
                        activeFocusOnTab: true
                        Keys.onReturnPressed: root.close()
                        Keys.onSpacePressed: root.close()
                        onClicked: root.close()
                    }
                }
            }
        }
    }
}
