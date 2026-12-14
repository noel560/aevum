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
        USB: "M7 9h10v12H7zM9 9V3.5h6V9M10.5 6h.01M13.5 6h.01",
        PHONE: "M7.5 3h9a1 1 0 0 1 1 1v16a1 1 0 0 1-1 1h-9a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1zM11 18h2",
        SERVER: "M4 4.5h16v6H4zM4 13.5h16v6H4zM7.5 7.5h.01M7.5 16.5h.01",
        NETWORK: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM3.5 12h17M12 3.5c2.3 2.3 3.4 5.2 3.4 8.5s-1.1 6.2-3.4 8.5c-2.3-2.3-3.4-5.2-3.4-8.5s1.1-6.2 3.4-8.5z",
        PLUS: "M12 5v14M5 12h14"
    })
    // The address of a phone for kio-fuse.
    function phoneUrl(phone) {
        return "mtp:/" + encodeURIComponent(phone.name)
    }
    // The network place or phone the current folder is in: the longest address it starts with.
    readonly property string activeUrl: {
        const remote = win.remote
        if (!remote)
            return ""
        const here = Files.withoutUser(remote.url)
        let best = ""
        const candidates = win.servers.map(s => s.url).concat(win.phones.list.map(phoneUrl)).concat(["smb://"])
        for (const c of candidates) {
            const there = Files.withoutUser(c).replace(/\/+$/, "")
            const inside = here === there || here.startsWith(there + "/") || (there === "smb:" && here.startsWith("smb:/"))
            if (inside && c.length > best.length)
                best = c
        }
        return best
    }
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

        Heading { visible: root.win.drives.list.length + root.win.phones.list.length > 0; text: Tr.i18nc("sidebar section of the file manager", "Drives") }
        Repeater {
            model: root.win.drives.list
            Drive { required property var modelData; drive: modelData }
        }
        Repeater {
            model: root.win.phones.list
            Phone { required property var modelData; phone: modelData }
        }

        Heading { text: Tr.i18nc("sidebar section of the file manager", "Network") }
        Repeater {
            model: root.win.servers
            Place {
                required property var modelData
                url: modelData.url
                text: modelData.name
                chip: "#2f8fd8"
                icon: root.icons.SERVER
                onOpen: root.win.connectTo(modelData.url, true)
                onMenu: (x, y) => root.win.serverMenu(modelData, x, y)
            }
        }
        Place {
            url: "smb://"
            text: Tr.i18n("Computers nearby")
            chip: "#2f8fd8"
            icon: root.icons.NETWORK
            onOpen: root.win.connectTo("smb://", false)
        }
        Place {
            url: "-"
            text: Tr.i18n("Connect to a server…")
            chip: "#8a94ad"
            icon: root.icons.PLUS
            onOpen: root.win.askServer("")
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
        // A network place: an address instead of a folder, opened by connecting.
        property string url
        signal open()
        signal menu(real x, real y)
        readonly property bool selected: url ? root.activeUrl === url : root.active === path && !root.activeUrl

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
            dest: place.url ? "" : place.path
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
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: event => {
                const at = mapToItem(root.win.contentItem, event.x, event.y)
                if (event.button === Qt.MiddleButton) {
                    // A folder in a new tab.
                    if (!place.url)
                        root.win.newTab(place.path)
                } else if (place.url && event.button === Qt.RightButton)
                    place.menu(at.x, at.y)
                else if (place.url)
                    place.open()
                else if (event.button === Qt.RightButton)
                    root.win.placeMenu(place.path, place.pinned, at.x, at.y)
                else
                    root.win.go(place.path)
            }
        }
    }

    // A phone or camera on USB (Phones.qml), opened through kio-fuse.
    component Phone: Rectangle {
        id: phoneItem
        required property var phone
        readonly property string url: root.phoneUrl(phone)
        readonly property bool selected: root.activeUrl === url
        readonly property real total: phone.storages.reduce((sum, s) => sum + s.total, 0)
        readonly property real free: phone.storages.reduce((sum, s) => sum + s.free, 0)

        width: column.width
        height: 50
        radius: 11
        color: selected ? Theme.fill2 : phoneMouse.containsMouse ? Theme.fill : "transparent"
        border.width: selected ? 1 : 0
        border.color: Theme.line
        Accessible.role: Accessible.Button
        Accessible.name: phone.name

        IconChip {
            id: phoneChip
            x: 9
            anchors.verticalCenter: parent.verticalCenter
            color: "#64748b"
            icon: root.icons.PHONE
        }
        Text {
            id: phoneName
            anchors { left: phoneChip.right; leftMargin: 10; right: parent.right; rightMargin: 9 }
            y: 8
            elide: Text.ElideRight
            text: phoneItem.phone.name
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: 13; weight: Font.Medium }
        }
        Rectangle {
            visible: phoneItem.total > 0
            anchors { left: phoneName.left; right: phoneFree.left; rightMargin: 8 }
            y: 32
            height: 5
            radius: 3
            color: Theme.line
            Rectangle {
                width: parent.width * (1 - phoneItem.free / phoneItem.total)
                height: parent.height
                radius: 3
                color: Theme.accent
            }
        }
        Text {
            id: phoneFree
            anchors { right: parent.right; rightMargin: 9 }
            anchors.left: phoneItem.total > 0 ? undefined : phoneName.left
            y: 27
            elide: Text.ElideRight
            text: phoneItem.phone.storages.length ? Tr.i18nc("free space of a drive", "%1 free", root.win.sizeText(phoneItem.free))
                : Tr.i18n("Unlock the phone")
            color: Theme.sub
            font { family: Theme.font; pixelSize: 11; weight: Font.Medium }
        }
        MouseArea {
            id: phoneMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.win.connectTo(phoneItem.url, false)
        }
    }

    component Drive: Rectangle {
        id: item
        required property var drive
        readonly property bool selected: !!drive.mount && root.active === drive.mount && !root.activeUrl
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
        // Encrypted: a padlock where the meter of a mounted drive is.
        Icon {
            visible: !!item.drive.encryption && item.drive.mount === ""
            x: name.x
            y: 27
            width: 14
            height: 14
            path: "M7 11V8a5 5 0 0 1 10 0v3M5.5 11h13v9.5h-13zM12 15v2"
            color: Theme.sub
        }
        Text {
            id: freeText
            anchors { right: parent.right; rightMargin: 9 }
            y: 27
            // Never over the padlock: a longer translation is elided.
            width: Math.min(implicitWidth, parent.width - name.x - 9 - (item.drive.encryption && !item.drive.mount ? 19 : 0))
            elide: Text.ElideRight
            text: item.drive.mount ? Tr.i18nc("free space of a drive", "%1 free", root.win.sizeText(item.drive.free))
                : item.drive.locked ? Tr.i18nc("an encrypted drive not unlocked yet", "Locked, click to open")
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
