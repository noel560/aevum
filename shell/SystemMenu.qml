import QtQuick
import Quickshell
import Quickshell.Wayland

// A logóra kattintva nyíló menü (#sys a tervben). Az egész képernyőt lefedi átlátszóan,
// így a menün kívüli kattintás és az Esc bezárja.
PanelWindow {
    id: root
    property bool open: false
    signal closeRequested()

    visible: open || panel.opacity > 0
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "aevum-menu"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: open ? menuBlur : null
    // Nem item: panel, mert az a scale és a Translate animációt nem követi: a nyitáskori
    // kisebb, feljebb csúszott téglalap maradna elmosva a panel mögött.
    Region {
        id: menuBlur
        x: Math.round(panel.x)
        y: Math.round(panel.y + slide.y)
        width: Math.round(panel.width * panel.scale)
        height: Math.round(panel.height * panel.scale)
        radius: Math.round(panel.radius * panel.scale)
    }

    function run(cmd) {
        Quickshell.execDetached(cmd)
        root.closeRequested()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }

    Item {
        anchors.fill: parent
        focus: root.open
        Keys.onEscapePressed: root.closeRequested()
    }

    Rectangle {
        id: panel
        x: Theme.barSide
        y: 48
        width: 220
        height: col.implicitHeight + 12
        radius: 16
        color: Theme.glass
        border.width: 1
        border.color: Qt.alpha(Theme.rim, Theme.dark ? .35 : .7)
        transformOrigin: Item.TopLeft

        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : .94
        transform: Translate { id: slide; y: root.open ? 0 : -6; Behavior on y { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } } }
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 350; easing.type: Easing.OutBack } }

        // A panelre kattintás ne zárja be a menüt.
        MouseArea { anchors.fill: parent }

        Column {
            id: col
            x: 6
            y: 6
            width: parent.width - 12

            MenuItem { label: "Terminál"; icon: "M5 7l5 5-5 5M12.5 17.5H19"; onClicked: root.run(["konsole"]) }
            Rectangle { x: 8; width: parent.width - 16; height: 11; color: "transparent"
                Rectangle { anchors.centerIn: parent; width: parent.width; height: 1; color: Theme.line } }
            MenuItem { label: "Zárolás"; icon: "M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 17.5v-4A2.5 2.5 0 0 1 7.5 11zM8 11V8a4 4 0 0 1 8 0v3"
                       onClicked: root.run(["qdbus6", "org.freedesktop.ScreenSaver", "/ScreenSaver", "Lock"]) }
            MenuItem { label: "Kijelentkezés"; icon: "M14 4.5h3.5a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H14M10 8l-4 4 4 4M6 12h10"
                       onClicked: root.run(["aevum-session", "--logout"]) }
            MenuItem { label: "Újraindítás"; icon: "M19 8a8 8 0 1 0 1 6M20 4v5h-5"; onClicked: root.run(["systemctl", "reboot"]) }
            MenuItem { label: "Leállítás"; icon: "M12 3v8M7 6.5a8 8 0 1 0 10 0"; onClicked: root.run(["systemctl", "poweroff"]) }
        }
    }

    component MenuItem: Rectangle {
        id: item
        property string label
        property string icon
        signal clicked()
        width: parent.width
        height: 33
        radius: 10
        color: ma.containsMouse ? Theme.accent : "transparent"

        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: 10
            spacing: 10
            Icon { path: item.icon; color: ma.containsMouse ? "white" : Theme.txt; anchors.verticalCenter: parent.verticalCenter }
            Text {
                text: item.label
                color: ma.containsMouse ? "white" : Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize }
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: item.clicked() }
    }
}
