import QtQuick
import ".."

// The tabs of Terminal in the sidebar, as the places of Files: the folder's name, under it the
// program that runs. A click shows the tab, its × or the middle button closes it.
Flickable {
    id: root

    required property var win

    contentHeight: column.implicitHeight + 20
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
        id: column
        x: 10
        y: 10
        width: root.width - 20
        spacing: 1

        Text {
            topPadding: 4
            bottomPadding: 4
            leftPadding: 9
            text: Tr.i18nc("sidebar section of the terminal", "Tabs")
            color: Theme.sub
            font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
        }

        Repeater {
            model: root.win.tabs

            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool selected: root.win.current === modelData

                width: column.width
                height: modelData.running ? 42 : 34
                radius: 11
                color: selected ? Theme.fill2 : mouse.containsMouse ? Theme.fill : "transparent"
                border.width: selected ? 1 : 0
                border.color: Theme.line
                Accessible.role: Accessible.PageTab
                Accessible.name: name.text
                Accessible.selected: selected

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: event => {
                        if (event.button === Qt.MiddleButton)
                            root.win.closeTab(row.modelData)
                        else
                            root.win.showTab(row.index)
                    }
                }

                Rectangle {
                    id: chip
                    x: 9
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: 7
                    color: row.modelData.running ? Theme.accent : "#3a4358"
                    Icon { anchors.centerIn: parent; width: 14; height: 14; path: Icons.terminal; color: "white" }
                }
                Column {
                    anchors { left: chip.right; leftMargin: 10; right: end.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    Text {
                        id: name
                        width: parent.width
                        elide: Text.ElideRight
                        text: row.modelData.label
                        textFormat: Text.PlainText
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
                    }
                    Text {
                        visible: !!row.modelData.running
                        width: parent.width
                        elide: Text.ElideRight
                        text: Tr.i18nc("under the name of a terminal tab: the program", "%1 is running", row.modelData.running)
                        textFormat: Text.PlainText
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
                    }
                }
                Item {
                    id: end
                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    width: 20
                    height: 20
                    readonly property bool hovered: mouse.containsMouse || closeMouse.containsMouse

                    TermMark {
                        anchors.centerIn: parent
                        visible: !end.hovered
                        view: row.modelData
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: 6
                        opacity: end.hovered ? 1 : 0
                        color: closeMouse.containsMouse ? Theme.line : "transparent"
                        Accessible.role: Accessible.Button
                        Accessible.name: Tr.i18n("Close tab (Ctrl+Shift+W)")

                        Icon { anchors.centerIn: parent; width: 13; height: 13; path: Icons.x }
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.win.closeTab(row.modelData)
                        }
                    }
                }
            }
        }

        Rectangle {
            width: column.width
            height: 34
            radius: 11
            color: add.containsMouse ? Theme.fill : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: Tr.i18n("New tab (Ctrl+Shift+T)")

            Rectangle {
                id: plus
                x: 9
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                radius: 7
                color: "transparent"
                border.width: 1
                border.color: Theme.line
                Icon { anchors.centerIn: parent; width: 14; height: 14; path: Icons.plus; color: Theme.sub }
            }
            Text {
                anchors { left: plus.right; leftMargin: 10; right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: Tr.i18n("New tab")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
            }
            MouseArea {
                id: add
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.win.newTab()
            }
        }
    }
}
