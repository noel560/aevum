import QtCore
import QtQuick
import org.kde.ki18n
import "look.js" as Look

// Login screen (#lock.login in the design), SDDM theme. Provided from outside: sddm, userModel,
// sessionModel, keyboard, config, primaryScreen. The shared elements (theme/common/) and the
// background (shell/Backdrop.qml, Blob.qml) are placed next to it at install time (session/install-login.sh).
Item {
    id: root

    // Preview (sddm-greeter-qt6 --test-mode): there is no one to log in with, nothing runs.
    readonly property bool preview: Qt.application.arguments.indexOf("--test-mode") >= 0

    property int userIndex: 0
    property int sessionIndex: 0
    property int revision: 0         // the items of the Instantiators are ready
    property string message
    property bool busy: false
    property int failures: 0
    property bool leaving: false     // the login screen has done its work, its window may close

    readonly property var user: revision >= 0 && users.count > userIndex ? users.objectAt(userIndex) : null
    readonly property var session: revision >= 0 && sessions.count > sessionIndex ? sessions.objectAt(sessionIndex) : null
    readonly property string userName: user ? user.realName || user.name : ""

    width: 1280
    height: 800

    KI18nContext { id: tr; translationDomain: "aevum" }

    function submit() {
        if (busy || !user)
            return
        if (!password.text && user.needsPassword) {
            message = tr.i18n("Enter your password.")
            password.shake()
        } else if (preview) {
            message = tr.i18n("Preview: there is no real login here.")
            password.shake()
        } else {
            message = ""
            busy = true
            timeout.restart()
            sddm.login(user.name, password.text, sessionIndex)
        }
    }

    function selectUser(step) {
        userIndex = (userIndex + step + users.count) % users.count
        password.text = ""
        message = ""
        failures = 0
        password.focusInput()
    }

    Component.onCompleted: {
        wallpaper = chosenWallpaper()
        screenLook = chosenLook()
        screenSets = String(screenStore.value("screens", "")).split(";").filter(s => s).map(s => s.split(" "))
        userIndex = Math.max(0, userModel.lastIndex)
        sessionIndex = Math.max(0, sessionModel.lastIndex)
        password.focusInput()
    }

    Instantiator {
        id: users
        model: userModel
        delegate: QtObject {
            required property string name
            required property string realName
            required property bool needsPassword
            required property string icon
        }
        onObjectAdded: root.revision++
    }
    Instantiator {
        id: sessions
        model: sessionModel
        delegate: QtObject {
            required property string name
        }
        onObjectAdded: root.revision++
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            timeout.stop()
            root.busy = false
            root.failures++
            // Arch's default (pam_faillock): 10 minutes after 3 failures.
            root.message = root.failures < 3 ? tr.i18n("Wrong password.")
                : tr.i18n("Wrong password. After many failed attempts even the right one is refused for 10 minutes.")
            password.text = ""
            password.shake()
        }
        function onLoginSucceeded() {
            timeout.stop()
            root.leave()
        }
        function onSocketDisconnected() {
            root.leave()
        }
        function onInformationMessage(message) {
            root.message = message
        }
    }

    // KWin closes our window when its screen goes: on switching to a console (Ctrl+Alt+F3), or when the only
    // monitor is turned off. With the last window the login screen would quit, SDDM would not start another
    // one, and the screen would stay black. The window is taken away by SDDM when it gets one for the new screen.
    // SDDM closes the windows before its signals get here, so leave() closes them once more.
    Connections {
        target: root.preview ? null : root.Window.window
        function onClosing(close) {
            close.accepted = root.leaving
        }
    }

    function leave() {
        leaving = true
        root.Window.window?.close()
    }

    // If no answer comes to the login, the field must not stay disabled.
    Timer {
        id: timeout
        interval: 15000
        onTriggered: {
            root.busy = false
            root.message = tr.i18n("Login did not start. Try again.")
        }
    }

    // The wallpaper chosen in Aevum: the login screen cannot see the user's home folder, so
    // the shell leaves a copy in wallpaperDir (tools/login-wallpaper). Without one, the default.
    readonly property string wallpaperDir: String(config.wallpaperDir || "/var/lib/aevum/login")
    Settings {
        id: chosen
        location: "file://" + root.wallpaperDir + "/wallpaper.conf"
    }
    // Read once everything is set up (still before the first frame): in a binding Settings
    // was read before its location was set, and gave the default.
    property string wallpaper: "spiral"
    function chosenWallpaper() {
        const name = String(chosen.value("wallpaper", "spiral"))
        return name === "picture" ? wallpaperDir + "/picture.png" : name
    }

    // Clock and background as set in Aevum Settings, if it is to look the same here
    // (tools/login-wallpaper). The color from the wallpaper arrives already mixed.
    Settings {
        id: lookStore
        location: "file://" + root.wallpaperDir + "/lock.conf"
    }
    property var screenLook: Look.DEFAULTS
    function chosenLook() {
        const values = {}
        for (const key in Look.DEFAULTS)
            values[key] = lookStore.value(key, "")
        return Look.sanitize(values)
    }

    // The screens in the order set in Aevum, the primary one first (tools/login-wallpaper, "screens"): Qt
    // takes the one KWin names first for the primary one. A list for every set of screens; without one
    // that fits (on Xorg they can have other names) it is SDDM's.
    Settings {
        id: screenStore
        location: "file://" + root.wallpaperDir + "/screens.conf"
    }
    property var screenSets: []
    readonly property bool main: {
        const names = Qt.application.screens.map(s => s.name)
        const fits = screenSets.find(set => set.length === names.length && set.every(n => names.includes(n)))
        return fits ? Screen.name === fits[0] : typeof primaryScreen === "undefined" || primaryScreen
    }
    // SDDM gives the keys to the window of its own primary screen. Each window asks for them a few
    // times: the others may still be opening. Not in the preview, that is on the desktop.
    Timer {
        property int left: 15
        interval: 200
        repeat: true
        running: root.main && !root.preview && !root.Window.active && left > 0
        onTriggered: {
            left--
            root.Window.window.requestActivate()
            password.focusInput()
        }
    }

    // Loaded before the first frame, so the default does not show first.
    Backdrop {
        id: backdrop
        anchors.fill: parent
        dark: String(config.dark) === "true"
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
        visible: root.main
        source: shade
    }
    MouseArea {
        anchors.fill: parent
        onClicked: { sessionMenu.visible = false; password.focusInput() }
    }

    // With several screens the background shows on all, the controls only on the primary one.
    Item {
        anchors.fill: parent
        visible: root.main

        LockClock {
            anchors.fill: parent
            look: root.screenLook
            reserved: column.y
        }

        Column {
            id: column
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * .54
            spacing: 10

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 18

                CircleButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: users.count > 1
                    ground: glassGround
                    width: 32
                    height: 32
                    path: "M15 18l-6-6 6-6"
                    onClicked: root.selectUser(-1)
                }
                Avatar {
                    name: root.userName
                    // Without a picture of their own SDDM gives its general one: the initial is nicer.
                    picture: root.user && !/\/faces\/[^/]*\.face\.icon$/.test(root.user.icon) ? root.user.icon : ""
                }
                CircleButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: users.count > 1
                    ground: glassGround
                    width: 32
                    height: 32
                    path: "M9 18l6-6-6-6"
                    onClicked: root.selectUser(1)
                }
            }

            ScreenText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.userName
                font.weight: Font.Bold
            }

            PasswordField {
                id: password
                ground: glassGround
                anchors.horizontalCenter: parent.horizontalCenter
                readOnly: root.busy
                placeholder: root.user && !root.user.needsPassword ? tr.i18n("Press Enter to log in") : tr.i18n("Password")
                onAccepted: root.submit()
            }

            ScreenText {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(360, root.width - 32)
                height: 34
                wrapMode: Text.WordWrap
                text: root.message || (keyboard.capsLock || password.capsLock ? tr.i18n("Caps Lock is on.") : "")
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(parent.height * .06)  // whole pixels: 64.8 at 1080 blurred the icons
            spacing: 10

            CircleButton {
                ground: glassGround
                visible: root.preview || sddm.canSuspend
                path: "M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401"
                onClicked: { password.text = ""; if (!root.preview) sddm.suspend() }
            }
            CircleButton {
                ground: glassGround
                visible: root.preview || sddm.canReboot
                path: "M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8M21 3v5h-5"
                onClicked: if (!root.preview) sddm.reboot()
            }
            CircleButton {
                ground: glassGround
                visible: root.preview || sddm.canPowerOff
                path: "M12 2v10M18.4 6.6a9 9 0 1 1-12.77.04"
                onClicked: if (!root.preview) sddm.powerOff()
            }
        }

        // Top right corner: keyboard layout and session.
        Row {
            id: corner
            anchors { top: parent.top; right: parent.right; margins: 16 }
            spacing: 10

            Pill {
                readonly property var layouts: keyboard.layouts
                readonly property var layout: layouts && layouts.length > keyboard.currentLayout
                    ? layouts[keyboard.currentLayout] : null
                ground: glassGround
                visible: layout !== null
                text: layout ? layout.shortName.toUpperCase() : ""
                onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % layouts.length
            }
            // On Wayland SDDM knows no layouts, KWin does. The pill of the lock screen, a Loader for the
            // same reason as there.
            Loader {
                active: Qt.platform.pluginName.startsWith("wayland") && !root.preview
                source: active ? "LayoutPill.qml" : ""
                visible: (item?.list.length ?? 0) > 0
                onLoaded: {
                    item.least = 1
                    item.ground = glassGround
                    item.switched.connect(password.focusInput)
                }
            }
            Pill {
                ground: glassGround
                visible: sessions.count > 1
                text: root.session ? root.session.name : ""
                arrow: true
                onClicked: sessionMenu.visible = !sessionMenu.visible
            }
        }

        Rectangle {
            id: sessionMenu
            visible: false
            anchors { top: corner.bottom; topMargin: 8; right: corner.right }
            width: 220
            height: list.height + 12
            radius: 18
            color: menuGlass.ready ? "transparent" : Qt.rgba(1, 1, 1, .2)
            border.width: menuGlass.ready ? 0 : 1
            border.color: Qt.rgba(1, 1, 1, .3)

            ScreenGlass {
                id: menuGlass
                ground: glassGround
                radius: sessionMenu.radius
            }

            Column {
                id: list
                x: 6
                y: 6
                width: parent.width - 12

                Repeater {
                    model: sessionModel
                    delegate: Rectangle {
                        id: entry
                        required property int index
                        required property string name

                        function choose() {
                            root.sessionIndex = index
                            sessionMenu.visible = false
                            password.focusInput()
                        }

                        width: list.width
                        height: 34
                        radius: 12
                        color: Qt.rgba(1, 1, 1, area.containsMouse || activeFocus ? (menuGlass.ready ? .1 : .25) : 0)
                        activeFocusOnTab: true
                        Keys.onReturnPressed: choose()
                        Keys.onEnterPressed: choose()
                        Keys.onSpacePressed: choose()
                        Keys.onEscapePressed: { sessionMenu.visible = false; password.focusInput() }

                        ScreenText {
                            anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                            text: entry.name
                        }
                        Glyph {
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            visible: entry.index === root.sessionIndex
                            path: "M20 6 9 17l-5-5"
                        }
                        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: entry.choose() }
                    }
                }
            }
        }
    }
}
