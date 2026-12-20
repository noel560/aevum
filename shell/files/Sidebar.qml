import QtQuick
import ".."
import "../settings"
import "files.js" as Files

// Places, pinned folders and drives (.side in the design).
Flickable {
    id: root

    required property var win

    readonly property var icons: ({
        HOME: Icons.house,
        DESKTOP: Icons.monitor,
        DOCUMENTS: Icons.fileText,
        DOWNLOAD: Icons.download,
        PICTURES: Icons.image,
        MUSIC: Icons.music,
        VIDEOS: Icons.video,
        TRASH: Icons.trash2,
        PIN: Icons.pin,
        DRIVE: Icons.hardDrive,
        USB: Icons.usb,
        PHONE: Icons.smartphone,
        SERVER: Icons.server,
        NETWORK: Icons.globe,
        PLUS: Icons.plus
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
            path: Icons.lock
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
            path: Icons.eject
            label: Tr.i18n("Remove safely")
            onClicked: root.win.drives.eject(item.drive)
        }
    }
}
