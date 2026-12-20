import QtQuick
import ".."

// Start page (design/home.html, variant A): this computer with its name, a few suggested
// settings, and every page in one grid. Only what works on this machine is shown.
Page {
    id: page

    // The pages of the window (SettingsWindow.qml); the home page itself has no category.
    property var pages: []
    signal picked(string id)
    Component.onCompleted: Account.load()

    targets: ({ hostname: header })

    function pageOf(id) { return pages.find(p => p.id === id) ?? null }

    ComputerName { id: computer }
    // The window is narrow: the state tiles go below the name.
    readonly property bool tight: (page.Window.window?.width ?? 1000) < 870
    readonly property var network: pageOf("wifi")
    readonly property var storage: pageOf("storage")
    readonly property var suggested: ["display", "wallpaper", "sound"].map(pageOf).filter(p => p)
    readonly property var everything: pages.filter(p => p.id !== "home")

    readonly property string networkState: Net.active || Net.wired ? Tr.i18n("Connected")
        : Net.wifiOn && !Net.blocked ? Tr.i18n("Not connected") : Tr.i18n("Off")
    readonly property string facts: [
        computer.version ? Tr.i18nc("name and version of the system", "Aevum %1", computer.version) : "Aevum",
        computer.memoryGb ? Tr.i18nc("amount of memory, in gigabytes", "%1 GB memory", computer.memoryGb) : "",
        computer.cores ? Tr.i18np("%1 core", "%1 cores", computer.cores) : ""
    ].filter(s => s).join(" · ")

    // The header: picture, name, facts, and the state tiles.
    Item {
        id: header
        width: parent.width
        // The search brings the rename field up.
        function flash() { page.startRename() }
        height: Math.max(thumb.height, identity.height) + (page.tight && stateRow.visible ? stateRow.height + 12 : 0) + 8

        Rectangle {
            id: thumb
            y: 4
            width: 132
            height: 84
            radius: 14
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0; color: Qt.lighter(Theme.accent, 1.45) }
                GradientStop { position: .55; color: Theme.accent }
                GradientStop { position: 1; color: Qt.darker(Theme.accent, 1.9) }
            }
            border.width: 2
            border.color: Qt.rgba(1, 1, 1, .35)
            AevumLogo {
                anchors.centerIn: parent
                width: 38
                height: 38
                color: "white"
            }
        }

        Column {
            id: identity
            y: 4
            anchors { left: thumb.right; leftMargin: 18 }
            width: Math.max(80, (page.tight || !stateRow.visible ? header.width : stateRow.x) - x - 12)
            spacing: 2

            Text {
                id: nameText
                visible: !page.editing
                width: parent.width
                elide: Text.ElideRight
                text: computer.name
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: 20; weight: Font.Bold }
            }
            Text {
                visible: !page.editing
                width: parent.width
                elide: Text.ElideRight
                text: page.facts
                color: Theme.sub
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }
            Item {
                id: renameRow
                width: parent.width
                height: page.editing ? 36 : 22

                Text {
                    id: renameLink
                    visible: !page.editing
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.i18nc("link: change the name of this computer", "Rename")
                    color: Theme.accentInk
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    activeFocusOnTab: true
                    Keys.onReturnPressed: page.startRename()
                    Keys.onSpacePressed: page.startRename()
                    Accessible.role: Accessible.Button
                    Accessible.name: text
                    Rectangle {
                        anchors { fill: parent; margins: -3 }
                        z: -1
                        visible: renameLink.activeFocus
                        radius: 6
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.accent
                    }
                    MouseArea {
                        anchors { fill: parent; margins: -4 }
                        cursorShape: Qt.PointingHandCursor
                        onClicked: page.startRename()
                    }
                }
                Row {
                    visible: page.editing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Field {
                        id: nameField
                        width: Math.min(220, header.width - thumb.width - 130)
                        placeholder: Tr.i18n("Computer name")
                        onAccepted: page.saveName()
                        Keys.onEscapePressed: event => { page.editing = false; event.accepted = true }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Tr.i18nc("button: keep the new name of this computer", "Save")
                        color: computer.busy ? Theme.sub : Theme.accentInk
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                        activeFocusOnTab: true
                        Keys.onReturnPressed: page.saveName()
                        Keys.onSpacePressed: page.saveName()
                        Keys.onEscapePressed: event => { page.editing = false; event.accepted = true }
                        Accessible.role: Accessible.Button
                        Accessible.name: text
                        MouseArea {
                            anchors { fill: parent; margins: -4 }
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.saveName()
                        }
                    }
                }
            }
            Text {
                visible: computer.error !== "" && page.editing
                width: parent.width
                wrapMode: Text.WordWrap
                text: computer.error
                color: "#d93a40"
                font { family: Theme.font; pixelSize: 12 }
            }
        }

        Row {
            id: stateRow
            visible: !!page.network || (!!page.storage && page.storage.note !== "")
            spacing: 10
            y: page.tight ? Math.max(thumb.height, identity.height) + 12 : 4 + (thumb.height - height) / 2
            x: page.tight ? 0 : header.width - width

            StateTile {
                visible: !!page.network
                target: page.network
                note: page.networkState
            }
            StateTile {
                visible: !!page.storage && page.storage.note !== ""
                target: page.storage
                note: page.storage?.note ?? ""
            }
        }
    }

    property bool editing: false
    function startRename() {
        computer.error = ""
        nameField.text = computer.name
        editing = true
        nameField.focusInput(false)
    }
    function saveName() {
        if (computer.busy)
            return
        // The field stays open while polkit asks for the password; a refusal leaves the old name
        // and the reason next to the field.
        if (computer.rename(nameField.text) && !computer.busy)
            editing = false
    }
    Connections {
        target: computer
        function onRenamed() { page.editing = false }
    }
    // Leaving an unfinished name behind when the page is left.
    onVisibleChanged: if (!visible) editing = false

    component StateTile: Rectangle {
        id: tile
        property var target
        property string note
        signal clicked()

        width: row.implicitWidth + 28
        height: 50
        radius: 16
        color: mouse.containsMouse ? WindowLook.cardHover : WindowLook.card
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? Theme.accent : WindowLook.cardEdge
        activeFocusOnTab: true
        Keys.onReturnPressed: mouse.clicked(null)
        Keys.onSpacePressed: mouse.clicked(null)
        Accessible.role: Accessible.Button
        Accessible.name: (target?.name ?? "") + ", " + note

        Row {
            id: row
            x: 13
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            IconChip {
                anchors.verticalCenter: parent.verticalCenter
                size: 30
                color: tile.target?.color ?? "transparent"
                icon: tile.target?.icon ?? ""
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: Math.min(implicitWidth, 160)
                    elide: Text.ElideRight
                    text: tile.target?.name ?? ""
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                }
                Text {
                    width: Math.min(implicitWidth, 160)
                    elide: Text.ElideRight
                    text: tile.note
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: page.picked(tile.target.id)
        }
    }

    Text {
        visible: page.suggested.length > 0
        width: parent.width
        topPadding: 14
        leftPadding: 2
        text: Tr.i18nc("heading on the settings home page", "Suggested settings")
        color: Theme.sub
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
    }
    Card {
        visible: page.suggested.length > 0
        width: parent.width

        Repeater {
            model: page.suggested

            Item {
                id: line
                required property var modelData
                required property int index
                width: parent.width
                height: 52
                activeFocusOnTab: true
                Keys.onReturnPressed: page.picked(modelData.id)
                Keys.onSpacePressed: page.picked(modelData.id)
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name

                Rectangle {
                    anchors { fill: parent; topMargin: 2; bottomMargin: 2; leftMargin: -6; rightMargin: -6 }
                    radius: 12
                    color: lineMouse.containsMouse ? Theme.hover : "transparent"
                    border.width: line.activeFocus ? 2 : 0
                    border.color: Theme.accent
                }
                Rectangle {
                    visible: line.index < page.suggested.length - 1
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 1
                    color: Theme.line
                }
                IconChip {
                    id: lineChip
                    anchors.verticalCenter: parent.verticalCenter
                    size: 30
                    color: line.modelData.color
                    icon: line.modelData.icon
                }
                Text {
                    id: lineName
                    anchors { left: lineChip.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                    text: line.modelData.name
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                }
                Icon {
                    id: chevron
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: 16
                    height: 16
                    color: Theme.sub
                    path: Icons.chevronRight
                }
                Text {
                    anchors { left: lineName.right; leftMargin: 14; right: chevron.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: line.modelData.note
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
                MouseArea {
                    id: lineMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: page.picked(line.modelData.id)
                }
            }
        }
    }

    Text {
        width: parent.width
        topPadding: 14
        leftPadding: 2
        text: Tr.i18nc("heading on the settings home page", "All settings")
        color: Theme.sub
        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
    }
    Flow {
        id: grid
        width: parent.width
        spacing: 8
        // Two columns when two tiles of a readable width fit, otherwise one.
        readonly property int columns: width >= 2 * 250 + spacing ? 2 : 1

        Repeater {
            model: page.everything

            Tile {
                required property var modelData
                width: Math.floor((grid.width - (grid.columns - 1) * grid.spacing) / grid.columns)
                title: modelData.name
                note: modelData.note
                icon: modelData.icon
                chipColor: modelData.color
                onClicked: page.picked(modelData.id)
            }
        }
    }
}
