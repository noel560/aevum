import QtQuick
import ".."

// .tabs in the design: shown from the second tab on. A click shows the tab, its × or the middle
// button closes it, + opens a new one at the folder shown. Files dropped on a tab go into its
// folder; held there for a moment, the tab comes to the front.
Item {
    id: root

    required property var win
    readonly property var tabs: win.tabs
    readonly property int gap: 4
    readonly property real tabWidth: Math.min(200, (width - add.width - gap * tabs.length) / Math.max(1, tabs.length))

    implicitHeight: 30
    clip: true

    Row {
        id: row
        spacing: root.gap

        Repeater {
            model: root.tabs

            Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool selected: root.win.visited === modelData
                readonly property string target: modelData.current

                width: root.tabWidth
                height: 30
                radius: 11
                color: dropHere.hot ? Qt.alpha(Theme.accent, .22) : selected ? Theme.fill2
                    : mouse.containsMouse ? Theme.hover : "transparent"
                border.width: selected || dropHere.hot ? 1 : 0
                border.color: dropHere.hot ? Theme.accent : Theme.line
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
                            root.win.closeTab(tab.index)
                        else
                            root.win.showTab(tab.index)
                    }
                }
                // Into the tab's folder; held over it, the tab is shown.
                DropTarget {
                    id: dropHere
                    anchors.fill: parent
                    win: root.win
                    dest: tab.target
                    springs: !tab.selected
                    opensFolder: false
                    onSprung: root.win.showTab(tab.index)
                }

                Icon {
                    id: icon
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 15
                    height: 15
                    color: tab.selected ? Theme.txt : Theme.sub
                    path: tab.target === root.win.trash ? root.win.icons.trash : root.win.icons.folder
                }
                Text {
                    id: label
                    anchors { left: icon.right; leftMargin: 8; right: close.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    text: tab.selected ? root.win.folderName : root.win.folderLabel(tab.target)
                    textFormat: Text.PlainText
                    color: tab.selected ? Theme.txt : Theme.sub
                    font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
                }
                // .x: seen on the selected tab and under the mouse.
                Rectangle {
                    id: close
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 20
                    height: 20
                    radius: 6
                    opacity: closeMouse.containsMouse ? 1 : tab.selected || mouse.containsMouse ? .7 : 0
                    color: closeMouse.containsMouse ? Theme.line : "transparent"
                    Accessible.role: Accessible.Button
                    Accessible.name: Tr.i18n("Close tab (Ctrl+W)")

                    Icon { anchors.centerIn: parent; width: 13; height: 13; path: "M6 6l12 12M18 6L6 18" }
                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.win.closeTab(tab.index)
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
            Accessible.name: Tr.i18n("New tab (Ctrl+T)")

            Icon { anchors.centerIn: parent; path: root.win.icons.plus }
            MouseArea {
                id: addMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.win.newTab(root.win.path)
            }
        }
    }
}
