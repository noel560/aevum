import QtQuick
import Quickshell

// One level of a tray program's menu. A submenu opens under its row: the parent level
// has to live as long as the submenu shows.
Column {
    id: root
    property var handle
    property int indent: 0
    signal activated()

    QsMenuOpener { id: opener; menu: root.handle }

    Repeater {
        model: opener.children

        Column {
            id: entry
            required property var modelData
            property bool expanded: false
            readonly property bool checked: modelData.checkState === Qt.Checked
            readonly property color ink: ma.containsMouse && modelData.enabled ? "white" : palette.windowText
            width: root.width

            Rectangle {
                width: parent.width
                height: entry.modelData.isSeparator ? 11 : 33
                radius: 10
                color: ma.containsMouse && entry.modelData.enabled && !entry.modelData.isSeparator
                    ? Theme.accent : "transparent"

                Rectangle {
                    visible: entry.modelData.isSeparator
                    anchors.centerIn: parent
                    width: parent.width - 16
                    height: 1
                    color: palette.shadow
                }

                Item {
                    visible: !entry.modelData.isSeparator
                    anchors.fill: parent
                    opacity: entry.modelData.enabled ? 1 : .45

                    // Check mark, radio button or the entry's icon.
                    Icon {
                        id: mark
                        x: 8 + root.indent
                        anchors.verticalCenter: parent.verticalCenter
                        width: 15
                        height: 15
                        visible: entry.checked
                        color: entry.ink
                        path: "M5 12.500l4.500 4.500L19 7.500"
                    }
                    Image {
                        x: mark.x
                        anchors.verticalCenter: parent.verticalCenter
                        width: 15
                        height: 15
                        sourceSize: Qt.size(30, 30)
                        visible: !entry.checked && source != ""
                        source: entry.modelData.icon
                    }
                    Text {
                        x: 30 + root.indent
                        width: parent.width - x - (entry.modelData.hasChildren ? 26 : 8)
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: entry.modelData.text
                        textFormat: Text.PlainText
                        color: entry.ink
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                    Icon {
                        visible: entry.modelData.hasChildren
                        x: parent.width - width - 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        rotation: entry.expanded ? 90 : 0
                        color: entry.ink
                        path: "M9.500 6l6 6-6 6"
                    }
                }

                MouseArea {
                    id: ma
                    anchors.fill: parent
                    enabled: !entry.modelData.isSeparator && entry.modelData.enabled
                    hoverEnabled: true
                    onClicked: {
                        if (entry.modelData.hasChildren) {
                            entry.expanded = !entry.expanded
                        } else {
                            entry.modelData.triggered()
                            root.activated()
                        }
                    }
                }
            }

            Loader {
                id: sub
                active: entry.expanded
                visible: active
                width: parent.width
                onActiveChanged: if (active) setSource("TrayMenuList.qml",
                    { handle: entry.modelData, indent: root.indent + 14 })
                onLoaded: {
                    item.width = Qt.binding(() => sub.width)
                    item.activated.connect(root.activated)
                }
            }
        }
    }
}
