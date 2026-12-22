import QtQuick
import ".."
import "../settings"

// The open texts, from the second one on. A dot marks what is not saved.
Item {
    id: root

    required property var win
    readonly property var docs: win.docs
    readonly property int gap: 4
    readonly property real tabWidth: Math.min(200, (width - 34 - gap * docs.length) / Math.max(1, docs.length))

    implicitHeight: 34
    clip: true

    Row {
        spacing: root.gap

        Repeater {
            model: root.docs

            Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool selected: root.win.current === modelData

                width: root.tabWidth
                height: 30
                radius: 11
                color: selected ? Theme.fill2 : over.hovered ? Theme.hover : "transparent"
                border.width: selected ? 1 : 0
                border.color: Theme.line
                Accessible.role: Accessible.PageTab
                Accessible.name: tab.modelData.title
                Accessible.selected: selected

                HoverHandler { id: over }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: event => {
                        if (event.button === Qt.MiddleButton)
                            root.win.closeDoc(tab.modelData)
                        else
                            root.win.showDoc(tab.modelData)
                    }
                }
                Item {
                    id: mark
                    x: 12
                    width: 15
                    height: 15
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle {
                        visible: tab.modelData.dirty
                        anchors.centerIn: parent
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.accent
                    }
                    Icon {
                        visible: !tab.modelData.dirty
                        anchors.fill: parent
                        color: tab.selected ? Theme.txt : Theme.sub
                        path: tab.modelData.code ? Icons.file : Icons.fileText
                    }
                }
                Text {
                    anchors { left: mark.right; leftMargin: 8; right: close.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    elide: Text.ElideRight
                    text: tab.modelData.title
                    textFormat: Text.PlainText
                    color: tab.selected ? Theme.txt : Theme.sub
                    font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
                }
                SmallButton {
                    id: close
                    anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    width: 22
                    height: 22
                    opacity: tab.selected || over.hovered ? 1 : 0
                    path: Icons.x
                    label: Tr.i18n("Close tab (Ctrl+W)")
                    activeFocusOnTab: false
                    onClicked: root.win.closeDoc(tab.modelData)
                }
            }
        }

        SmallButton {
            width: 30
            height: 30
            path: Icons.plus
            label: Tr.i18n("New text (Ctrl+N)")
            activeFocusOnTab: false
            onClicked: root.win.newDoc()
        }
    }
}
