import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Appearance: light or dark mode, window style and buttons, glass, accent color.
Page {
    id: page

    // Whether the login screen follows the mode.
    property bool loginFollows: false

    // The window button side can be set only with our own window frame (session/install-decoration.sh);
    // the session then puts its config folder in front of KWin.
    readonly property bool buttonsAvailable: (Quickshell.env("XDG_CONFIG_DIRS") || "").includes("/aevum/decoration-xdg")

    targets: ({ mode: modeSection, style: styleSection, buttons: buttonsSection, outline: outlineSection,
               glassStyle: glassStyleSection, glassAdaptive: adaptiveSection, refraction: refractionSection, accent: accentSection })

    Process {
        running: true
        command: ["sh", "-c", "[ -x /usr/local/lib/aevum/aevum-login-mode ] "
            + "&& [ -f /usr/share/polkit-1/actions/org.aevum.login-mode.policy ] "
            + "&& grep -qx Current=aevum /etc/sddm.conf.d/10-aevum.conf"]
        onExited: code => page.loginFollows = code === 0
    }

    Section {
        id: modeSection
        width: parent.width
        title: Tr.i18n("Light or dark mode")
        note: page.loginFollows ? Tr.i18n("The login screen follows this too.") : ""

        Row {
            spacing: 12
            Repeater {
                model: [
                    { dark: false, label: Tr.i18n("Light"), from: "#8fc4ff", to: "#e8e4ff", window: "#d9ffffff" },
                    { dark: true, label: Tr.i18n("Dark"), from: "#10146a", to: "#3a2a9a", window: "#e614182c" }
                ]
                ChoiceCard {
                    id: card
                    required property var modelData
                    label: modelData.label
                    selected: Theme.dark === modelData.dark
                    onClicked: Theme.setDark(modelData.dark)

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: card.modelData.from }
                            GradientStop { position: 1; color: card.modelData.to }
                        }
                    }
                    // Small window and dock.
                    Rectangle {
                        x: 24; y: 16; width: 68; height: 42; radius: 6
                        color: card.modelData.window
                    }
                    Rectangle {
                        x: 40; y: 66; width: 52; height: 8; radius: 4
                        color: card.modelData.window
                    }
                }
            }
        }
    }

    // Without blur behind windows there is only the solid look: nothing to choose.
    Section {
        id: styleSection
        visible: WindowLook.blur
        width: parent.width
        title: Tr.i18n("Window style")
        note: Tr.i18n("Other programs keep their own content; with Glass their title bar turns to glass too.")

        Flow {
            width: parent.width
            spacing: 12

            Repeater {
                // Fill of the sidebar and of the content in the preview.
                model: [
                    { id: "glass", label: Tr.i18nc("window style", "Glass"), side: "#73ffffff", pane: "#73ffffff" },
                    { id: "mixed", label: Tr.i18nc("window style", "Mixed"), side: "#73ffffff", pane: "#ffffffff" },
                    { id: "solid", label: Tr.i18nc("window style", "Solid"), side: "#ffe6e9f0", pane: "#ffffffff" }
                ]
                ChoiceCard {
                    id: choice
                    required property var modelData
                    label: modelData.label
                    selected: WindowLook.style === modelData.id
                    onClicked: WindowLook.setStyle(modelData.id)

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#58a6e0" }
                            GradientStop { position: 1; color: "#1c4fe0" }
                        }
                    }
                    Rectangle {
                        x: 14; y: 12; width: 30; height: 56; radius: 6
                        color: choice.modelData.side
                    }
                    Rectangle {
                        x: 48; y: 12; width: 70; height: 56; radius: 6
                        color: choice.modelData.pane
                    }
                }
            }
        }
    }

    Section {
        id: buttonsSection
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
        id: outlineSection
        width: parent.width
        // The glass effect draws it (session/glass/liquid-material.patch).
        visible: Theme.material
        title: Tr.i18n("Glass outline")
        note: Tr.i18n("The light that catches the corners of the glass.")

        Segmented {
            options: [
                { value: "off", label: Tr.i18nc("glass outline", "Off") },
                { value: "subtle", label: Tr.i18nc("glass outline", "Subtle") },
                { value: "normal", label: Tr.i18nc("glass outline", "Normal") },
                { value: "strong", label: Tr.i18nc("glass outline", "Strong") }
            ]
            value: Config.glassOutline
            onPicked: value => Config.setGlass(Config.glassRefraction, Config.glassStyle, Config.glassAdaptive, value)
        }
    }

    // Both only mean something with the glass effect (without it every panel is solid).
    Section {
        id: glassStyleSection
        width: parent.width
        visible: Theme.glassLoaded
        title: Tr.i18n("Glass style")
        note: Tr.i18n("Thicker glass blurs and covers more of what is behind it, so text is easier to read.")

        Segmented {
            options: [
                { value: "clear", label: Tr.i18nc("glass style", "Clear") },
                { value: "regular", label: Tr.i18nc("glass style", "Regular") },
                { value: "thick", label: Tr.i18nc("glass style", "Thick") }
            ]
            value: Config.glassStyle
            onPicked: value => Config.setGlass(Config.glassRefraction, value, Config.glassAdaptive, Config.glassOutline)
        }
    }

    // Only with a glass effect that tones the panels itself (session/glass/adaptive-tint.patch).
    Section {
        id: adaptiveSection
        width: parent.width
        visible: Theme.glassLoaded && Theme.glassPanelTint
        note: Tr.i18n("The bar, menus and panels turn to dark glass over a dark background and to light glass over a light one, and cover more where text needs it. Off: they follow light or dark mode.")

        Card {
            width: parent.width
            SettingRow {
                text: Tr.i18n("Adapt to the background")
                detail: Tr.i18n("Menus, panels and app windows with text")
                Toggle {
                    label: Tr.i18n("Adapt to the background")
                    checked: Config.glassAdaptive
                    onToggled: on => Config.setGlass(Config.glassRefraction, Config.glassStyle, on, Config.glassOutline)
                }
            }
        }
    }

    Section {
        id: refractionSection
        width: parent.width
        visible: Theme.glassLoaded
        title: Tr.i18n("Refraction")
        note: Tr.i18n("How much the edge of the glass bends the picture behind it, like a lens.")

        Segmented {
            options: [
                { value: "off", label: Tr.i18nc("glass refraction", "Off") },
                { value: "subtle", label: Tr.i18nc("glass refraction", "Subtle") },
                { value: "normal", label: Tr.i18nc("glass refraction", "Normal") },
                { value: "strong", label: Tr.i18nc("glass refraction", "Strong") }
            ]
            value: Config.glassRefraction
            onPicked: value => Config.setGlass(value, Config.glassStyle, Config.glassAdaptive, Config.glassOutline)
        }
    }

    Section {
        id: accentSection
        width: parent.width
        title: Tr.i18n("Accent color")
        note: Tr.i18n("Buttons, switches and selections get this color.")

        AccentPicker {
            width: parent.width
            onExpanded: Qt.callLater(() => page.show(this))
        }
    }
}
