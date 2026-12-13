import QtQuick
import ".."

// Right-click menu inside the window (.fm-menu in the design), with one level of submenus.
// Entries: { label, icon (path), key (shortcut shown), check (true/false: a check column),
// bold, danger, enabled, sub (entries), action }; null is a separator.
// A click outside and Esc close it.
Item {
    id: root

    property var entries: []
    property var subEntries: []
    signal closed()

    visible: false

    function popup(list, x, y) {
        entries = list
        subEntries = []
        panel.current = -1
        visible = true
        place(panel, x, y)
        panel.forceActiveFocus()
    }
    function close() {
        if (!visible)
            return
        visible = false
        subEntries = []
        closed()
    }
    function place(item, x, y) {
        item.x = Math.max(6, Math.min(x, width - item.width - 6))
        item.y = Math.max(6, Math.min(y, height - item.height - 6))
    }
    function run(entry) {
        if (!entry || entry.enabled === false)
            return
        if (entry.sub) {
            openSub(entry)
            return
        }
        const action = entry.action
        close()
        if (action)
            action()
    }
    function openSub(entry) {
        const at = panel.rowOf(panel.entries.indexOf(entry))
        subEntries = entry.sub
        sub.current = -1
        const right = panel.x + panel.width + 4
        sub.x = right + sub.width > width - 6 ? panel.x - sub.width - 4 : right
        sub.y = Math.max(6, Math.min(panel.y + at - 6, height - sub.height - 6))
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: root.close()
    }

    MenuPanel {
        id: panel
        entries: root.entries
        onHovered: index => {
            const entry = entries[index]
            if (entry?.sub)
                root.openSub(entry)
            else
                root.subEntries = []
        }
        Keys.onRightPressed: {
            const entry = entries[current]
            if (entry?.sub) {
                root.openSub(entry)
                sub.current = 0
                sub.forceActiveFocus()
            }
        }
    }
    MenuPanel {
        id: sub
        visible: root.subEntries.length > 0
        entries: root.subEntries
        Keys.onLeftPressed: {
            root.subEntries = []
            panel.forceActiveFocus()
        }
    }

    component MenuPanel: Rectangle {
        id: menu
        property var entries: []
        property int current: -1
        signal hovered(int index)

        function rowOf(index) {
            let y = 6
            for (let i = 0; i < index; i++)
                y += entries[i] ? 32 : 11
            return y
        }
        function step(delta) {
            for (let i = 1; i <= entries.length; i++) {
                const next = (current + delta * i + entries.length * 2) % entries.length
                if (entries[next] && entries[next].enabled !== false) {
                    current = next
                    return
                }
            }
        }

        width: Math.max(232, column.implicitWidth + 12)
        height: column.implicitHeight + 12
        radius: 16
        color: Theme.dark ? Qt.rgba(38 / 255, 43 / 255, 61 / 255, .98) : Qt.rgba(1, 1, 1, .98)
        border.width: 1
        border.color: Theme.line
        Keys.onUpPressed: step(-1)
        Keys.onDownPressed: step(1)
        Keys.onReturnPressed: root.run(entries[current])
        Keys.onEnterPressed: root.run(entries[current])
        Keys.onEscapePressed: root.close()

        // Clicks on the panel do not close the menu.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

        Column {
            id: column
            x: 6
            y: 6
            width: menu.width - 12

            Repeater {
                model: menu.entries

                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool live: !!modelData && modelData.enabled !== false
                    readonly property bool lit: live && menu.current === index
                    readonly property color ink: lit ? "white" : modelData?.danger ? "#d93a40" : Theme.txt
                    width: column.width
                    implicitWidth: line.implicitWidth
                    height: modelData ? 32 : 11

                    Rectangle {
                        visible: !row.modelData
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: Theme.line
                    }
                    Rectangle {
                        visible: !!row.modelData
                        anchors.fill: parent
                        radius: 10
                        color: row.lit ? (row.modelData?.danger ? "#d93a40" : Theme.accent) : "transparent"
                        opacity: row.live ? 1 : .4

                        Row {
                            id: line
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Item {
                                width: 16
                                height: 16
                                anchors.verticalCenter: parent.verticalCenter
                                Icon {
                                    anchors.fill: parent
                                    visible: row.modelData?.check === undefined && !!row.modelData?.icon
                                    path: row.modelData?.icon ?? ""
                                    color: row.ink
                                }
                                Icon {
                                    anchors.fill: parent
                                    visible: row.modelData?.check === true
                                    path: "M5 12.5l4.5 4.5L19 7.5"
                                    color: row.ink
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData?.label ?? ""
                                textFormat: Text.PlainText
                                color: row.ink
                                font { family: Theme.font; pixelSize: 13; weight: row.modelData?.bold ? Font.Bold : Font.Normal }
                            }
                            // Room for the key.
                            Item { width: (keyText.visible ? keyText.implicitWidth : 0) + 24; height: 1 }
                        }
                        Text {
                            id: keyText
                            visible: !!row.modelData?.key
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: row.modelData?.key ?? ""
                            color: row.lit ? Qt.rgba(1, 1, 1, .8) : Theme.sub
                            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
                        }
                        Icon {
                            visible: !!row.modelData?.sub
                            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            width: 14
                            height: 14
                            path: "M9.5 6l6 6-6 6"
                            color: row.ink
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !!row.modelData
                        hoverEnabled: true
                        onEntered: {
                            menu.current = row.live ? row.index : -1
                            menu.hovered(row.index)
                        }
                        onClicked: root.run(row.modelData)
                    }
                }
            }
        }
    }
}
