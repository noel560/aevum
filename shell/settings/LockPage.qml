import QtQuick
import Quickshell
import ".."
import "../lockcommon/look.js" as Look

// Lock screen: the preview stays on the left (above, in a narrow window), every setting beside
// it. Saved to lock.conf at once (Config.setLock); the login screen follows unless switched off.
// Where the clock is, and how it looks: the password and the buttons cannot be moved, so nobody
// can lock themselves out. The picture is the desktop's (Wallpaper page).
Item {
    id: page
    // The login screen is installed and can follow.
    property bool hasLogin: false
    signal wallpaperRequested()

    function reveal(id) { list.reveal(id) }

    readonly property bool narrow: width < 600
    readonly property var look: Config.lockLook
    property string view: "lock"
    readonly property bool isDefault: Look.text(look) === Look.text(Look.DEFAULTS)
    // Fonts that are not installed are not offered.
    readonly property var families: Qt.fontFamilies()

    onVisibleChanged: if (visible) Account.load()

    Column {
        id: left
        x: page.narrow ? (page.width - width) / 2 : 14
        y: 6
        width: page.narrow ? Math.min(330, page.width - 28) : Math.min(340, Math.round(page.width * .43))
        spacing: 10

        Rectangle {
            width: parent.width
            height: preview.height
            radius: 14
            color: "#0d1120"

            ClippingPreview {
                id: preview
                width: parent.width
                login: page.hasLogin && page.view === "login"
            }
        }
        Segmented {
            visible: page.hasLogin
            anchors.horizontalCenter: parent.horizontalCenter
            options: [{ value: "lock", label: Tr.i18nc("which screen the preview shows", "Locked") },
                      { value: "login", label: Tr.i18nc("which screen the preview shows", "At login") }]
            value: page.view
            onPicked: view => page.view = view
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            TextButton {
                text: Tr.i18n("Full screen")
                activeFocusOnTab: true
                Keys.onReturnPressed: clicked()
                Keys.onSpacePressed: clicked()
                onClicked: full.active = true
            }
            TextButton {
                text: Tr.i18nc("button: reset the settings of this page", "Defaults")
                enabled: !page.isDefault
                activeFocusOnTab: enabled
                Keys.onReturnPressed: clicked()
                Keys.onSpacePressed: clicked()
                onClicked: Config.setLock(Look.DEFAULTS)
            }
        }
    }

    Page {
        id: list
        anchors {
            left: page.narrow ? parent.left : left.right
            top: page.narrow ? left.bottom : parent.top
            topMargin: page.narrow ? 6 : 0
            right: parent.right
            bottom: parent.bottom
        }
        targets: ({ lockClock: clockSection, lockBackground: backgroundSection, lockLogin: loginSection })

        Section {
            id: clockSection
            width: parent.width
            title: Tr.i18nc("settings section of the lock screen", "Clock")

            Card {
                width: parent.width

                Option {
                    text: Tr.i18n("Position")
                    note: Tr.i18n("The password always stays in the middle.")

                    Rectangle {
                        width: 150
                        height: 94
                        radius: 12
                        color: Theme.fill
                        border.width: 1
                        border.color: Theme.line

                        // The password, for orientation.
                        Rectangle {
                            x: 55; y: 58
                            width: 40; height: 7; radius: 3.5
                            color: Theme.line
                        }
                        Repeater {
                            model: [{ value: "tl", x: 6, y: 6, label: Tr.i18n("Top left") },
                                    { value: "tc", x: 54, y: 6, label: Tr.i18n("Top center") },
                                    { value: "tr", x: 102, y: 6, label: Tr.i18n("Top right") },
                                    { value: "bl", x: 6, y: 64, label: Tr.i18n("Bottom left") },
                                    { value: "br", x: 102, y: 64, label: Tr.i18n("Bottom right") }]

                            Choice {
                                id: spot
                                required property var modelData
                                x: modelData.x
                                y: modelData.y
                                width: 42
                                height: 24
                                radius: 7
                                selected: page.look.position === modelData.value
                                label: modelData.label
                                onChosen: Config.setLock({ position: modelData.value })

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 24; height: 9; radius: 4
                                    color: spot.selected ? Theme.accent : Theme.sub
                                }
                            }
                        }
                    }
                }
                Option {
                    text: Tr.i18nc("kind of clock", "Style")

                    Flow {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [{ value: "line", sample: "10:24", label: Tr.i18nc("kind of clock", "One line") },
                                    { value: "stack", sample: "10\n24", label: Tr.i18nc("kind of clock", "Stacked") },
                                    { value: "hands", sample: "", label: Tr.i18nc("kind of clock", "Analog") }]

                            Sample {
                                required property var modelData
                                selected: page.look.form === modelData.value
                                label: modelData.label
                                sample: modelData.sample
                                icon: modelData.sample ? "" : Icons.clock
                                onChosen: Config.setLock({ form: modelData.value })
                            }
                        }
                    }
                }
                Option {
                    visible: page.look.form !== "hands"
                    text: Tr.i18n("Font")

                    Flow {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [{ value: "modern", label: Tr.i18nc("style of digits", "Modern") },
                                    { value: "thin", label: Tr.i18nc("style of digits", "Thin") },
                                    { value: "round", label: Tr.i18nc("style of digits", "Round") },
                                    { value: "serif", label: Tr.i18nc("style of digits", "Classic") },
                                    { value: "mono", label: Tr.i18nc("style of digits", "Typewriter") }]
                                .filter(f => page.families.includes(Look.FONTS[f.value].family))

                            Sample {
                                required property var modelData
                                selected: page.look.font === modelData.value
                                label: modelData.label
                                sample: "10:24"
                                face: Look.FONTS[modelData.value]
                                onChosen: Config.setLock({ font: modelData.value })
                            }
                        }
                    }
                }
                Option {
                    text: Tr.i18n("Size")
                    note: preview.limited ? Tr.i18n("Here it only gets as large as leaves room for the password.") : ""

                    Segmented {
                        options: [{ value: "s", label: Tr.i18nc("size of the clock", "Small") },
                                  { value: "m", label: Tr.i18nc("size of the clock", "Medium") },
                                  { value: "l", label: Tr.i18nc("size of the clock", "Large") }]
                        value: page.look.size
                        onPicked: size => Config.setLock({ size: size })
                    }
                }
                Option {
                    text: Tr.i18nc("color of the clock", "Color")

                    Row {
                        spacing: 10

                        Repeater {
                            model: [{ value: "white", label: Tr.i18nc("color of the clock", "White") },
                                    { value: "wall", label: Tr.i18nc("color of the clock", "From the wallpaper") },
                                    { value: "sand", label: Tr.i18nc("color of the clock", "Sand") },
                                    { value: "mint", label: Tr.i18nc("color of the clock", "Mint") },
                                    { value: "rose", label: Tr.i18nc("color of the clock", "Rose") }]

                            Choice {
                                required property var modelData
                                width: 30
                                height: 30
                                radius: 15
                                selected: page.look.color === modelData.value
                                label: modelData.label
                                onChosen: Config.setLock({ color: modelData.value })

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 22; height: 22; radius: 11
                                    color: Look.ink(modelData.value,
                                        String((Config.wallpaperColors && Config.wallpaperColors[0]) || Config.accent))
                                    border.width: 1
                                    border.color: Qt.rgba(0, 0, .12, .25)

                                    Icon {
                                        anchors.centerIn: parent
                                        visible: modelData.value === "wall"
                                        width: 12
                                        height: 12
                                        path: Icons.image
                                        color: "#121a2b"
                                    }
                                }
                            }
                        }
                    }
                }
                SettingRow {
                    text: Tr.i18n("Date")
                    Toggle {
                        label: Tr.i18n("Date")
                        checked: page.look.date
                        onToggled: on => Config.setLock({ date: on })
                    }
                }
            }
        }

        Section {
            id: backgroundSection
            width: parent.width
            title: Tr.i18nc("settings section of the lock screen", "Background")
            note: Tr.i18n("The same picture as on the desktop.")

            Card {
                width: parent.width

                Option {
                    text: Tr.i18nc("how the background picture is shown", "Picture")

                    Flow {
                        width: parent.width
                        spacing: 8

                        Segmented {
                            options: [{ value: "sharp", label: Tr.i18nc("background picture", "Sharp") },
                                      { value: "blurred", label: Tr.i18nc("background picture", "Blurred") }]
                            value: page.look.blur ? "blurred" : "sharp"
                            onPicked: how => Config.setLock({ blur: how === "blurred" })
                        }
                        TextButton {
                            text: Tr.i18n("Change wallpaper")
                            activeFocusOnTab: true
                            Keys.onReturnPressed: clicked()
                            Keys.onSpacePressed: clicked()
                            onClicked: page.wallpaperRequested()
                        }
                    }
                }
            }
        }

        Section {
            id: loginSection
            visible: page.hasLogin
            width: parent.width
            title: Tr.i18nc("settings section of the lock screen", "Login screen")

            Card {
                width: parent.width

                SettingRow {
                    text: Tr.i18n("Look the same at login")
                    detail: page.look.login ? Tr.i18n("Also when the computer starts.")
                                            : Tr.i18n("At startup the default look shows.")
                    Toggle {
                        label: Tr.i18n("Look the same at login")
                        checked: page.look.login
                        onToggled: on => Config.setLock({ login: on })
                    }
                }
            }
        }
    }

    // Try it at real size. Does not lock; any click or Esc goes back.
    LazyLoader {
        id: full
        OverlayWindow {
            id: window
            visible: true

            Rectangle {
                anchors.fill: parent
                color: "black"
                focus: true
                Keys.onEscapePressed: full.active = false

                ClippingPreview {
                    anchors.centerIn: parent
                    width: parent.width
                    radius: 0
                    screen: Qt.size(window.width || 1280, window.height || 800)
                    login: page.hasLogin && page.view === "login"
                }
                MouseArea { anchors.fill: parent; onClicked: full.active = false }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 14
                    width: hint.implicitWidth + 32
                    height: 32
                    radius: 16
                    color: Qt.rgba(16 / 255, 20 / 255, 32 / 255, .78)
                    opacity: fade.running ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 600 } }
                    Timer { id: fade; interval: 3500; running: true }

                    Text {
                        id: hint
                        anchors.centerIn: parent
                        text: Tr.i18n("This is how it will look. Click or press Esc to go back.")
                        color: "white"
                        font { family: Theme.font; pixelSize: 13 }
                    }
                }
            }
        }
    }

    // A name above its control.
    component Option: Item {
        id: option
        property string text
        property string note
        default property alias content: control.data

        width: parent.width
        height: stack.height + 18

        Column {
            id: stack
            y: 9
            width: parent.width
            spacing: 8

            Text {
                text: option.text
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
            }
            Item {
                id: control
                width: parent.width
                height: childrenRect.height
            }
            Text {
                visible: option.note !== ""
                width: parent.width
                wrapMode: Text.WordWrap
                text: option.note
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
        }
    }

    // One of several: a ring around the chosen one, also usable from the keyboard.
    component Choice: Rectangle {
        id: choice
        property bool selected: false
        property string label
        signal chosen()

        color: mouse.containsMouse ? Theme.hover : "transparent"
        border.width: selected || activeFocus ? 2 : 0
        border.color: activeFocus ? Theme.txt : Theme.accent
        activeFocusOnTab: true
        Keys.onReturnPressed: chosen()
        Keys.onSpacePressed: chosen()
        Accessible.role: Accessible.RadioButton
        Accessible.name: label
        Accessible.checked: selected

        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: choice.chosen() }
    }

    // A choice shown by an example, with its name below.
    component Sample: Choice {
        id: tile
        property string sample
        property string icon
        property var face: Look.FONTS.modern

        width: Math.max(62, name.implicitWidth + 16)
        height: 54
        radius: 12
        border.width: selected || activeFocus ? 2 : 1
        border.color: activeFocus ? Theme.txt : selected ? Theme.accent : Theme.line

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6 + (26 - height) / 2
            visible: tile.icon === ""
            horizontalAlignment: Text.AlignHCenter
            text: tile.sample
            lineHeight: tile.sample.includes("\n") ? .85 : 1
            color: Theme.txt
            font {
                family: tile.face.family
                weight: tile.face.weight
                pixelSize: tile.sample.includes("\n") ? 12 : 18
            }
        }
        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 9
            visible: tile.icon !== ""
            width: 20
            height: 20
            path: tile.icon
        }
        Text {
            id: name
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            text: tile.label
            color: Theme.txt
            font { family: Theme.font; pixelSize: 11 }
        }
    }
}
