import QtCore
import QtQuick
import org.kde.plasma.private.keyboardindicator as Keyboard
import org.kde.plasma.private.sessions
import org.kde.ki18n

// Lock screen (#lock in the design). Loaded by KWin's kscreenlocker_greet process, so there is
// no Quickshell here. Provided from outside: authenticator, kscreenlocker_userName, _userImage.
// The shared elements (theme/common/) and the background (shell/Backdrop.qml, Blob.qml) are
// placed next to it at install time (session/install-lock.sh).
Item {
    id: root

    // kscreenlocker looks for these on the root element.
    property bool viewVisible: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()

    property string message
    property string pending          // password submitted while waiting for PAM
    property int failures: 0
    property bool noPassword: false  // can be unlocked without a password
    property string wallpaper: "aevum"
    property color accent: "#1677ff"

    implicitWidth: 800
    implicitHeight: 600
    KI18nContext { id: tr; translationDomain: "aevum" }

    function submit() {
        if (noPassword) {
            Qt.quit()
        } else if (!input.text) {
            message = tr.i18n("Enter your password.")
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
        accent = chosenAccent()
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
            if (kind !== 0)  // fingerprint, card: not the typed password
                return
            root.failures++
            // Arch's default (pam_faillock): 10 minutes after 3 failures.
            root.message = root.failures < 3 ? tr.i18n("Wrong password.")
                : tr.i18n("Wrong password. After many failed attempts even the right one is refused for 10 minutes.")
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

    // The background follows the KDE color scheme, like the shell (Theme.qml).
    SystemPalette { id: palette }
    // Wallpaper chosen in Aevum Settings (written by shell/Config.qml). Read only.
    Settings {
        id: look
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/aevum/wallpaper.conf"
    }
    // Clock format chosen in Aevum Settings.
    Settings {
        id: clockStore
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/aevum/clock.conf"
    }
    // Accent color chosen in Aevum Settings.
    Settings {
        id: accentStore
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/aevum/accent.conf"
    }
    function chosenAccent() {
        const value = String(accentStore.value("accent", ""))
        return /^#[0-9a-f]{6}$/i.test(value) ? value : "#1677ff"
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
    // Keeps the text readable even over a custom, even white, picture.
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 10 / 255, 45 / 255, backdrop.custom ? .35 : .14) }
    MouseArea { anchors.fill: parent; onClicked: input.focusInput() }

    ScreenClock {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * .08
        screenWidth: root.width
        twelve: String(clockStore.value("hour12", "")) === "true"
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * .58
        spacing: 10

        Avatar {
            anchors.horizontalCenter: parent.horizontalCenter
            name: kscreenlocker_userName
            picture: !kscreenlocker_userImage ? "" : String(kscreenlocker_userImage).startsWith("/")
                ? "file://" + kscreenlocker_userImage : kscreenlocker_userImage
            color: root.accent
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
            placeholder: root.noPassword ? tr.i18n("Press Enter to log in") : tr.i18n("Password")
            onAccepted: root.submit()
        }

        ScreenText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(360, root.width - 32)
            height: 34
            wrapMode: Text.WordWrap
            text: root.message || (capsLock.locked ? tr.i18n("Caps Lock is on.") : "")
        }
    }

    Loader {
        anchors { top: parent.top; right: parent.right; margins: 16 }
        source: "LayoutPill.qml"
        // Typing goes on in the password field.
        onLoaded: item.switched.connect(input.focusInput)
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
