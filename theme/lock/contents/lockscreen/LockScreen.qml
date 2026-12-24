import QtCore
import QtQuick
import org.kde.plasma.private.keyboardindicator as Keyboard
import org.kde.plasma.private.sessions
import org.kde.ki18n
import "look.js" as Look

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
    // Password submitted while PAM was not asking for one (failure delay, worker restarting).
    // It goes out at the next prompt. Never wait on inPasswordDelayChanged: kscreenlocker's
    // Authenticators object declares it but never emits it (checked in 6.8), and a password
    // kept for it stayed forever, leaving the field read-only.
    property string pending
    property bool asked: false       // PAM is waiting for an answer
    property int waited: 0           // seconds the pending password has waited
    property int failures: 0
    property bool noPassword: false  // can be unlocked without a password
    property string wallpaper: "spiral"
    property color accent: "#1677ff"
    // Clock and background as set in Aevum Settings (look.js).
    property var screenLook: Look.DEFAULTS
    property string wallColor

    implicitWidth: 800
    implicitHeight: 600
    KI18nContext { id: tr; translationDomain: "aevum" }

    function submit() {
        if (noPassword) {
            Qt.quit()
        } else if (!input.text) {
            message = tr.i18n("Enter your password.")
            input.shake()
        } else if (!pending) {
            message = ""
            pending = input.text
            waited = 0
            send()
        }
    }

    // Answers PAM if it is asking; otherwise makes sure an attempt is running, so it will ask.
    function send() {
        if (!pending)
            return
        if (!asked) {
            authenticator.startAuthenticating()
            return
        }
        const text = pending
        asked = false
        pending = ""
        // Emptied once sent: what is typed during the check is a new attempt, not an addition.
        input.text = ""
        authenticator.respond(text)
    }

    // A prompt with an empty text is not counted: the authenticator also announces its
    // (empty) prompts when it is set up, before PAM has asked anything. The answer waits for
    // the event loop: the prompt is announced before kscreenlocker stores the question, and
    // an answer given right away is dropped ("no pending prompt was found").
    function prompted(text) {
        if (!text)
            return
        asked = true
        Qt.callLater(send)
    }

    onClearPassword: { pending = ""; input.text = "" }
    Component.onCompleted: {
        wallpaper = chosenWallpaper()
        accent = chosenAccent()
        screenLook = chosenLook()
        wallColor = String(accentStore.value("wallpaperColors", "")).split(" ")[0] || String(accent)
        authenticator.startAuthenticating()
        input.focusInput()
    }

    Connections {
        target: authenticator
        function onSucceeded() {
            root.pending = ""
            root.asked = false
            authenticator.stopAuthenticating()
            if (authenticator.hadPrompt)
                Qt.quit()
            else
                root.noPassword = true
        }
        function onFailed(kind) {
            if (kind !== 0)  // fingerprint, card: not the typed password
                return
            root.asked = false
            root.failures++
            // Arch's default (pam_faillock): 10 minutes after 3 failures.
            root.message = root.failures < 3 ? tr.i18n("Wrong password.")
                : tr.i18n("Wrong password. After many failed attempts even the right one is refused for 10 minutes.")
            input.shake()
            // The field was emptied when the password went out: anything in it now (even a
            // waiting password) was typed during the check and is the next attempt.
            authenticator.startAuthenticating()
        }
        function onPromptForSecretChanged() { root.prompted(authenticator.promptForSecret) }
        function onPromptChanged() { root.prompted(authenticator.prompt) }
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
            if (authenticator.unlocked)
                return
            authenticator.startAuthenticating()
            if (!root.pending)
                return
            root.send()
            // Safety net: if PAM does not ask within a while (after the failure delay),
            // give the field back rather than keep it read-only.
            if (!authenticator.inPasswordDelay && ++root.waited >= 15) {
                root.pending = ""
                root.message = tr.i18n("The password could not be checked. Try again.")
            }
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
    Settings {
        id: lockStore
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/aevum/lock.conf"
    }
    function chosenLook() {
        const values = {}
        for (const key in Look.DEFAULTS)
            values[key] = lockStore.value(key, "")
        return Look.sanitize(values)
    }
    function chosenAccent() {
        const value = String(accentStore.value("accent", ""))
        return /^#[0-9a-f]{6}$/i.test(value) ? value : "#1677ff"
    }
    function chosenWallpaper() {
        try {
            return decodeURIComponent(look.value("wallpaper", "spiral"))
        } catch (e) {
            return "spiral"
        }
    }
    // Loaded before the first frame: in the background the default gradient showed first and
    // the picture only replaced it a moment later.
    Backdrop {
        id: backdrop
        anchors.fill: parent
        dark: palette.window.hslLightness < .5
        wallpaper: root.wallpaper
        asynchronous: false
        pictureSize: Qt.size(Screen.width, Screen.height)
    }
    // Keeps the text readable even over a custom, even white, picture.
    ScreenShade {
        id: shade
        anchors.fill: parent
        source: backdrop
        blur: root.screenLook.blur
        veil: backdrop.custom || (backdrop.builtinPicture && !backdrop.dark) ? .35 : .14
        limit: backdrop.custom
    }
    // What the glass of the controls is made of.
    GlassGround {
        id: glassGround
        anchors.fill: parent
        source: shade
    }
    MouseArea { anchors.fill: parent; onClicked: input.focusInput() }

    LockClock {
        anchors.fill: parent
        look: root.screenLook
        wallColor: root.wallColor
        reserved: column.y
        twelve: String(clockStore.value("hour12", "")) === "true"
    }

    Column {
        id: column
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
            ground: glassGround
            anchors.horizontalCenter: parent.horizontalCenter
            readOnly: root.noPassword || root.pending !== ""
            placeholder: root.noPassword ? tr.i18n("Press Enter to log in") : tr.i18n("Password")
            onAccepted: root.submit()
            // Esc empties the field, and cancels a password still waiting to go out.
            onTextChanged: if (!text) root.pending = ""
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
        onLoaded: {
            item.ground = glassGround
            item.switched.connect(input.focusInput)
        }
    }

    CircleButton {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * .06
        ground: glassGround
        visible: session.canSuspend
        path: "M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401"
        onClicked: { input.text = ""; session.suspend() }
    }
}
