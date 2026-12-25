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

    // The controls are on the primary screen only; the others show the picture and the clock. Their
    // field is there too, unseen: it still gets the keys if the compositor gives them to that screen, and
    // what is typed is one text on all of them (LockState.qml).
    readonly property string screenName: Screen.name
    readonly property bool main: LockState.mainScreen === screenName
    property string wallpaper: "spiral"
    property color accent: "#1677ff"
    // Clock and background as set in Aevum Settings (look.js).
    property var screenLook: Look.DEFAULTS
    property string wallColor

    implicitWidth: 800
    implicitHeight: 600
    KI18nContext { id: tr; translationDomain: "aevum" }

    onClearPassword: LockState.text = ""
    Component.onCompleted: {
        wallpaper = chosenWallpaper()
        accent = chosenAccent()
        screenLook = chosenLook()
        wallColor = String(accentStore.value("wallpaperColors", "")).split(" ")[0] || String(accent)
        LockState.add(root)
        input.focusInput()
    }
    Component.onDestruction: LockState.remove(root)

    Connections {
        target: LockState
        function onTextChanged() { input.text = LockState.text }
        function onRefused() { input.shake() }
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
        // Not "visible": a hidden field gets no keys.
        opacity: root.main ? 1 : 0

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
            readOnly: LockState.noPassword || LockState.pending !== ""
            placeholder: LockState.noPassword ? tr.i18n("Press Enter to log in") : tr.i18n("Password")
            text: LockState.text
            onAccepted: LockState.submit()
            onTextChanged: LockState.text = text
        }

        ScreenText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(360, root.width - 32)
            height: 34
            wrapMode: Text.WordWrap
            text: LockState.message || (capsLock.locked ? tr.i18n("Caps Lock is on.") : "")
        }
    }

    Loader {
        anchors { top: parent.top; right: parent.right; margins: 16 }
        source: "LayoutPill.qml"
        visible: root.main
        // Typing goes on in the password field.
        onLoaded: {
            item.ground = glassGround
            item.switched.connect(input.focusInput)
        }
    }

    CircleButton {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round(parent.height * .06)  // whole pixels: 64.8 at 1080 blurred the icons
        ground: glassGround
        visible: root.main && session.canSuspend
        path: "M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401"
        onClicked: { LockState.text = ""; session.suspend() }
    }

    // The unseen controls of the other screens cannot be clicked.
    MouseArea { anchors.fill: parent; visible: !root.main; onClicked: input.focusInput() }
}
