import QtQuick
import org.kde.plasma.private.keyboardindicator as Keyboard
import org.kde.plasma.private.sessions

// Zárképernyő (#lock a tervben). A KWin kscreenlocker_greet folyamata tölti be, ezért itt
// nincs Quickshell. Kívülről kapja: authenticator, kscreenlocker_userName, _userImage.
// A Backdrop.qml és a Blob.qml a shell/ mappából kerül mellé (session/install-lock.sh).
Item {
    id: root

    // Ezeket a kscreenlocker keresi a gyökérelemen.
    property bool viewVisible: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()

    readonly property var locale: Qt.locale("hu_HU")
    property date now: new Date()
    property string message
    property string pending          // PAM-várakozás alatt beküldött jelszó
    property int failures: 0
    property bool noPassword: false  // jelszó nélkül is feloldható

    implicitWidth: 800
    implicitHeight: 600

    function submit() {
        if (noPassword) {
            Qt.quit()
        } else if (!input.text) {
            message = "Írd be a jelszót."
            shake.restart()
        } else {
            message = ""
            authenticator.startAuthenticating()
            if (authenticator.inPasswordDelay)
                pending = input.text
            else
                authenticator.respond(input.text)
        }
    }

    onClearPassword: input.text = ""
    Component.onCompleted: {
        authenticator.startAuthenticating()
        input.forceActiveFocus()
    }

    Connections {
        target: authenticator
        function onSucceeded() {
            authenticator.stopAuthenticating()
            if (authenticator.hadPrompt)
                Qt.quit()
            else
                root.noPassword = true
        }
        function onFailed(kind) {
            if (kind !== 0)  // ujjlenyomat, kártya: nem a beírt jelszó
                return
            root.failures++
            // Az Arch alapbeállítása (pam_faillock): 3 hiba után 10 perc.
            root.message = root.failures < 3 ? "Hibás jelszó."
                : "Hibás jelszó. Sok rossz próba után 10 percig a jó jelszó sem működik."
            input.text = ""
            shake.restart()
            authenticator.startAuthenticating()
        }
        function onInPasswordDelayChanged() {
            if (!authenticator.inPasswordDelay && root.pending) {
                authenticator.respond(root.pending)
                root.pending = ""
            }
        }
        function onErrorMessageChanged() {
            if (authenticator.errorMessage)
                root.message = authenticator.errorMessage
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.now = new Date()
            if (!authenticator.unlocked)
                authenticator.startAuthenticating()
        }
    }

    Keyboard.KeyState { id: capsLock; key: Qt.Key_CapsLock }
    SessionManagement { id: session }

    // A háttér a KDE színsémát követi, mint a shell (Theme.qml).
    SystemPalette { id: palette }
    Backdrop { anchors.fill: parent; dark: palette.window.hslLightness < .5 }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 10 / 255, 45 / 255, .14) }
    MouseArea { anchors.fill: parent; onClicked: input.forceActiveFocus() }

    component Label: Text {
        color: "white"
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 40 / 255, .25)
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        font { family: "Inter"; pixelSize: 14 }
    }

    // Vonalas ikon, 24×24 nézet.
    component Glyph: Canvas {
        property string path
        width: 17
        height: 17
        onPaint: {
            const c = getContext("2d")
            c.reset()
            c.scale(width / 24, height / 24)
            c.strokeStyle = "white"
            c.lineWidth = 1.75
            c.lineCap = "round"
            c.lineJoin = "round"
            c.path = path
            c.stroke()
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * .08

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.locale.toString(root.now, "MMMM d., dddd")
            font { pixelSize: 18; weight: Font.DemiBold }
        }
        Label {
            readonly property real size: Math.max(72, Math.min(148, root.width * .14))
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.locale.toString(root.now, "HH:mm")
            opacity: .93
            font { pixelSize: size; weight: Font.Bold; letterSpacing: -.045 * size }
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * .58
        spacing: 10

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 68
            height: 68
            radius: 34
            color: "#1677ff"

            Label {
                anchors.centerIn: parent
                text: kscreenlocker_userName.charAt(0).toUpperCase()
                font { pixelSize: 25; weight: Font.DemiBold }
            }
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: kscreenlocker_userName
            font.weight: Font.Bold
        }

        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 250
            height: 38
            radius: 19
            color: Qt.rgba(1, 1, 1, .2)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, input.activeFocus ? .7 : .4)
            transform: Translate { id: offset }

            TextInput {
                id: input
                anchors { left: parent.left; right: go.left; leftMargin: 16; rightMargin: 6 }
                anchors.verticalCenter: parent.verticalCenter
                focus: true
                clip: true
                readOnly: root.noPassword || root.pending !== ""
                echoMode: TextInput.Password
                passwordCharacter: "•"
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                color: "white"
                font { family: "Inter"; pixelSize: 14 }
                onAccepted: root.submit()
                Keys.onEscapePressed: text = ""

                Label {
                    visible: !input.text
                    text: root.noPassword ? "Nyomj Entert a belépéshez" : "Jelszó"
                    opacity: .8
                }
            }

            Rectangle {
                id: go
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                width: 30
                height: 30
                radius: 15
                color: Qt.rgba(1, 1, 1, goArea.containsMouse ? .4 : .25)

                Glyph { anchors.centerIn: parent; path: "M9.5 6l6 6-6 6" }
                MouseArea { id: goArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.submit() }
            }

            SequentialAnimation {
                id: shake
                NumberAnimation { target: offset; property: "x"; to: -9; duration: 80 }
                NumberAnimation { target: offset; property: "x"; to: 9; duration: 80 }
                NumberAnimation { target: offset; property: "x"; to: -9; duration: 80 }
                NumberAnimation { target: offset; property: "x"; to: 9; duration: 80 }
                NumberAnimation { target: offset; property: "x"; to: 0; duration: 80 }
            }
        }

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(360, root.width - 32)
            height: 34
            wrapMode: Text.WordWrap
            text: root.message || (capsLock.locked ? "A Caps Lock be van kapcsolva." : "")
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * .06
        visible: session.canSuspend
        width: 42
        height: 42
        radius: 21
        color: Qt.rgba(1, 1, 1, sleepArea.containsMouse ? .32 : .18)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, .25)

        Glyph { anchors.centerIn: parent; path: "M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z" }
        MouseArea {
            id: sleepArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: { input.text = ""; session.suspend() }
        }
    }
}
