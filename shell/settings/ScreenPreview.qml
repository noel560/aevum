import QtQuick
import ".."
import "../lockcommon" as Common
import "../lockcommon/look.js" as Look

// The lock or login screen in small: drawn at the size of the real screen from the same parts
// (lockcommon/, Backdrop.qml) and scaled down, so it looks as it will. Nothing in it can be used.
Item {
    id: root
    property bool login: false
    // As returned by look.js; the login screen shows the default if it is not to follow.
    readonly property var look: login && !Config.lockLook.login ? Look.DEFAULTS : Config.lockLook
    readonly property bool limited: clock.limited
    property size screen: Qt.size(Screen.width || 1280, Screen.height || 800)

    height: Math.round(width * screen.height / screen.width)
    clip: true

    Item {
        width: root.screen.width
        height: root.screen.height
        scale: root.width / width
        transformOrigin: Item.TopLeft
        enabled: false

        Backdrop {
            id: backdrop
            anchors.fill: parent
            dark: Theme.dark
            wallpaper: Config.wallpaper
        }
        Common.ScreenShade {
            id: shade
            anchors.fill: parent
            source: backdrop
            blur: root.look.blur
            veil: backdrop.custom || (backdrop.builtinPicture && !backdrop.dark) ? .35 : .14
            limit: backdrop.custom
        }
        // Only the login screen has glass so far.
        Common.GlassGround {
            id: glassGround
            anchors.fill: parent
            visible: root.login
            source: shade
        }
        Common.LockClock {
            id: clock
            anchors.fill: parent
            look: root.look
            wallColor: String((Config.wallpaperColors && Config.wallpaperColors[0]) || Config.accent)
            twelve: !root.login && Config.hour12
            reserved: column.y
        }
        Column {
            id: column
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * (root.login ? .54 : .58)
            spacing: 10

            Common.Avatar {
                anchors.horizontalCenter: parent.horizontalCenter
                name: Account.name
                picture: Account.pictureSource
                color: Config.accent
            }
            Common.ScreenText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Account.name
                font.weight: Font.Bold
            }
            Common.PasswordField {
                anchors.horizontalCenter: parent.horizontalCenter
                ground: root.login ? glassGround : null
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: parent.height * .06
            spacing: 10

            Repeater {
                // Moon; restart and power only at login.
                model: ["M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401"]
                    .concat(root.login ? ["M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8M21 3v5h-5",
                                          "M12 2v10M18.4 6.6a9 9 0 1 1-12.77.04"] : [])
                Common.CircleButton {
                    required property string modelData
                    path: modelData
                    ground: root.login ? glassGround : null
                }
            }
        }
    }
}
