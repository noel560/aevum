import QtQuick
import Quickshell
import ".."

// The installed applications with their size, and removing them: the system's packages
// (Packages.qml) and the apps from the Store (FlatpakApps.qml).
Page {
    id: page

    targets: ({ uninstall: section })

    readonly property var apps: Apps.list.filter(e => e.id !== SettingsApp.appId)
    onAppsChanged: if (visible) reload()
    onVisibleChanged: if (visible) { packages.failed = ""; reload() }

    function reload() {
        packages.load(apps.map(e => e.id))
        flatpaks.load()
    }

    // The Store, if it is installed.
    readonly property var store: {
        DesktopEntries.applications.values
        return DesktopEntries.byId("org.aevum.store")
    }

    FlatpakApps {
        id: flatpaks
        onRemovingChanged: if (!removing) page.reload()
    }

    Packages {
        id: packages
        onRemovingChanged: if (!removing) page.reload()
    }

    function askRemove(entry) {
        // A package of the system wins: then the entry is that one's.
        const flatpak = packages.owners[entry.id] ? null : flatpaks.apps[entry.id]
        if (flatpak) {
            Confirm.ask({ title: Tr.i18n("Remove %1?", Apps.nameOf(entry)),
                text: Tr.i18n("The app is removed from the computer. Your own files and its settings stay."),
                button: Tr.i18nc("button: remove an application", "Remove"), danger: true,
                accept: () => flatpaks.remove(flatpak.app) })
            return
        }
        const pkg = packages.owners[entry.id].pkg
        packages.preview(pkg, taken => {
            // One package can bring several applications.
            const gone = page.apps.filter(e => taken.some(p => p.name === packages.owners[e.id]?.pkg))
                .map(e => Apps.nameOf(e))
            const size = Units.size(taken.reduce((sum, p) => sum + p.size, 0))
            Confirm.ask({ title: Tr.i18n("Remove %1?", Apps.nameOf(entry)),
                text: [gone.length > 1 ? Tr.i18n("These go with it: %1.", gone.join(", ")) : "",
                       Tr.i18n("Frees %1. Packages: %2", size, taken.map(p => p.name).join(", "))]
                    .filter(t => t).join("\n\n"),
                button: Tr.i18nc("button: remove an application", "Remove"), danger: true,
                accept: () => packages.remove(pkg) })
        })
    }

    Section {
        id: section
        width: parent.width
        note: packages.failed || flatpaks.failed

        Card {
            width: parent.width
            visible: packages.loaded

            Repeater {
                model: page.apps

                Item {
                    id: row
                    required property var modelData
                    readonly property var owner: packages.owners[modelData.id] ?? null
                    readonly property var flatpak: owner ? null : flatpaks.apps[modelData.id] ?? null
                    readonly property bool removable: flatpak !== null || packages.removable(modelData.id)

                    width: parent.width
                    height: 50

                    Image {
                        id: icon
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        height: 30
                        source: Apps.iconSource(row.modelData.id)
                        sourceSize: Qt.size(60, 60)
                        mipmap: true
                    }
                    Column {
                        anchors { left: icon.right; leftMargin: 10; right: remove.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: Apps.nameOf(row.modelData)
                            textFormat: Text.PlainText
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                        }
                        Text {
                            visible: text !== ""
                            width: parent.width
                            elide: Text.ElideRight
                            text: row.flatpak ? Units.size(row.flatpak.size) : !row.owner ? "" : row.removable ? Units.size(row.owner.size)
                                : Tr.i18nc("%1 is a size", "%1 · part of the system", Units.size(row.owner.size))
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: 12 }
                        }
                    }
                    TextButton {
                        id: remove
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        visible: row.removable
                        enabled: !packages.removing && !flatpaks.removing
                        outlined: true
                        text: (row.owner && packages.removing === row.owner.pkg)
                              || (row.flatpak && flatpaks.removing === row.flatpak.app) ? Tr.i18n("Removing…")
                            : Tr.i18nc("button: remove an application", "Remove")
                        activeFocusOnTab: true
                        Keys.onReturnPressed: page.askRemove(row.modelData)
                        onClicked: page.askRemove(row.modelData)
                    }
                }
            }
        }
    }

    TextButton {
        visible: page.store !== null
        x: 14
        outlined: true
        text: Tr.i18nc("name of the app store", "Store")
        activeFocusOnTab: true
        Keys.onReturnPressed: clicked()
        onClicked: Quickshell.execDetached(["kstart", "--application", page.store.id])
    }
}
