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
        { id: "desktop", name: Tr.i18n("Desktop & Dock"), color: "#5b50d6", ready: true, icon: SettingsApp.dockIcon },
        { id: "display", name: Tr.i18nc("settings page: screen", "Display"), color: "#12a5b8", ready: true, icon: "M5 5h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM9 20h6M12 17v3" },
        { id: "sound", name: Tr.i18nc("settings page: audio", "Sound"), color: "#e5467e", ready: true, icon: "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10" },
        { id: "language", name: Tr.i18n("Language & keyboard"), color: "#0e8f7e", ready: true, icon: "M4 6h16a1.5 1.5 0 0 1 1.5 1.5v9A1.5 1.5 0 0 1 20 18H4a1.5 1.5 0 0 1-1.5-1.5v-9A1.5 1.5 0 0 1 4 6zM6 10h.01M10 10h.01M14 10h.01M18 10h.01M8 14h8" },
        { id: "power", name: Tr.i18nc("settings page: energy saving", "Power"), color: "#f07b12", icon: "M13 3L5.5 13.5H11L10 21l8-10.5h-5.5z" },
        { id: "updates", name: Tr.i18n("Updates"), color: "#1f9d55", icon: "M19 8a8 8 0 1 0 1 6M20 4v5h-5" },
        { id: "about", name: Tr.i18n("About"), color: "#7b859c", ready: true, icon: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 11v5M12 8h.01" }
    ]
    property string current: "appearance"

    function pageName(id) { return pages.find(p => p.id === id).name }

    // Search lists only settings that work.
    readonly property var settings: [
        { id: "dockHide", page: "desktop", title: Tr.i18n("Hide the dock automatically"),
          words: Tr.i18nc("search keywords", "dock taskbar auto hide always show panel") },
        { id: "dockSize", page: "desktop", title: Tr.i18n("Dock size"),
          words: Tr.i18nc("search keywords", "dock taskbar icon size big small") },
        { id: "magnify", page: "desktop", title: Tr.i18n("Magnification on the dock"),
          words: Tr.i18nc("search keywords", "dock zoom animation hover enlarge") },
        { id: "trash", page: "desktop", title: Tr.i18n("Trash on the dock"),
          words: Tr.i18nc("search keywords", "trash recycle bin dock icon") },
        { id: "pinned", page: "desktop", title: Tr.i18n("Pinned applications"),
          words: Tr.i18nc("search keywords", "pin dock taskbar shortcut order add remove app program") },
        { id: "seconds", page: "desktop", title: Tr.i18n("Seconds on the clock"),
          words: Tr.i18nc("search keywords", "clock time seconds top bar taskbar") },
        { id: "mode", page: "appearance", title: Tr.i18n("Light or dark mode"),
          words: Tr.i18nc("search keywords", "theme dark light mode appearance personalize color night") },
        { id: "wallpaper", page: "appearance", title: Tr.i18n("Wallpaper"),
          words: Tr.i18nc("search keywords", "background desktop picture photo personalize wallpaper lock screen") }
    ].concat(display.screensAvailable ? [
        { id: "resolution", page: "display", title: Tr.i18n("Resolution"),
          words: Tr.i18nc("search keywords", "screen display monitor resolution pixels size") },
        { id: "refresh", page: "display", title: Tr.i18n("Refresh rate"),
          words: Tr.i18nc("search keywords", "screen display monitor hertz frequency smooth") },
        { id: "scale", page: "display", title: Tr.i18nc("size of text and controls on the screen", "Scaling"),
          words: Tr.i18nc("search keywords", "screen display scale zoom text size bigger smaller larger") }
    ] : [], Backlight.available ? [
        { id: "brightness", page: "display", title: Tr.i18n("Brightness"),
          words: Tr.i18nc("search keywords", "screen display brightness backlight light dim") }
    ] : [], NightLight.available ? [
        { id: "nightLight", page: "display", title: Tr.i18n("Night light"),
          words: Tr.i18nc("search keywords", "screen night light warm colors blue evening eyes") }
    ] : [], display.saturationAvailable ? [
        { id: "saturation", page: "display", title: Tr.i18n("Saturation"),
          words: Tr.i18nc("search keywords", "screen display monitor color vivid vibrance saturation") }
    ] : [], appearance.buttonsAvailable ? [
        { id: "buttons", page: "appearance", title: Tr.i18n("Window button side"),
          words: Tr.i18nc("search keywords", "close minimize maximize button title bar left right window personalize") }
    ] : [], sound.outputs.length ? [
        { id: "output", page: "sound", title: Tr.i18n("Sound output"),
          words: Tr.i18nc("search keywords", "audio sound speaker headphones volume mute output device") }
    ] : [], sound.inputs.length ? [
        { id: "input", page: "sound", title: Tr.i18n("Microphone"),
          words: Tr.i18nc("search keywords", "audio sound microphone recording volume mute input device") }
    ] : [], language.languageAvailable ? [
        { id: "language", page: "language", title: Tr.i18nc("setting: language of the system", "Language"),
          words: Tr.i18nc("search keywords", "language translation english hungarian region locale") }
    ] : [], [
        { id: "layouts", page: "language", title: Tr.i18n("Keyboard layouts"),
          words: Tr.i18nc("search keywords", "keyboard layout input language typing qwerty qwertz") },
        { id: "computer", page: "about", title: Tr.i18n("About this computer"),
          words: Tr.i18nc("search keywords", "processor memory graphics storage disk version kernel computer name information") }
    ])

    readonly property var results: {
        const q = Apps.fold(search.text).trim()
        if (!q)
            return []
        const ranked = [[], []]
        for (const item of window.settings) {
            const rank = Apps.rank(q, item.title, item.words + " " + window.pageName(item.page))
            if (rank >= 0)
                ranked[rank].push(item)
        }
        return ranked[0].concat(ranked[1])
    }

    readonly property var views: ({ appearance: appearance, desktop: desktop, display: display, sound: sound, language: language, about: about })

    function openSetting(id) {
        const found = settings.find(item => item.id === id)
        current = found.page
        views[found.page].reveal(id)
    }

    function show(id) {
        if (views[id])
            current = id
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
                // A search result has the look of its page.
                readonly property var from: modelData.page ? window.pages.find(p => p.id === modelData.page) : modelData
                chipColor: from.color
                icon: from.icon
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
            text: window.pageName(window.current)
            color: Theme.txt
            font { family: Theme.font; pixelSize: 21; weight: Font.Bold }
        }

        Item {
            anchors { left: parent.left; right: parent.right; top: heading.bottom; bottom: parent.bottom }

            AppearancePage { id: appearance; anchors.fill: parent; visible: window.current === "appearance" }
            DesktopPage { id: desktop; anchors.fill: parent; visible: window.current === "desktop" }
            DisplayPage { id: display; anchors.fill: parent; visible: window.current === "display" }
            SoundPage { id: sound; anchors.fill: parent; visible: window.current === "sound" }
            LanguagePage { id: language; anchors.fill: parent; visible: window.current === "language" }
            AboutPage { id: about; anchors.fill: parent; visible: window.current === "about" }
        }
    }
}
