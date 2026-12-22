import QtQuick
import ".."

// The tabs of Terminal under the header of a narrow window (otherwise TermSide.qml). A click
// shows the tab, its × or the middle button closes it, + opens a new one.
Item {
    id: root

    required property var win
    readonly property var tabs: win.tabs
    readonly property int gap: 4
    readonly property real tabWidth: Math.min(220, (width - add.width - gap * tabs.length) / Math.max(1, tabs.length))

    clip: true

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.gap

        Repeater {
            model: root.tabs

            Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool selected: root.win.current === modelData

                width: root.tabWidth
                height: 30
                radius: 11
                color: selected ? Theme.press : mouse.containsMouse ? Theme.hover : "transparent"
                border.width: selected ? 1 : 0
                border.color: Theme.line
                Accessible.role: Accessible.PageTab
                Accessible.name: label.text
                Accessible.selected: selected

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: event => {
                        if (event.button === Qt.MiddleButton)
                            root.win.closeTab(tab.modelData)
                        else
                            root.win.showTab(tab.index)
                    }
                }

                TermMark {
                    id: mark
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    view: tab.modelData
                    idle: Icons.terminal
                }
                Text {
                    id: label
                    anchors { left: mark.right; leftMargin: 7; right: close.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideMiddle
                    text: tab.modelData.running ? tab.modelData.label + " · " + tab.modelData.running : tab.modelData.label
                    textFormat: Text.PlainText
                    color: tab.selected ? Theme.txt : Theme.sub
                    font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
                }
                Rectangle {
                    id: close
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 20
                    height: 20
                    radius: 6
                    opacity: closeMouse.containsMouse ? 1 : tab.selected || mouse.containsMouse ? .7 : 0
                    color: closeMouse.containsMouse ? Theme.line : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: Tr.i18n("Close tab (Ctrl+Shift+W)")

                    Icon { anchors.centerIn: parent; width: 13; height: 13; path: Icons.x }
                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.win.closeTab(tab.modelData)
                    }
                }
            }
        }

        Rectangle {
            id: add
            width: 30
            height: 30
            radius: 11
            color: addMouse.containsMouse ? Theme.hover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: Tr.i18n("New tab (Ctrl+Shift+T)")

            Icon { anchors.centerIn: parent; path: Icons.plus }
            MouseArea {
                id: addMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.win.newTab()
            }
        }
    }
}
