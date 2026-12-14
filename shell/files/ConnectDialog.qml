import QtQuick
import Quickshell.Io
import ".."
import "../settings"
import "files.js" as Files
import "../settings/dialogkeys.js" as DialogKeys

// Connecting to a server or a phone (the helper's connect, remote.rs): the address, then a name
// and password if the server wants them, or the fingerprint of an SSH server seen for the first
// time. Our own window: kio-fuse never shows KDE's. The text fields have the focus when they
// open; the questions (host key, failure) open with nothing focused (dialogkeys.js).
Rectangle {
    id: root

    required property var win

    // "": closed; "address", "busy", "login", "hostkey", "failed".
    property string stage: ""
    // What is being connected to, and whether it goes to the sidebar once it works.
    property string address
    property bool keep: false
    property string fingerprint
    property string message
    // Only a slow connection shows the window (a phone, a saved server mostly answer at once).
    property bool quiet: false

    visible: stage !== "" && !(stage === "busy" && quiet)
    color: Qt.rgba(0, 0, .06, .35)
    radius: win.corner
    onVisibleChanged: if (!visible) win.focusView()
    onStageChanged: Qt.callLater(focusFirst)
    // The text fields step with Tab themselves.
    Keys.onPressed: event => {
        if (stage !== "address" && stage !== "login")
            DialogKeys.handle(event, [cancelButton, closeButton, trustButton], Window.activeFocusItem)
    }

    // The address form, empty or with the text typed into the path.
    function ask(text) {
        address = text ?? ""
        addressField.text = address
        message = ""
        keep = true
        stage = "address"
    }
    // Connects; keep: put it in the sidebar. Opens the window only if it takes long or a
    // question comes up.
    function open(text, keepIt) {
        address = text
        keep = keepIt
        message = ""
        userField.text = ""
        passwordField.text = ""
        fingerprint = ""
        quiet = true
        showLater.restart()
        start("", "", false, "")
    }

    // Asks for a name and password at once, even with a connection or a saved password: the
    // folder shown is closed to the one connected (a guest, mostly). The new name makes a
    // connection of its own (kio-fuse keeps one for each name), and the folder opens with it.
    function login(text) {
        address = text
        keep = false
        message = ""
        fingerprint = ""
        passwordField.text = ""
        const named = /^[a-z]+:\/\/([^@/:]+)(:[^@/]*)?@/i.exec(address.trim())
        userField.text = named ? decodeURIComponent(named[1]) : ""
        quiet = false
        showLater.stop()
        stage = "login"
    }

    function start(user, password, remember, accepted) {
        stage = "busy"
        job.lines = [address, user, password, remember ? "remember" : "", accepted]
        job.running = true
    }
    function submitAddress() {
        const text = addressField.text.trim()
        if (!text)
            return
        address = text
        message = ""
        quiet = false
        start("", "", false, "")
    }
    function submitLogin() {
        if (!passwordField.text)
            return
        message = ""
        quiet = false
        start(userField.text.trim(), passwordField.text, rememberSwitch.checked, "")
    }
    function trust() {
        quiet = false
        start(userField.text.trim(), passwordField.text, rememberSwitch.checked, fingerprint)
    }
    function close() {
        job.running = false
        showLater.stop()
        passwordField.text = ""
        stage = ""
    }
    function focusFirst() {
        if (stage === "address")
            addressField.focusInput(true)
        else if (stage === "login")
            (userField.text ? passwordField : userField).focusInput(false)
        else if (visible)
            root.forceActiveFocus()
    }

    Timer {
        id: showLater
        interval: 600
        onTriggered: root.quiet = false
    }

    // The server, as people say it.
    readonly property string serverName: {
        const text = address.trim()
        if (text.toLowerCase().startsWith("mtp:/"))
            return decodeURIComponent(text.slice(5).replace(/^\/+/, "").split("/")[0])
        const host = text.replace(/^\\\\/, "").replace(/^[a-z]+:\/+/i, "").replace(/^[^@/]*@/, "").split(/[\/\\]/)[0]
        return host.replace(/:\d+$/, "") || text
    }
    readonly property bool phone: address.trim().toLowerCase().startsWith("mtp:/")

    Process {
        id: job
        property var lines: []
        command: [root.win.helper, "connect"]
        stdinEnabled: true
        onStarted: {
            write(lines.join("\n") + "\n")
            lines = []
        }
        stdout: StdioCollector {
            onStreamFinished: {
                let result
                try {
                    result = JSON.parse(text)
                } catch (e) {
                    result = { error: "failed" }
                }
                root.finish(result)
            }
        }
    }

    function finish(result) {
        showLater.stop()
        if (stage !== "busy")
            return
        passwordField.text = ["wrong", "password", "denied"].includes(result.error) ? "" : passwordField.text
        if (result.path) {
            passwordField.text = ""
            stage = ""
            if (keep)
                win.keepServer(result.url, result.name)
            win.go(result.path)
            return
        }
        quiet = false
        const name = serverName
        switch (result.error) {
        case "password":
            message = ""
            // The name in the address, if there is one ("sftp://anna@computer").
            if (!userField.text) {
                const named = /^[a-z]+:\/\/([^@/:]+)(:[^@/]*)?@/i.exec(address.trim())
                userField.text = named ? decodeURIComponent(named[1]) : ""
            }
            stage = "login"
            break
        case "wrong":
            message = Tr.i18n("The name or the password is not right.")
            stage = "login"
            break
        case "denied":
            message = Tr.i18n("“%1” knows this name, but does not let it into this folder. Try another name.", name)
            stage = "login"
            break
        case "hostkey":
            fingerprint = result.fingerprint
            stage = "hostkey"
            break
        case "changed":
            message = Tr.i18n("“%1” presents itself differently than before. Someone may be pretending to be it, so Files does not connect. If the computer was set up again, ask the person who looks after it.", name)
            stage = "failed"
            break
        case "address":
            message = Tr.i18n("This address is not understood. Examples: smb://nas/Shared, \\\\nas\\Shared, sftp://name@computer")
            stage = "address"
            break
        case "unreachable":
            message = Tr.i18n("“%1” cannot be reached. Check the address and the network connection.", name)
            stage = keep ? "address" : "failed"
            break
        case "missing":
            message = Tr.i18n("There is no such folder on “%1”.", name)
            stage = keep ? "address" : "failed"
            break
        case "unsupported":
            message = Tr.i18n("Files cannot open this kind of address.")
            stage = keep ? "address" : "failed"
            break
        default:
            message = phone ? Tr.i18n("“%1” does not let Files in. Unlock it, and when it asks, allow access to its files (on Android: “File transfer”).", name)
                : Tr.i18n("Files could not connect to “%1”.", name)
            stage = "failed"
        }
        if (stage === "address")
            addressField.text = address
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }
    Shortcut { sequences: ["Escape"]; enabled: root.visible; onActivated: root.close() }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 40)
        height: column.height + 36
        radius: 22
        color: Theme.dark ? "#262b3d" : "#ffffff"
        border.width: 1
        border.color: Theme.line

        MouseArea { anchors.fill: parent }

        Column {
            id: column
            x: 20
            y: 18
            width: parent.width - 40
            spacing: 10

            Rectangle {
                width: 44
                height: 44
                radius: 14
                color: root.stage === "failed" || root.stage === "hostkey" ? Qt.alpha("#e9a23b", .2) : Qt.alpha(Theme.accent, .17)
                Icon {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    path: root.stage === "login" ? "M7 11V8a5 5 0 0 1 10 0v3M5.5 11h13v9.5h-13zM12 15v2"
                        : root.phone ? root.win.icons.phone : root.win.icons.network
                    color: root.stage === "failed" || root.stage === "hostkey" ? "#e9a23b" : Theme.accent
                }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
                text: root.stage === "address" ? Tr.i18n("Connect to a server")
                    : root.stage === "busy" ? Tr.i18n("Connecting to “%1”…", root.serverName)
                    : root.stage === "login" ? Tr.i18n("“%1” asks for a name and password", root.serverName)
                    : root.stage === "hostkey" ? Tr.i18n("Is this really “%1”?", root.serverName)
                    : root.stage === "failed" ? Tr.i18n("Could not connect to “%1”", root.serverName) : ""
            }
            Text {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: root.message && root.stage !== "failed" ? "#d93a40" : Theme.sub
                font { family: Theme.font; pixelSize: 12 }
                text: root.message || (root.stage === "address"
                    ? Tr.i18n("A shared folder of a computer or a storage box at home (smb://), or a computer reached over SSH (sftp://).")
                    : root.stage === "hostkey"
                    ? Tr.i18n("Files has not connected to this computer before. If you can, check that its fingerprint is the same as the one the computer shows:")
                    : "")
            }

            // The address.
            Field {
                id: addressField
                visible: root.stage === "address"
                width: parent.width
                placeholder: Tr.i18n("For example smb://nas/Shared")
                onAccepted: root.submitAddress()
            }

            // Name and password.
            Field {
                id: userField
                visible: root.stage === "login"
                width: parent.width
                placeholder: Tr.i18nc("user name on a server", "Name")
                onAccepted: passwordField.focusInput(false)
            }
            Field {
                id: passwordField
                visible: root.stage === "login"
                width: parent.width
                secret: true
                placeholder: Tr.i18n("Password")
                onAccepted: root.submitLogin()
            }
            Item {
                visible: root.stage === "login"
                width: parent.width
                height: Math.max(rememberSwitch.height, rememberLabel.height)
                Text {
                    id: rememberLabel
                    anchors { left: parent.left; right: rememberSwitch.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.Wrap
                    text: Tr.i18n("Remember the password")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 12 }
                }
                Toggle {
                    id: rememberSwitch
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    label: rememberLabel.text
                    checked: true
                    onToggled: on => checked = on
                }
            }

            // The fingerprint of an SSH server.
            Rectangle {
                visible: root.stage === "hostkey"
                width: parent.width
                height: fingerprintText.implicitHeight + 16
                radius: 12
                color: Theme.fill
                border.width: 1
                border.color: Theme.line
                TextEdit {
                    id: fingerprintText
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 20
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.WrapAnywhere
                    text: root.fingerprint
                    color: Theme.txt
                    selectionColor: Theme.accent
                    selectedTextColor: "white"
                    font { family: "JetBrains Mono"; pixelSize: 12 }
                }
            }

            // Busy.
            Item {
                visible: root.stage === "busy"
                width: parent.width
                height: 6
                Rectangle {
                    anchors.fill: parent
                    radius: 3
                    color: Theme.line
                    clip: true
                    Rectangle {
                        id: sweep
                        width: parent.width / 3
                        height: parent.height
                        radius: 3
                        color: Theme.accent
                        NumberAnimation on x {
                            running: root.stage === "busy" && root.visible
                            loops: Animation.Infinite
                            from: -sweep.width
                            to: sweep.parent.width
                            duration: 1200
                        }
                    }
                }
            }

            Row {
                anchors.right: parent.right
                topPadding: 6
                spacing: 8

                TextButton {
                    id: cancelButton
                    visible: root.stage !== "failed"
                    outlined: true
                    text: Tr.i18nc("button of a dialog", "Cancel")
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : Theme.line }
                    Keys.onReturnPressed: root.close()
                    Keys.onEnterPressed: root.close()
                    Keys.onSpacePressed: root.close()
                    onClicked: root.close()
                }
                TextButton {
                    id: closeButton
                    visible: root.stage === "failed"
                    outlined: true
                    text: Tr.i18nc("button of a dialog", "Close")
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : Theme.line }
                    Keys.onReturnPressed: root.close()
                    Keys.onEnterPressed: root.close()
                    Keys.onSpacePressed: root.close()
                    onClicked: root.close()
                }
                TextButton {
                    id: trustButton
                    visible: root.stage === "hostkey"
                    primary: true
                    text: Tr.i18nc("button: trust an SSH server seen for the first time", "Connect")
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 0; color: Theme.txt }
                    Keys.onReturnPressed: root.trust()
                    Keys.onEnterPressed: root.trust()
                    Keys.onSpacePressed: root.trust()
                    onClicked: root.trust()
                }
                TextButton {
                    id: goButton
                    visible: root.stage === "address" || root.stage === "login"
                    primary: true
                    enabled: root.stage === "address" ? addressField.text.trim() !== "" : passwordField.text !== ""
                    text: Tr.i18nc("button: connect to a server", "Connect")
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 0; color: Theme.txt }
                    onClicked: root.stage === "address" ? root.submitAddress() : root.submitLogin()
                }
            }
        }
    }
}
