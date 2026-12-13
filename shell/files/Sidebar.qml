import QtQuick
import ".."
import "../settings"
import "files.js" as Files

// Places, pinned folders and drives (.side in the design).
Flickable {
    id: root

    required property var win

    readonly property var icons: ({
        HOME: "M4 11l8-7 8 7v8a1.5 1.5 0 0 1-1.5 1.5H15V15H9v5.5H5.5A1.5 1.5 0 0 1 4 19z",
        DESKTOP: "M3 5h18v12H3zM9 20h6M12 17v3",
        DOCUMENTS: "M7 3.5h7l4.5 4.5v12.5H7zM14 3.5V8h4.5",
        DOWNLOAD: "M12 4v11M7.5 11l4.5 4.5L16.5 11M5 20h14",
        PICTURES: "M4 5h16v14H4zM9 8.5a1.5 1.5 0 1 0 0 3a1.5 1.5 0 1 0 0-3zM5 18l5-5 3 3 3-3 4 4",
        MUSIC: "M9 17.5V6l10-2v11.5M9 17.5a2.5 2.5 0 1 1-5 0a2.5 2.5 0 1 1 5 0M19 15.5a2.5 2.5 0 1 1-5 0a2.5 2.5 0 1 1 5 0",
        VIDEOS: "M3.5 6h12v12h-12zM15.5 10.5l5-3v9l-5-3z",
        TRASH: "M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 12.5h9l1-12.5M10 11v5M14 11v5",
        PIN: "M9 4h6l-1 5 3 3H7l3-3zM12 12v8",
        DRIVE: "M3.5 13h17v6.5h-17zM5 13l2.5-7.5h9L19 13M16.5 16.3h.01",
        USB: "M7 9h10v12H7zM9 9V3.5h6V9M10.5 6h.01M13.5 6h.01"
    })
    // The place the current folder is in: the one with the longest path.
    readonly property string active: {
        const path = win.path
        let best = ""
        const candidates = win.places.map(p => p.path).concat(win.pins).concat(win.trash)
            .concat(win.drives.list.filter(d => d.mount).map(d => d.mount))
        for (const c of candidates)
            if (c && Files.within(path, c) && c.length > best.length)
                best = c
        return best
    }

    contentHeight: column.implicitHeight + 20
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
        id: column
        x: 10
        y: 10
        width: root.width - 20
        spacing: 1

        Heading { text: Tr.i18nc("sidebar section of the file manager", "Places"); first: true }
        Repeater {
            model: root.win.places
            Place {
                required property var modelData
                path: modelData.path
                text: root.win.placeName(modelData)
                chip: modelData.key === "HOME" ? "#1677ff" : "#5b50d6"
                icon: root.icons[modelData.key] ?? root.icons.DOCUMENTS
            }
        }
        Place {
            path: root.win.trash
            text: Tr.i18n("Trash")
            chip: "#8a94ad"
            icon: root.icons.TRASH
            count: root.win.trashCount > 0 ? String(root.win.trashCount) : ""
        }

        Heading { visible: root.win.pins.length > 0; text: Tr.i18nc("sidebar section of the file manager", "Pinned") }
        Repeater {
            model: root.win.pins
            Place {
                required property string modelData
                path: modelData
                text: Files.nameOf(modelData)
                chip: "#0f9f8c"
                icon: root.icons.PIN
                pinned: true
            }
        }

        Heading { visible: root.win.drives.list.length > 0; text: Tr.i18nc("sidebar section of the file manager", "Drives") }
        Repeater {
            model: root.win.drives.list
            Drive { required property var modelData; drive: modelData }
        }
    }

    component Heading: Text {
        property bool first: false
        topPadding: first ? 4 : 14
        bottomPadding: 4
        leftPadding: 9
        color: Theme.sub
        font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
    }

    component Place: Rectangle {
        id: place
        property string path
        property string text
        property string icon
        property color chip
        property string count
        property bool pinned: false
        readonly property bool selected: root.active === path

        width: column.width
        height: 32
        radius: 11
        color: dropHere.hot ? Qt.alpha(Theme.accent, .22) : selected ? Theme.fill2 : mouse.containsMouse ? Theme.fill : "transparent"
        border.width: selected || dropHere.hot ? 1 : 0
        border.color: dropHere.hot ? Theme.accent : Theme.line
        Accessible.role: Accessible.Button
        Accessible.name: text

        // Dropped files go into the folder, or into the Trash.
        DropTarget {
            id: dropHere
            anchors.fill: parent
            win: root.win
            dest: place.path
        }

        IconChip {
            id: chipItem
            x: 9
            anchors.verticalCenter: parent.verticalCenter
            color: place.chip
            icon: place.icon
        }
        Text {
            anchors { left: chipItem.right; leftMargin: 10; right: countText.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            text: place.text
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }
        Text {
            id: countText
            anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
            text: place.count
            color: Theme.sub
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => {
                if (event.button === Qt.RightButton) {
                    const at = mapToItem(root.win.contentItem, event.x, event.y)
                    root.win.placeMenu(place.path, place.pinned, at.x, at.y)
                } else {
                    root.win.go(place.path)
                }
            }
        }
    }

    component Drive: Rectangle {
        id: item
        required property var drive
        readonly property bool selected: !!drive.mount && root.active === drive.mount
        readonly property real used: drive.total > 0 ? 1 - drive.free / drive.total : 0

        width: column.width
        height: 50
        radius: 11
        color: dropHere.hot ? Qt.alpha(Theme.accent, .22) : selected ? Theme.fill2 : mouse.containsMouse ? Theme.fill : "transparent"
        border.width: selected || dropHere.hot ? 1 : 0
        border.color: dropHere.hot ? Theme.accent : Theme.line
        Accessible.role: Accessible.Button
        Accessible.name: name.text

        // Only a mounted drive takes files: dropped onto its top folder.
        DropTarget {
            id: dropHere
            anchors.fill: parent
            win: root.win
            dest: item.drive.mount
        }

        IconChip {
            id: driveChip
            x: 9
            anchors.verticalCenter: parent.verticalCenter
            color: "#64748b"
            icon: item.drive.removable ? root.icons.USB : root.icons.DRIVE
        }
        Text {
            id: name
            anchors { left: driveChip.right; leftMargin: 10; right: parent.right; rightMargin: item.drive.removable && item.drive.mount ? 32 : 9 }
            y: 8
            elide: Text.ElideRight
            text: root.win.driveName(item.drive)
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }
        Rectangle {
            id: meter
            visible: item.drive.mount !== ""
            anchors { left: name.left; right: freeText.left; rightMargin: 8 }
            y: 32
            height: 5
            radius: 3
            color: Theme.line
            Rectangle {
                width: parent.width * item.used
                height: parent.height
                radius: 3
                color: item.used > .85 ? "#e9a23b" : Theme.accent
            }
        }
        Text {
            id: freeText
            anchors { right: parent.right; rightMargin: 9 }
            y: 27
            text: item.drive.mount ? Tr.i18nc("free space of a drive", "%1 free", root.win.sizeText(item.drive.free))
                : Tr.i18nc("a drive not mounted yet", "Click to open")
            color: Theme.sub
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => {
                if (event.button === Qt.RightButton) {
                    const at = mapToItem(root.win.contentItem, event.x, event.y)
                    root.win.driveMenu(item.drive, at.x, at.y)
                } else {
                    root.win.openDrive(item.drive)
                }
            }
        }
        // Safe removal.
        SmallButton {
            visible: item.drive.removable && item.drive.mount !== ""
            anchors { right: parent.right; rightMargin: 4 }
            y: 3
            width: 24
            height: 24
            path: "M12 5l7 8H5zM5 18.5h14"
            label: Tr.i18n("Remove safely")
            onClicked: root.win.drives.eject(item.drive)
        }
    }
}
