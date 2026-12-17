import QtQuick
import Quickshell.Bluetooth
import Quickshell
import Quickshell.Wayland
import ".."

// Sidebar with search and the selected page, in the window of our apps.
AppWindow {
    id: window

    title: Tr.i18nc("name of the system settings app", "Settings")
    implicitWidth: 940
    implicitHeight: 620
    minimumSize: Qt.size(680, 440)
    onClosed: quit()
    onCloseRequested: quit()
    function quit() {
        bluetooth.leave()
        Qt.quit()
    }

    heading: pageName(current)
    page: current
    history: History { id: visited; entries: ["home"] }

    // In the order of the sidebar and the home page. Only pages that work are listed.
    readonly property var pages: [
        { id: "home", name: Tr.i18nc("start page of the settings", "Home"), color: "#1677ff", category: "", note: "",
          icon: "M4 11l8-7 8 7v8a1.5 1.5 0 0 1-1.5 1.5H15V15H9v5.5H5.5A1.5 1.5 0 0 1 4 19z" },
        { id: "wifi", name: "Wi-Fi", color: "#1677ff", category: network,
          note: Net.active?.name ?? (Net.wifiOn && !Net.blocked ? Tr.i18n("Not connected") : Tr.i18n("Off")),
          icon: "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0M12 19.5h.01" },
        { id: "bluetooth", name: "Bluetooth", color: "#1677ff", category: network, note: bluetoothNote,
          icon: "M7 8l10 8-5 4V4l5 4L7 16" },
        { id: "appearance", name: Tr.i18n("Appearance"), color: "#2b3148", category: personal,
          note: Tr.i18n("Theme, windows"), icon: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16M12 8h6M12 12h8M12 16h6" },
        { id: "wallpaper", name: Tr.i18n("Wallpaper"), color: "#12a5b8", category: personal,
          note: Tr.i18n("Picture on the desktop"),
          icon: "M7 5h10a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3zM9 8.5a1.5 1.5 0 1 0 0 3a1.5 1.5 0 1 0 0-3zM5 18l5-5 3 3 3-3 4 4" },
        { id: "desktop", name: Tr.i18n("Desktop & Layout"), color: "#5b50d6", category: personal,
          note: Tr.i18n("Dock, taskbar, top bar"), icon: SettingsApp.dockIcon },
        { id: "display", name: Tr.i18nc("settings page: screen", "Display"), color: "#0a8fd6", category: system,
          note: Tr.i18n("Resolution, colors"),
          icon: "M5.5 5h13A2.5 2.5 0 0 1 21 7.5v7a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 14.5v-7A2.5 2.5 0 0 1 5.5 5zM9 20h6M12 17v3" },
        { id: "sound", name: Tr.i18nc("settings page: audio", "Sound"), color: "#e5467e", category: system,
          note: Tr.i18n("Speakers, microphone"),
          icon: "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10" },
        { id: "energy", name: Tr.i18nc("settings page: power", "Energy"), color: "#f07b12", category: system,
          note: Battery.available ? Tr.i18n("Battery: %1%", Battery.percent) : Tr.i18n("Sleep, screen"),
          icon: "M5.5 7.5h11A2.5 2.5 0 0 1 19 10v4a2.5 2.5 0 0 1-2.5 2.5h-11A2.5 2.5 0 0 1 3 14v-4a2.5 2.5 0 0 1 2.5-2.5zM21 10.5v3M6.5 10.5v3M9.5 10.5v3" },
        { id: "notifications", name: Tr.i18n("Notifications"), color: "#e5484d", category: system,
          note: Tr.i18n("What can pop up"), icon: "M6 16v-5a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4" },
        { id: "storage", name: Tr.i18n("Storage"), color: "#64748b", category: system, note: storage.free,
          icon: "M5 6c0-1.4 3.1-2.5 7-2.5s7 1.100 7 2.500-3.100 2.500-7 2.500S5 7.400 5 6zM5 6v12c0 1.400 3.100 2.500 7 2.500s7-1.100 7-2.500V6M5 12c0 1.400 3.100 2.500 7 2.500s7-1.100 7-2.500" },
        { id: "apps", name: Tr.i18n("Applications"), color: "#4f6bed", category: applications,
          note: Tr.i18n("Installed programs"),
          icon: "M5 5h5v5H5zM14 5h5v5h-5zM5 14h5v5H5zM14 14h5v5h-5z" },
        { id: "defaults", name: Tr.i18n("Default applications"), color: "#7c5cff", category: applications,
          note: Tr.i18n("What opens with what"),
          icon: "M14 5h5v5M19 5l-8 8M17 14v3.5a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 5 17.500v-9A1.5 1.5 0 0 1 6.500 7H10" },
        { id: "mouse", name: Tr.i18n("Mouse & touchpad"), color: "#0f9f8c", category: other,
          note: Tr.i18n("Speed, scrolling"),
          icon: "M12 3.5a5.5 5.5 0 0 1 5.5 5.5v6a5.5 5.5 0 0 1-11 0V9A5.5 5.5 0 0 1 12 3.5zM12 7v3.5" },
        { id: "language", name: Tr.i18n("Language & keyboard"), color: "#0e8f7e", category: other,
          note: Tr.i18n("Keyboard layouts"),
          icon: "M5 6h14a2.5 2.5 0 0 1 2.5 2.5v7A2.5 2.5 0 0 1 19 18H5a2.5 2.5 0 0 1-2.5-2.5v-7A2.5 2.5 0 0 1 5 6zM6 10h.01M10 10h.01M14 10h.01M18 10h.01M8 14h8" },
        { id: "shortcuts", name: Tr.i18n("Keyboard shortcuts"), color: "#b0621c", category: other,
          note: Tr.i18n("Keys, own commands"),
          icon: "M9 9h6v6H9zM9 9H7a2.5 2.5 0 1 1 2-2.5zM15 9V6.5A2.5 2.5 0 1 1 17 9zM15 15h2a2.5 2.5 0 1 1-2 2.5zM9 15v2.5A2.5 2.5 0 1 1 7 15z" },
        { id: "datetime", name: Tr.i18n("Date & time"), color: "#8b5cf6", category: other,
          note: Tr.i18n("Clock, time zone"),
          icon: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 7.5V12l3 2" },
        { id: "accounts", name: Tr.i18n("Accounts"), color: "#2563eb", category: other, note: Account.name,
          icon: "M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0-8zM4.5 20a7.5 7.5 0 0 1 15 0" },
        { id: "about", name: Tr.i18n("About"), color: "#7b859c", category: other,
          note: Tr.i18n("This computer"), icon: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 11v5M12 8h.01" }
    ].filter(p => (p.id !== "wifi" || Net.wifi !== null)
              && (p.id !== "bluetooth" || Bluetooth.defaultAdapter !== null)
              && (p.id !== "mouse" || mouse.settings.available)
              && (p.id !== "shortcuts" || shortcuts.available))
    readonly property string bluetoothNote: {
        const adapter = Bluetooth.defaultAdapter
        if (!adapter?.enabled)
            return Tr.i18n("Off")
        const connected = adapter.devices.values.filter(d => d.connected)
        return connected.length ? connected.map(d => d.name).join(", ") : Tr.i18n("On")
    }
    readonly property string network: Tr.i18nc("category of settings", "Network")
    readonly property string personal: Tr.i18nc("category of settings", "Personalization")
    readonly property string system: Tr.i18nc("category of settings", "System")
    readonly property string applications: Tr.i18nc("category of settings", "Applications")
    readonly property string other: Tr.i18nc("category of settings", "Other")

    readonly property string current: visited.current

    function pageOf(id) { return pages.find(p => p.id === id) }
    function pageName(id) { return pageOf(id)?.name ?? "" }
    // A page can go away with its hardware (a Wi-Fi adapter).
    onPagesChanged: if (current && !pageOf(current)) visited.go("home")

    SearchIndex {
        id: index
        hasScreens: display.screensAvailable
        hasSeveralScreens: display.severalScreens
        hasHdr: display.hdrAvailable
        hasProfile: display.profileAvailable
        hasSaturation: display.saturationAvailable
        hasButtons: desktop.buttonsAvailable
        hasStyles: WindowLook.blur
        hasOutput: sound.outputs.length > 0
        hasInput: sound.inputs.length > 0
        hasLanguage: language.languageAvailable
        hasWifi: Net.wifi !== null
        hasBluetooth: Bluetooth.defaultAdapter !== null
        hasPairing: bluetooth.canPair
        hasShortcuts: shortcuts.available
        hasProfiles: energy.settings.profilesWork
        hasSuspend: energy.settings.canSuspend
        hasMouse: mouse.settings.mice.length > 0
        hasTouchpad: mouse.settings.touchpads.length > 0
    }
    readonly property var results: index.find(field.text, pageName)

    readonly property var views: ({ home: home, wifi: wifi, bluetooth: bluetooth, appearance: appearance, wallpaper: wallpaper, desktop: desktop,
                                    display: display, sound: sound, energy: energy,
                                    notifications: notifications, mouse: mouse,
                                    language: language,
                                    datetime: datetime, storage: storage, apps: apps, defaults: defaults,
                                    shortcuts: shortcuts, accounts: accounts, about: about })

    function openSetting(id) {
        const found = index.settings.find(item => item.id === id)
        visited.go(found.page)
        views[found.page].reveal(id)
    }

    function show(id) {
        if (views[id] && pageOf(id))
            visited.go(id)
    }

    function search(text) { field.text = text }

    Shortcut { sequences: [StandardKey.Find]; onActivated: field.focusInput() }

    // A question belongs to the page it was asked on.
    onCurrentChanged: Confirm.cancel()
    overlay: ConfirmOverlay { anchors.fill: parent; corner: window.corner }

    sidebar: Item {
        anchors.fill: parent

        SearchField {
            id: field
            x: 10
            y: 10
            width: parent.width - 20
            onAccepted: if (window.results.length) window.openSetting(window.results[0].id)
        }

        ListView {
            id: list
            readonly property bool searching: field.text.trim() !== ""
            anchors { left: parent.left; right: parent.right; top: field.bottom; bottom: parent.bottom }
            anchors.margins: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 2
            model: searching ? window.results : window.pages

            delegate: Column {
                id: entry
                required property var modelData
                required property int index
                // A search result has the look of its page.
                readonly property var from: modelData.page ? window.pageOf(modelData.page) : modelData
                // The category is named above its first page.
                readonly property bool headed: !list.searching && !!modelData.category
                    && window.pages[index - 1]?.category !== modelData.category
                width: list.width

                Text {
                    visible: entry.headed
                    leftPadding: 10
                    topPadding: 8
                    bottomPadding: 4
                    text: entry.headed ? entry.modelData.category : ""
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
                }
                SidebarItem {
                    width: parent.width
                    text: entry.modelData.title ?? entry.modelData.name
                    chipColor: entry.from.color
                    icon: entry.from.icon
                    selected: !list.searching && entry.modelData.id === window.current
                    onClicked: list.searching ? window.openSetting(entry.modelData.id) : window.show(entry.modelData.id)
                }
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

    HomePage {
        id: home
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        visible: window.current === "home"
        pages: window.pages
        onPicked: id => window.show(id)
    }
    WifiPage { id: wifi; anchors.fill: parent; visible: window.current === "wifi" }
    BluetoothPage { id: bluetooth; anchors.fill: parent; visible: window.current === "bluetooth" }
    AppearancePage { id: appearance; anchors.fill: parent; visible: window.current === "appearance" }
    WallpaperPage { id: wallpaper; anchors.fill: parent; visible: window.current === "wallpaper" }
    DesktopPage { id: desktop; anchors.fill: parent; visible: window.current === "desktop" }
    DisplayPage { id: display; anchors.fill: parent; visible: window.current === "display" }
    SoundPage { id: sound; anchors.fill: parent; visible: window.current === "sound" }
    EnergyPage { id: energy; anchors.fill: parent; visible: window.current === "energy" }
    NotificationsPage { id: notifications; anchors.fill: parent; visible: window.current === "notifications" }
    StoragePage { id: storage; anchors.fill: parent; visible: window.current === "storage" }
    AppsPage { id: apps; anchors.fill: parent; visible: window.current === "apps" }
    DefaultsPage { id: defaults; anchors.fill: parent; visible: window.current === "defaults" }
    MousePage { id: mouse; anchors.fill: parent; visible: window.current === "mouse" }
    LanguagePage { id: language; anchors.fill: parent; visible: window.current === "language" }
    ShortcutsPage { id: shortcuts; anchors.fill: parent; visible: window.current === "shortcuts" }
    DateTimePage { id: datetime; anchors.fill: parent; visible: window.current === "datetime" }
    AccountsPage { id: accounts; anchors.fill: parent; visible: window.current === "accounts" }
    AboutPage { id: about; anchors.fill: parent; visible: window.current === "about" }
}
