import QtQuick
import ".."
import "files.js" as Files

// The header of Files beside back and forward: the path, search, the view and the ⋯ menu.
Item {
    id: root

    required property var win

    function editPath() {
        pathInput.text = win.path
        crumbs.editing = true
        pathInput.forceActiveFocus()
        pathInput.selectAll()
    }
    function focusSearch() {
        findInput.forceActiveFocus()
        findInput.selectAll()
    }
    function clearSearch() {
        findInput.text = ""
    }
    function setSearch(text) {
        findInput.text = text
    }

    // .crumbs in the design: the folders of the path; a click beside them makes it typeable.
    Rectangle {
        id: crumbs
        property bool editing: false
        anchors { left: parent.left; right: find.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        height: 32
        radius: 16
        color: editing ? Theme.fill2 : Theme.fill
        border.width: editing ? 2 : 1
        border.color: editing ? Theme.accent : Theme.line
        clip: true

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            onClicked: root.editPath()
        }

        Item {
            id: trail
            visible: !crumbs.editing
            anchors { fill: parent; leftMargin: 3; rightMargin: 3 }
            clip: true

            Row {
                id: row
                // The end of a long path stays in sight.
                x: Math.min(0, trail.width - width)
                height: parent.height

                Repeater {
                    model: root.win.crumbs

                    Row {
                        id: crumb
                        required property var modelData
                        required property int index
                        readonly property bool last: index === root.win.crumbs.length - 1
                        height: row.height

                        Icon {
                            visible: crumb.index > 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: 13
                            height: 13
                            path: "M9.5 6l6 6-6 6"
                            color: Theme.sub
                            opacity: .6
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(200, label.implicitWidth + (home.visible ? 25 : 0)) + 18
                            height: 26
                            radius: 13
                            color: crumbMouse.containsMouse && crumb.modelData.path ? Theme.fill2 : "transparent"

                            Icon {
                                id: home
                                visible: !!crumb.modelData.icon
                                x: 9
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                path: crumb.modelData.icon ?? ""
                            }
                            Text {
                                id: label
                                anchors.verticalCenter: parent.verticalCenter
                                x: home.visible ? 32 : 9
                                width: Math.min(implicitWidth, 200 - (home.visible ? 25 : 0))
                                elide: Text.ElideRight
                                text: crumb.modelData.label
                                textFormat: Text.PlainText
                                color: Theme.txt
                                font { family: Theme.font; pixelSize: 13; weight: crumb.last ? Font.Bold : Font.Medium }
                            }
                            MouseArea {
                                id: crumbMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    if (crumb.modelData.path)
                                        root.win.go(crumb.modelData.path)
                                    else
                                        root.editPath()
                                }
                            }
                        }
                    }
                }
            }
        }

        TextInput {
            id: pathInput
            visible: crumbs.editing
            anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: Theme.txt
            selectionColor: Theme.accent
            selectedTextColor: "white"
            font { family: Theme.font; pixelSize: 13 }
            Accessible.name: Tr.i18n("Path")
            onAccepted: {
                crumbs.editing = false
                root.win.typedPath(text)
            }
            onActiveFocusChanged: if (!activeFocus) crumbs.editing = false
            Keys.onEscapePressed: {
                crumbs.editing = false
                root.win.focusView()
            }
        }
    }

    // .find in the design: wider while in use.
    Rectangle {
        id: find
        readonly property bool on: findInput.activeFocus || findInput.text !== ""
        // The Trash is not searched (yet).
        enabled: !root.win.inTrash
        opacity: enabled ? 1 : .5
        anchors { right: views.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        width: on ? 250 : 200
        height: 32
        radius: 16
        color: on ? Theme.fill2 : Theme.fill
        border.width: on ? 2 : 1
        border.color: on ? Theme.accent : Theme.line
        Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease } }

        Icon {
            id: lens
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 15
            height: 15
            path: "M11 4.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13zM16 16l4 4"
            color: Theme.sub
        }
        TextInput {
            id: findInput
            anchors { left: lens.right; leftMargin: 7; right: parent.right; rightMargin: clear.visible ? 33 : find.on ? 12 : 56; verticalCenter: parent.verticalCenter }
            clip: true
            color: Theme.txt
            selectionColor: Theme.accent
            selectedTextColor: "white"
            font { family: Theme.font; pixelSize: 13 }
            Accessible.name: placeholder.text
            onTextChanged: root.win.searchText = text
            Keys.onEscapePressed: {
                text = ""
                root.win.focusView()
            }
            Keys.onDownPressed: root.win.focusView(true)
            onAccepted: root.win.focusView(true)

            Text {
                id: placeholder
                visible: !findInput.text && !findInput.preeditText
                width: parent.width
                elide: Text.ElideRight
                text: Tr.i18nc("placeholder of the search field, %1 is the folder", "Search in %1", root.win.folderName)
                color: Theme.sub
                font: findInput.font
            }
        }
        Text {
            visible: !find.on
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            text: "Ctrl+F"
            color: Theme.sub
            opacity: .8
            font { family: Theme.font; pixelSize: 10; weight: Font.DemiBold }
        }
        Rectangle {
            id: clear
            visible: findInput.text !== ""
            anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
            width: visible ? 18 : 0
            height: 18
            radius: 9
            color: clearMouse.containsMouse ? Theme.press : Theme.line
            Icon { anchors.centerIn: parent; width: 11; height: 11; path: "M6 6l12 12M18 6L6 18" }
            MouseArea { id: clearMouse; anchors.fill: parent; hoverEnabled: true; onClicked: { findInput.text = ""; findInput.forceActiveFocus() } }
        }
        MouseArea {
            anchors.fill: parent
            z: -1
            onClicked: findInput.forceActiveFocus()
        }
    }

    // .views in the design: grid or detailed list.
    Rectangle {
        id: views
        anchors { right: more.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
        width: viewRow.width + 4
        height: 32
        radius: 16
        color: Theme.fill
        border.width: 1
        border.color: Theme.line

        Row {
            id: viewRow
            x: 2
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: [
                    { value: "grid", label: Tr.i18n("Grid (Ctrl+1)"),
                      path: "M4 4h6.5v6.5H4zM13.5 4H20v6.5h-6.5zM4 13.5h6.5V20H4zM13.5 13.5H20V20h-6.5z" },
                    { value: "list", label: Tr.i18n("Detailed list (Ctrl+2)"),
                      path: "M9 6.5h11M9 12h11M9 17.5h11M4.5 6.5h.01M4.5 12h.01M4.5 17.5h.01" }
                ]
                Rectangle {
                    id: option
                    required property var modelData
                    readonly property bool selected: root.win.view === modelData.value
                    width: 32
                    height: 28
                    radius: 14
                    color: selected ? Theme.fill2 : viewMouse.containsMouse ? Theme.hover : "transparent"
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Icon {
                        anchors.centerIn: parent
                        path: option.modelData.path
                        color: option.selected ? Theme.accent : Theme.txt
                    }
                    MouseArea { id: viewMouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.win.setView(option.modelData.value) }
                }
            }
        }
    }

    Rectangle {
        id: more
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: 32
        height: 32
        radius: 16
        color: moreMouse.containsMouse ? Theme.fill2 : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: Tr.i18n("More")
        Icon {
            anchors.centerIn: parent
            path: "M6 11.9h.2M12 11.9h.2M18 11.9h.2"
            stroke: 3
        }
        MouseArea {
            id: moreMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                const at = more.mapToItem(root.win.contentItem, more.width, more.height + 6)
                root.win.moreMenu(at.x, at.y)
            }
        }
    }
}
