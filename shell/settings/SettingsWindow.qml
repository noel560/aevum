import QtQuick
import Quickshell
import ".."

// Sidebar with search and the selected page. The title bar comes from KWin, as for every window.
FloatingWindow {
    id: window

    title: Tr.i18nc("name of the system settings app", "Settings")
    implicitWidth: 920
    implicitHeight: 620
    minimumSize: Qt.size(680, 440)
    color: palette.window
    onClosed: Qt.quit()

    SystemPalette { id: palette }

    // Pages not yet made (ready: false) are shown but cannot be opened.
    readonly property var pages: [
        { id: "wifi", name: "Wi-Fi", color: "#1677ff", icon: "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0M12 19.5h.01" },
        { id: "bluetooth", name: "Bluetooth", color: "#1677ff", icon: "M7 8l10 8-5 4V4l5 4L7 16" },
        { id: "appearance", name: Tr.i18n("Appearance"), color: "#2b3148", ready: true, icon: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16M12 8h6M12 12h8M12 16h6" },
        { id: "desktop", name: Tr.i18n("Desktop & Dock"), color: "#5b50d6", icon: "M6.5 5h11a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3h-11a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3zM8 15.5h8" },
        { id: "display", name: Tr.i18nc("settings page: screen", "Display"), color: "#12a5b8", icon: "M5 5h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM9 20h6M12 17v3" },
        { id: "sound", name: Tr.i18nc("settings page: audio", "Sound"), color: "#e5467e", icon: "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10" },
        { id: "power", name: Tr.i18nc("settings page: energy saving", "Power"), color: "#f07b12", icon: "M13 3L5.5 13.5H11L10 21l8-10.5h-5.5z" },
        { id: "updates", name: Tr.i18n("Updates"), color: "#1f9d55", icon: "M19 8a8 8 0 1 0 1 6M20 4v5h-5" },
        { id: "about", name: Tr.i18n("About"), color: "#7b859c", icon: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 11v5M12 8h.01" }
    ]
    property string current: "appearance"

    // Search lists only settings that work.
    readonly property var settings: [
        { id: "mode", title: Tr.i18n("Light or dark mode"),
          words: Tr.i18nc("search keywords", "theme dark light mode appearance personalize color night") },
        { id: "wallpaper", title: Tr.i18n("Wallpaper"),
          words: Tr.i18nc("search keywords", "background desktop picture photo personalize wallpaper lock screen") }
    ].concat(appearance.buttonsAvailable ? [
        { id: "buttons", title: Tr.i18n("Window button side"),
          words: Tr.i18nc("search keywords", "close minimize maximize button title bar left right window personalize") }
    ] : [])

    readonly property var results: {
        const q = Apps.fold(search.text).trim()
        if (!q)
            return []
        const ranked = [[], []]
        for (const item of window.settings) {
            const rank = Apps.rank(q, item.title, item.words + " " + Tr.i18n("Appearance"))
            if (rank >= 0)
                ranked[rank].push(item)
        }
        return ranked[0].concat(ranked[1])
    }

    function openSetting(id) {
        current = "appearance"
        appearance.reveal(id)
    }

    Shortcut { sequences: [StandardKey.Find]; onActivated: search.focusInput() }

    Rectangle {
        id: side
        x: 8
        y: 8
        width: 236
        height: parent.height - 16
        radius: 19
        color: Theme.dark ? Theme.fill : Qt.rgba(1, 1, 1, .6)
        border.width: 1
        border.color: Theme.line

        SearchField {
            id: search
            x: 10
            y: 10
            width: parent.width - 20
            onAccepted: if (window.results.length) window.openSetting(window.results[0].id)
        }

        ListView {
            id: list
            readonly property bool searching: search.text !== ""
            anchors { left: parent.left; right: parent.right; top: search.bottom; bottom: parent.bottom }
            anchors.margins: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 2
            model: searching ? window.results : window.pages

            delegate: SidebarItem {
                required property var modelData
                width: list.width
                text: modelData.title ?? modelData.name
                chipColor: modelData.color ?? "#2b3148"
                icon: modelData.icon ?? window.pages[2].icon
                ready: list.searching || modelData.ready === true
                selected: !list.searching && modelData.id === window.current
                onClicked: list.searching ? window.openSetting(modelData.id) : window.current = modelData.id
            }

            Text {
                visible: list.searching && !window.results.length
                width: list.width
                topPadding: 8
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: Tr.i18n("No such setting.")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
        }
    }

    Item {
        anchors { left: side.right; right: parent.right; top: parent.top; bottom: parent.bottom }
        anchors.margins: 8

        Text {
            id: heading
            x: 14
            height: 44
            verticalAlignment: Text.AlignVCenter
            text: window.pages.find(p => p.id === window.current).name
            color: Theme.txt
            font { family: Theme.font; pixelSize: 21; weight: Font.Bold }
        }

        AppearancePage {
            id: appearance
            anchors { left: parent.left; right: parent.right; top: heading.bottom; bottom: parent.bottom }
        }
    }
}
