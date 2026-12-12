import QtCore
import QtQuick
import org.kde.plasma.private.keyboardindicator as Keyboard
import org.kde.plasma.private.sessions

// Zárképernyő (#lock a tervben). A KWin kscreenlocker_greet folyamata tölti be, ezért itt
// nincs Quickshell. Kívülről kapja: authenticator, kscreenlocker_userName, _userImage.
// A közös elemek (theme/common/) és a háttér (shell/Backdrop.qml, Blob.qml) telepítéskor
// kerülnek mellé (session/install-lock.sh).
Item {
    id: root

    // Ezeket a kscreenlocker keresi a gyökérelemen.
    property bool viewVisible: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()

    property string message
    property string pending          // PAM-várakozás alatt beküldött jelszó
    property int failures: 0
    property bool noPassword: false  // jelszó nélkül is feloldható
    property string wallpaper: "aevum"

    implicitWidth: 800
    implicitHeight: 600

    function submit() {
        if (noPassword) {
            Qt.quit()
        } else if (!input.text) {
            message = "Írd be a jelszót."
            input.shake()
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
        wallpaper = chosenWallpaper()
        authenticator.startAuthenticating()
        input.focusInput()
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
            input.shake()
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
            if (!authenticator.unlocked)
                authenticator.startAuthenticating()
        }
    }

    Keyboard.KeyState { id: capsLock; key: Qt.Key_CapsLock }
    SessionManagement { id: session }

    // A háttér a KDE színsémát követi, mint a shell (Theme.qml).
    SystemPalette { id: palette }
    // A gépházban választott háttérkép (shell/Config.qml írja). Csak olvassuk.
    Settings {
        id: look
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/aevum/wallpaper.conf"
    }
    function chosenWallpaper() {
        try {
            return decodeURIComponent(look.value("wallpaper", "aevum"))
        } catch (e) {
            return "aevum"
        }
    }
    Backdrop {
        id: backdrop
        anchors.fill: parent
        dark: palette.window.hslLightness < .5
        wallpaper: root.wallpaper
    }
    // Saját, akár fehér képen is olvasható maradjon a szöveg.
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 10 / 255, 45 / 255, backdrop.custom ? .35 : .14) }
    MouseArea { anchors.fill: parent; onClicked: input.focusInput() }

    ScreenClock {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * .08
        screenWidth: root.width
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * .58
        spacing: 10

        Avatar {
            anchors.horizontalCenter: parent.horizontalCenter
            name: kscreenlocker_userName
        }

        ScreenText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: kscreenlocker_userName
            font.weight: Font.Bold
        }

        PasswordField {
            id: input
            anchors.horizontalCenter: parent.horizontalCenter
            readOnly: root.noPassword || root.pending !== ""
            placeholder: root.noPassword ? "Nyomj Entert a belépéshez" : "Jelszó"
            onAccepted: root.submit()
        }

        ScreenText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(360, root.width - 32)
            height: 34
            wrapMode: Text.WordWrap
            text: root.message || (capsLock.locked ? "A Caps Lock be van kapcsolva." : "")
        }
    }

    CircleButton {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * .06
        visible: session.canSuspend
        path: "M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z"
        onClicked: { input.text = ""; session.suspend() }
    }
}
