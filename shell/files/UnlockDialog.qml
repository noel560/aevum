import QtQuick
import Quickshell.Io
import ".."
import "../settings"
import "../settings/dialogkeys.js" as DialogKeys

// The password of an encrypted drive (LUKS or BitLocker): the helper's unlock (crypt.rs) unlocks
// it through UDisks and mounts what is inside, then the folder opens. Our own window, so KDE's
// never comes up. The password goes to the helper on stdin, never as an argument; the field is
// emptied as soon as it is sent. With a saved password the window shows only if it takes long or
// the saved one no longer works. The failure opens with nothing focused (dialogkeys.js).
Rectangle {
    id: root

    required property var win

    // "": closed; "ask", "busy", "failed".
    property string stage: ""
    property var drive: ({})
    property string message
    // Trying the saved password: shown only if it takes long.
    property bool quiet: false

    visible: stage !== "" && !(stage === "busy" && quiet)
    color: Qt.rgba(0, 0, .06, .35)
    radius: win.corner
    onVisibleChanged: if (!visible) win.focusView()
    onStageChanged: Qt.callLater(focusFirst)
    Keys.onPressed: event => {
        if (stage === "failed")
            DialogKeys.handle(event, [closeButton], Window.activeFocusItem)
    }

    readonly property string driveName: stage ? win.driveName(drive) : ""
    readonly property bool bitlocker: drive.encryption === "BitLocker"

    // Tries the saved password first, if there is one.
    function open(target) {
        if (win.drives.hasSaved(target)) {
            drive = target
            message = ""
            passwordField.text = ""
            quiet = true
            showLater.restart()
            stage = "busy"
            job.lines = ["", ""]
            job.running = true
        } else {
            ask(target)
        }
    }
    function ask(target) {
        drive = target
        message = ""
        passwordField.text = ""
        rememberSwitch.checked = false
        quiet = false
        stage = "ask"
    }
    function submit() {
        if (!passwordField.text)
            return
        message = ""
        quiet = false
        job.lines = [passwordField.text, rememberSwitch.checked ? "remember" : ""]
        job.remember = rememberSwitch.checked
        passwordField.text = ""
        stage = "busy"
        job.running = true
    }
    // For tests (fajlok.qml).
    function setRemember(on) { rememberSwitch.checked = on }
    function close() {
        // Unlocking cannot be called back once it has started.
        if (stage === "busy")
            return
        passwordField.text = ""
        stage = ""
    }
    function focusFirst() {
        if (stage === "ask")
            passwordField.focusInput(false)
        else if (visible)
            root.forceActiveFocus()
    }

    Timer {
        id: showLater
        interval: 600
        onTriggered: root.quiet = false
    }

    Process {
        id: job
        // The password and "remember", a line each; emptied once written.
        property var lines: []
        property bool remember: false
        command: [root.win.helper, "unlock", root.drive.device ?? ""]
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
        root.win.drives.reload()
        if (job.remember || result.error === "saved")
            root.win.drives.reloadSaved()
        job.remember = false
        quiet = false
        if (result.path) {
            stage = ""
            win.go(result.path)
            return
        }
        switch (result.error) {
        case "password":
            message = ""
            stage = "ask"
            break
        case "saved":
            message = Tr.i18n("The saved password does not open the drive any more. Type the password again.")
            rememberSwitch.checked = true
            stage = "ask"
            break
        case "wrong":
            message = bitlocker ? Tr.i18n("This is not the password or the recovery key of the drive. Try again.")
                : Tr.i18n("This is not the password of the drive. Try again.")
            stage = "ask"
            break
        case "cancel":
            stage = ""
            break
        case "nofs":
            message = Tr.i18n("The drive is unlocked, but Files does not know what is on it.")
            stage = "failed"
            break
        case "unsupported":
            message = Tr.i18n("This kind of encryption cannot be opened on this computer.")
            stage = "failed"
            break
        default:
            message = Tr.i18n("The drive could not be opened.")
            stage = "failed"
        }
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
                color: root.stage === "failed" ? Qt.alpha("#e9a23b", .2) : Qt.alpha(Theme.accent, .17)
                Icon {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    path: "M7 11V8a5 5 0 0 1 10 0v3M5.5 11h13v9.5h-13zM12 15v2"
                    color: root.stage === "failed" ? "#e9a23b" : Theme.accent
                }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
                text: root.stage === "busy" ? Tr.i18n("Unlocking “%1”…", root.driveName)
                    : root.stage === "failed" ? Tr.i18n("Could not open “%1”", root.driveName)
                    : Tr.i18n("“%1” is encrypted", root.driveName)
            }
            Text {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: root.message && root.stage !== "failed" ? "#d93a40" : Theme.sub
                font { family: Theme.font; pixelSize: 12 }
                text: root.message || (root.stage === "ask"
                    ? (root.bitlocker ? Tr.i18n("Type the password of the drive, or its 48-digit recovery key.")
                                      : Tr.i18n("Type the password of the drive to open it."))
                    : "")
            }

            Field {
                id: passwordField
                visible: root.stage === "ask"
                width: parent.width
                secret: true
                placeholder: root.bitlocker ? Tr.i18n("Password or recovery key") : Tr.i18n("Password")
                onAccepted: root.submit()
            }
            Item {
                visible: root.stage === "ask"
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
                    checked: false
                    onToggled: on => checked = on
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
                visible: root.stage !== "busy"

                TextButton {
                    id: cancelButton
                    visible: root.stage === "ask"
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
                    id: unlockButton
                    visible: root.stage === "ask"
                    primary: true
                    enabled: passwordField.text !== ""
                    text: Tr.i18nc("button: open an encrypted drive", "Unlock")
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 0; color: Theme.txt }
                    Keys.onReturnPressed: root.submit()
                    Keys.onEnterPressed: root.submit()
                    Keys.onSpacePressed: root.submit()
                    onClicked: root.submit()
                }
            }
        }
    }
}
