import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Password dialog (askPassword in the design). KWin animates opening and closing. A click outside
// the panel does not close it, so a misclick cannot interrupt the operation.
Scope {
    id: scope
    // Quickshell's AuthFlow; null if there is no request.
    property var flow: null
    // Password sent, waiting for the answer.
    property bool busy: false
    property string error: ""
    // Name of the active screen; the window does not appear until it is known.
    property string screenName: ""
    readonly property string userName: Quickshell.env("USER") || ""

    onFlowChanged: {
        busy = false
        error = ""
        input.text = ""
        screenName = ""
        if (!flow)
            return
        output.running = true
        // If the own user is also an administrator, ask for their password.
        const own = Array.from(flow.identities).find(i => i.string === userName || i.displayName === userName)
        if (own)
            flow.selectedIdentity = own
    }

    Process {
        id: output
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector { onStreamFinished: scope.screenName = text.trim() || "?" }
    }

    Connections {
        target: scope.flow
        function onAuthenticationFailed() {
            scope.busy = false
            scope.error = Tr.i18n("Wrong password. Try again.")
            input.text = ""
        }
        function onIsResponseRequiredChanged() {
            if (scope.flow.isResponseRequired)
                scope.busy = false
        }
    }

    function submit() {
        if (!flow?.isResponseRequired || busy)
            return
        if (!input.text) {
            error = Tr.i18n("Enter your password.")
            return
        }
        busy = true
        error = ""
        flow.submit(input.text)
        input.text = ""
    }
    function cancel() {
        input.text = ""
        flow?.cancelAuthenticationRequest()
    }

    OverlayWindow {
        id: root
        screen: Quickshell.screens.find(s => s.name === scope.screenName) ?? Quickshell.screens[0]

        visible: scope.flow !== null && scope.screenName !== ""
        onVisibleChanged: if (visible) input.forceActiveFocus()
        // .scrim
        color: Qt.rgba(0, 8 / 255, 35 / 255, .35)

        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        Glass {
            id: panel
            anchors.centerIn: parent
            width: Math.min(380, parent.width - 24)
            height: col.height + 48
            radius: 30
            level: "panel"
            textShadow: true

            Column {
                id: col
                x: 24
                y: 24
                width: parent.width - 48

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Tr.i18n("Authorization required")
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: 18; weight: Font.Bold }
                }
                // The request text comes from polkit, in the language of the requesting program.
                Text {
                    width: parent.width
                    topPadding: 6
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: scope.flow?.message ?? ""
                    textFormat: Text.PlainText
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: Theme.fontSize }
                }

                Item { width: 1; height: 16 }

                // With several administrators one can be chosen.
                Flow {
                    visible: (scope.flow?.identities.length ?? 0) > 1
                    width: parent.width
                    spacing: 6
                    bottomPadding: 11

                    Repeater {
                        model: scope.flow?.identities ?? []
                        TextButton {
                            required property var modelData
                            primary: scope.flow?.selectedIdentity === modelData
                            text: modelData.displayName || modelData.string
                            enabled: !scope.busy
                            onClicked: {
                                scope.error = ""
                                scope.flow.selectedIdentity = modelData
                                input.forceActiveFocus()
                            }
                        }
                    }
                }

                Text {
                    // For another user's password their name shows too; a prompt other than for a password
                    // (e.g. a code) is printed with the system's text.
                    readonly property var who: scope.flow?.selectedIdentity
                    readonly property string prompt: (scope.flow?.inputPrompt ?? "").replace(/[:\s]+$/, "")
                    width: parent.width
                    text: prompt && !["password", Tr.i18n("Password").toLowerCase()].includes(prompt.toLowerCase()) ? prompt
                        : who && who.string !== scope.userName && who.displayName !== scope.userName
                            ? Tr.i18nc("%1 is a user name", "Password (%1)", who.displayName || who.string) : Tr.i18n("Password")
                    textFormat: Text.PlainText
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                }

                Item { width: 1; height: 5 }

                // .input input
                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 13
                    color: palette.light
                    border.width: input.activeFocus ? 2 : 1
                    border.color: input.activeFocus ? Theme.accent : palette.shadow
                    opacity: scope.busy ? .5 : 1

                    TextInput {
                        id: input
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        clip: true
                        focus: true
                        readOnly: scope.busy
                        echoMode: scope.flow?.responseVisible ? TextInput.Normal : TextInput.Password
                        color: palette.windowText
                        selectionColor: Theme.accent
                        selectedTextColor: "white"
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                        onTextEdited: scope.error = ""
                        Keys.onReturnPressed: scope.submit()
                        Keys.onEnterPressed: scope.submit()
                        Keys.onEscapePressed: scope.cancel()
                    }
                }

                // .error; the system's own message (e.g. locked account, fingerprint) goes here too.
                Text {
                    width: parent.width
                    topPadding: 6
                    height: Math.max(25, implicitHeight)
                    wrapMode: Text.Wrap
                    text: scope.flow?.supplementaryMessage || scope.error
                    textFormat: Text.PlainText
                    color: scope.error || scope.flow?.supplementaryIsError ? "#e5383f" : palette.placeholderText
                    font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                }

                Item { width: 1; height: 8 }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    TextButton {
                        text: Tr.i18n("Cancel")
                        onClicked: scope.cancel()
                    }
                    TextButton {
                        primary: true
                        text: Tr.i18n("Authorize")
                        enabled: !scope.busy
                        onClicked: scope.submit()
                    }
                }
            }
        }
    }
}
