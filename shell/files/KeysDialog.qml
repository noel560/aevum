import QtQuick
import ".."
import "../settings"

// The list of keyboard shortcuts (.keys in the design): Ctrl+?, F1 or the ⋯ menu. Esc, Enter or
// a click beside it closes it.
Rectangle {
    id: root

    required property var win
    property bool open: false

    visible: open
    color: Qt.rgba(0, 0, .06, .35)
    radius: win.corner

    function show() {
        open = true
        Qt.callLater(() => root.forceActiveFocus())
    }
    function close() {
        if (!open)
            return
        open = false
        win.focusView()
    }
    Keys.onPressed: event => {
        if ([Qt.Key_Escape, Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space, Qt.Key_F1].indexOf(event.key) !== -1) {
            root.close()
            event.accepted = true
        }
    }

    readonly property string click: Tr.i18nc("mouse in the list of shortcuts", "click")
    // What is listed: the keys as they are set in FilesWindow.qml.
    readonly property var sections: [
        { title: Tr.i18nc("shortcuts", "Moving around"), rows: [
            [Tr.i18nc("shortcut", "Back"), "Alt+←"],
            [Tr.i18nc("shortcut", "Forward"), "Alt+→"],
            [Tr.i18nc("shortcut", "Up one level"), "Alt+↑"],
            [Tr.i18nc("shortcut", "Type a path"), "Ctrl+L"],
            [Tr.i18nc("shortcut", "Search"), "Ctrl+F"],
            [Tr.i18nc("shortcut", "Home folder"), "Alt+Home"],
            [Tr.i18nc("shortcut", "Reload"), "F5"]
        ] },
        { title: Tr.i18nc("shortcuts", "Selecting and editing"), rows: [
            [Tr.i18nc("shortcut", "Open"), "Enter"],
            [Tr.i18nc("shortcut", "Quick look"), Tr.i18nc("the key", "Space")],
            [Tr.i18nc("shortcut", "Select all"), "Ctrl+A"],
            [Tr.i18nc("shortcut", "Copy"), "Ctrl+C"],
            [Tr.i18nc("shortcut", "Cut"), "Ctrl+X"],
            [Tr.i18nc("shortcut", "Paste"), "Ctrl+V"],
            [Tr.i18nc("shortcut", "Rename"), "F2"],
            [Tr.i18nc("shortcut", "Undo"), "Ctrl+Z"]
        ] },
        { title: Tr.i18nc("shortcuts", "Deleting and folders"), rows: [
            [Tr.i18nc("shortcut", "Move to Trash"), "Delete"],
            [Tr.i18nc("shortcut", "Delete for good"), "Shift+Delete"],
            [Tr.i18nc("shortcut", "New folder"), "Ctrl+Shift+N"],
            [Tr.i18nc("shortcut", "Details"), "Alt+Enter"]
        ] },
        { title: Tr.i18nc("shortcuts", "View"), rows: [
            [Tr.i18nc("shortcut", "Grid"), "Ctrl+1"],
            [Tr.i18nc("shortcut", "Detailed list"), "Ctrl+2"],
            [Tr.i18nc("shortcut", "Larger icons"), "Ctrl++"],
            [Tr.i18nc("shortcut", "Smaller icons"), "Ctrl+−"],
            [Tr.i18nc("shortcut", "Hidden files"), "Ctrl+H"],
            [Tr.i18nc("shortcut", "Details panel"), "Alt+P"],
            [Tr.i18nc("shortcut", "This list"), "Ctrl+? · F1"]
        ] },
        { title: Tr.i18nc("shortcuts", "Tabs"), rows: [
            [Tr.i18nc("shortcut", "New tab"), "Ctrl+T"],
            [Tr.i18nc("shortcut", "Folder in a new tab"), "Ctrl+Enter"],
            [Tr.i18nc("shortcut", "Close tab"), "Ctrl+W"],
            [Tr.i18nc("shortcut", "Next tab"), "Ctrl+Tab"],
            [Tr.i18nc("shortcut", "Previous tab"), "Ctrl+Shift+Tab"]
        ] },
        { title: Tr.i18nc("shortcuts", "With the mouse"), rows: [
            [Tr.i18nc("shortcut", "Several items"), "Ctrl+" + click],
            [Tr.i18nc("shortcut", "A range"), "Shift+" + click],
            [Tr.i18nc("shortcut", "Selection frame"), Tr.i18nc("mouse in the list of shortcuts", "drag from empty space")],
            [Tr.i18nc("shortcut", "Copy by dragging"), Tr.i18nc("mouse in the list of shortcuts", "Ctrl+drag")],
            [Tr.i18nc("shortcut", "Folder in a new tab"), Tr.i18nc("mouse in the list of shortcuts", "middle button")]
        ] }
    ]

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: root.close()
        onWheel: wheel => wheel.accepted = true
    }

    onOpenChanged: if (open) appear.restart()
    ParallelAnimation {
        id: appear
        NumberAnimation { target: root; property: "opacity"; from: 0; to: 1; duration: 200 }
        NumberAnimation {
            target: box; property: "scale"; from: .96; to: 1; duration: 350
            easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease
        }
    }

    Rectangle {
        id: box
        anchors.centerIn: parent
        width: Math.min(720, parent.width - 40)
        height: Math.min(content.height + 34, parent.height - 40)
        radius: 22
        color: Theme.dark ? "#262b3d" : "#ffffff"
        border.width: 1
        border.color: Theme.line
        clip: true

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        Flickable {
            anchors { fill: parent; leftMargin: 20; rightMargin: 20; topMargin: 18; bottomMargin: 16 }
            contentWidth: width
            contentHeight: content.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Column {
                id: content
                width: parent.width
                spacing: 8

                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: Tr.i18nc("the list in Files", "Keyboard shortcuts")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: Tr.i18n("This list opens with Ctrl+? or F1, and from the ⋯ menu.")
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }

                Grid {
                    id: grid
                    width: parent.width
                    columns: width > 560 ? 3 : 2
                    columnSpacing: 22
                    readonly property real columnWidth: (width - columnSpacing * (columns - 1)) / columns

                    Repeater {
                        model: root.sections

                        Column {
                            id: section
                            required property var modelData
                            width: grid.columnWidth
                            bottomPadding: 4

                            Text {
                                topPadding: 12
                                bottomPadding: 4
                                text: section.modelData.title
                                color: Theme.sub
                                font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
                            }
                            Repeater {
                                model: section.modelData.rows

                                Item {
                                    id: row
                                    required property var modelData
                                    width: section.width
                                    height: Math.max(24, action.implicitHeight + 6)

                                    Text {
                                        id: action
                                        anchors { left: parent.left; right: key.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                        wrapMode: Text.Wrap
                                        text: row.modelData[0]
                                        color: Theme.txt
                                        font { family: Theme.font; pixelSize: 12 }
                                    }
                                    // kbd in the design.
                                    Rectangle {
                                        id: key
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        width: keyText.implicitWidth + 12
                                        height: 20
                                        radius: 6
                                        color: Theme.dark ? Qt.rgba(1, 1, 1, .1) : "#f3f5fa"
                                        border.width: 1
                                        border.color: Theme.line
                                        Text {
                                            id: keyText
                                            anchors.centerIn: parent
                                            text: row.modelData[1]
                                            color: Theme.txt
                                            font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: ok.height + 8
                    TextButton {
                        id: ok
                        anchors { right: parent.right; bottom: parent.bottom }
                        primary: true
                        text: Tr.i18n("OK")
                        onClicked: root.close()
                    }
                }
            }
        }
    }
}
