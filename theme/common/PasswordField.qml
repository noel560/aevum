import QtQuick
import org.kde.ki18n

// Password field with a submit button (.pw in the design); can be shaken on error.
Rectangle {
    id: root
    property alias text: input.text
    property alias readOnly: input.readOnly
    property string placeholder: tr.i18n("Password")
    // Worked out from the letters typed: on Wayland SDDM does not tell it. False until the first letter.
    property bool capsLock: false
    signal accepted()
    // What its glass is made of (GlassGround.qml); without one the plain color stays.
    property Item ground: null
    readonly property bool glass: pane.item?.ready ?? false
    KI18nContext { id: tr; translationDomain: "aevum" }

    function focusInput() { input.forceActiveFocus() }
    function shake() { animation.restart() }

    width: 250
    height: 38
    radius: 19
    color: glass ? "transparent" : Qt.rgba(1, 1, 1, .14)
    border.width: glass ? 0 : 1
    border.color: Qt.rgba(1, 1, 1, input.activeFocus ? .7 : .4)
    transform: Translate { id: offset }

    Loader {
        id: pane
        anchors.fill: parent
        active: !!root.ground
        sourceComponent: ScreenGlass {
            ground: root.ground
            radius: root.radius
            shift: offset.x
            // Faint: a strong even line would hide the light and the bent picture at the glass's edge.
            ring: input.activeFocus ? .22 : .1
            lift: .05
        }
    }

    TextInput {
        id: input
        anchors { left: parent.left; right: go.left; leftMargin: 16; rightMargin: 6 }
        anchors.verticalCenter: parent.verticalCenter
        focus: true
        activeFocusOnTab: true
        clip: true
        echoMode: TextInput.Password
        passwordCharacter: "•"
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        color: "white"
        font { family: "Inter"; pixelSize: 14 }
        onAccepted: root.accepted()
        Keys.onEscapePressed: text = ""
        Keys.onPressed: event => {
            event.accepted = false
            if (event.key === Qt.Key_CapsLock)
                root.capsLock = !root.capsLock
            else if (event.text.length === 1 && event.text.toLowerCase() !== event.text.toUpperCase())
                root.capsLock = (event.text === event.text.toUpperCase()) !== Boolean(event.modifiers & Qt.ShiftModifier)
        }

        ScreenText {
            visible: !input.text
            text: root.placeholder
            opacity: .9
        }
    }

    Rectangle {
        id: go
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        width: 30
        height: 30
        radius: 15
        color: Qt.rgba(1, 1, 1, area.containsMouse ? .4 : .25)

        Glyph { anchors.centerIn: parent; path: "M9 18l6-6-6-6" }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.accepted() }
    }

    SequentialAnimation {
        id: animation
        NumberAnimation { target: offset; property: "x"; to: -9; duration: 80 }
        NumberAnimation { target: offset; property: "x"; to: 9; duration: 80 }
        NumberAnimation { target: offset; property: "x"; to: -9; duration: 80 }
        NumberAnimation { target: offset; property: "x"; to: 9; duration: 80 }
        NumberAnimation { target: offset; property: "x"; to: 0; duration: 80 }
    }
}
