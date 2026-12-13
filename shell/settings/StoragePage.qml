import QtQuick
import Quickshell
import ".."

// Storage: what fills the disk, and what can be freed.
Page {
    id: page

    targets: ({ usage: usageSection, emptyTrash: freeSection, downloads: freeSection })

    property alias data: storage
    readonly property string free: storage.sizes.rootFree
        ? Tr.i18nc("%1 is a size", "%1 free", Units.size(storage.sizes.homeSize ? storage.sizes.homeFree : storage.sizes.rootFree)) : ""
    // The list of apps arrives after Settings has started: opened straight on this page, it is
    // still empty when the page appears.
    readonly property var appIds: Apps.list.map(e => e.id)
    onAppIdsChanged: if (visible) packages.load(appIds)
    onVisibleChanged: if (visible) { storage.failed = false; storage.load(); packages.load(appIds) }
    Component.onCompleted: storage.loadDisks()

    StorageData { id: storage }
    Packages { id: packages }

    // Installed size of the packages of the launcher's apps, each once.
    readonly property real appBytes: Object.values(packages.owners)
        .filter((o, i, all) => all.findIndex(p => p.pkg === o.pkg) === i)
        .reduce((sum, o) => sum + o.size, 0)

    readonly property var disks: {
        const s = storage.sizes
        if (!s.rootSize || !storage.measured || !packages.loaded)
            return []
        const separate = s.homeSize > 0
        const media = (s.pictures ?? 0) + (s.videos ?? 0)
        const personal = [
            { name: Tr.i18n("Pictures and videos"), color: "#f07b12", bytes: media },
            { name: Tr.i18n("Other files of yours"), color: "#8b5cf6", bytes: (s.home ?? 0) - media }
        ]
        const system = [
            { name: Tr.i18nc("storage used by", "System"), color: "#64748b",
              bytes: s.rootUsed - appBytes - (separate ? 0 : s.home ?? 0) },
            { name: Tr.i18nc("storage used by", "Applications"), color: "#4f6bed", bytes: appBytes }
        ]
        const disk = (title, size, used, parts) => ({ title: title, size: size, used: used,
            parts: parts.map(p => Object.assign(p, { bytes: Math.max(0, p.bytes) })) })
        return separate
            ? [disk(Tr.i18n("System disk"), s.rootSize, s.rootUsed, system),
               disk(Tr.i18n("Your files"), s.homeSize, s.homeUsed, personal)]
            : [disk("", s.rootSize, s.rootUsed, system.concat(personal))]
    }

    function askEmpty() {
        Confirm.ask({ title: Tr.i18n("Empty the Trash?"),
            text: Tr.i18n("What is in it (%1) will be deleted for good.", Units.size(storage.sizes.trash)),
            button: Tr.i18nc("button: empty the trash", "Empty"), danger: true,
            accept: () => storage.emptyTrash() })
    }

    Section {
        id: usageSection
        width: parent.width

        Column {
            width: parent.width
            spacing: 10

            Card {
                width: parent.width
                visible: !page.disks.length
                Text {
                    width: parent.width
                    height: 44
                    verticalAlignment: Text.AlignVCenter
                    text: Tr.i18n("Calculating…")
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: Theme.fontSize }
                }
            }

            Repeater {
                model: page.disks

                Card {
                    id: disk
                    required property var modelData
                    width: parent.width

                    Column {
                        width: parent.width
                        topPadding: 6
                        bottomPadding: 6
                        spacing: 10

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: (disk.modelData.title ? disk.modelData.title + " · " : "")
                                + Tr.i18nc("%1 and %2 are sizes", "%1 used of %2",
                                           Units.size(disk.modelData.used), Units.size(disk.modelData.size))
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                        }
                        // The used share of each part; what is left is free.
                        Rectangle {
                            id: meter
                            width: parent.width
                            height: 14
                            radius: 7
                            color: Theme.line
                            Row {
                                Repeater {
                                    model: disk.modelData.parts
                                    Rectangle {
                                        required property var modelData
                                        required property int index
                                        width: meter.width * modelData.bytes / disk.modelData.size
                                        height: meter.height
                                        color: modelData.color
                                        topLeftRadius: index === 0 ? 7 : 0
                                        bottomLeftRadius: index === 0 ? 7 : 0
                                    }
                                }
                            }
                        }
                        Flow {
                            width: parent.width
                            spacing: 14
                            Repeater {
                                model: disk.modelData.parts
                                Row {
                                    id: legend
                                    required property var modelData
                                    spacing: 6
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 9
                                        height: 9
                                        radius: 4.5
                                        color: legend.modelData.color
                                    }
                                    Text {
                                        text: legend.modelData.name + " " + Units.size(legend.modelData.bytes)
                                        color: Theme.sub
                                        font { family: Theme.font; pixelSize: 12 }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Section {
        id: freeSection
        width: parent.width
        title: Tr.i18n("Free up space")
        note: storage.failed ? Tr.i18n("Not everything could be deleted.") : ""

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Trash")
                detail: !storage.measured ? Tr.i18n("Calculating…")
                    : storage.sizes.trashed ? Units.size(storage.sizes.trash) : Tr.i18nc("the trash", "Empty.")
                TextButton {
                    outlined: true
                    enabled: storage.sizes.trashed > 0 && !storage.emptying
                    text: Tr.i18nc("button: empty the trash", "Empty")
                    onClicked: page.askEmpty()
                }
            }
            SettingRow {
                visible: storage.downloads !== ""
                text: Tr.i18n("Downloads")
                detail: storage.measured ? Units.size(storage.sizes.downloaded) : Tr.i18n("Calculating…")
                TextButton {
                    outlined: true
                    text: Tr.i18nc("button: look through the downloads", "Review")
                    onClicked: Quickshell.execDetached(["kstart", "dolphin", storage.downloads])
                }
            }
        }
    }
}
