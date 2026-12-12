import QtQuick
import org.kde.ki18n

// Password field with a submit button (.pw in the design); can be shaken on error.
Rectangle {
    id: root
    property alias text: input.text
    property alias readOnly: input.readOnly
    property string placeholder: tr.i18n("Password")
    signal accepted()
    KI18nContext { id: tr; translationDomain: "aevum" }

    function focusInput() { input.forceActiveFocus() }
    function shake() { animation.restart() }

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
        activeFocusOnTab: true
        clip: true
        echoMode: TextInput.Password
        passwordCharacter: "•"
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
        color: "white"
        font { family: "Inter"; pixelSize: 14 }
        onAccepted: root.accepted()
        Keys.onEscapePressed: text = ""

        ScreenText {
            visible: !input.text
            text: root.placeholder
            opacity: .8
        }
    }

    Rectangle {
        id: go
        anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
        width: 30
        height: 30
        radius: 15
        color: Qt.rgba(1, 1, 1, area.containsMouse ? .4 : .25)

        Glyph { anchors.centerIn: parent; path: "M9.5 6l6 6-6 6" }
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
