import QtQuick
import Quickshell.Bluetooth
import Quickshell
import Quickshell.Io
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

    heading: current === "backups" ? Tr.i18n("Go back to an earlier state") : pageName(current)
    page: current
    history: History { id: visited; entries: ["home"] }

    // In the order of the sidebar and the home page. Only pages that work are listed.
    readonly property var pages: [
        { id: "home", name: Tr.i18nc("start page of the settings", "Home"), color: "#1677ff", category: "", note: "",
          icon: Icons.house },
        { id: "wifi", name: "Wi-Fi", color: "#1677ff", category: network,
          note: Net.active?.name ?? (Net.wifiOn && !Net.blocked ? Tr.i18n("Not connected") : Tr.i18n("Off")),
          icon: Icons.wifi },
        { id: "bluetooth", name: "Bluetooth", color: "#1677ff", category: network, note: bluetoothNote,
          icon: Icons.bluetooth },
        { id: "appearance", name: Tr.i18n("Appearance"), color: "#2b3148", category: personal,
          note: Tr.i18n("Theme, windows"), icon: Icons.palette },
        { id: "wallpaper", name: Tr.i18n("Wallpaper"), color: "#12a5b8", category: personal,
          note: Tr.i18n("Picture on the desktop"),
          icon: Icons.image },
        { id: "lock", name: Tr.i18n("Lock screen"), color: "#3d6fd9", category: personal,
          note: Tr.i18n("Clock, background"), icon: Icons.lock },
        { id: "desktop", name: Tr.i18n("Desktop & Layout"), color: "#5b50d6", category: personal,
          note: Tr.i18n("Dock, taskbar, top bar"), icon: SettingsApp.dockIcon },
        { id: "music", name: Tr.i18n("Music player"), color: "#c2410c", category: personal,
          note: Tr.i18n("Where it sits, what it shows"), icon: Icons.music },
        { id: "update", name: Tr.i18nc("settings page: system update", "Update"), color: "#12a594", category: system,
          note: updates.attention ? Tr.i18n("Waiting for you") : Tr.i18n("System updates, backups"),
          icon: Icons.refreshCw },
        { id: "display", name: Tr.i18nc("settings page: screen", "Display"), color: "#0a8fd6", category: system,
          note: Tr.i18n("Resolution, colors"),
          icon: Icons.monitor },
        { id: "sound", name: Tr.i18nc("settings page: audio", "Sound"), color: "#e5467e", category: system,
          note: Tr.i18n("Speakers, microphone"),
          icon: Icons.volume2 },
        { id: "energy", name: Tr.i18nc("settings page: power", "Energy"), color: "#f07b12", category: system,
          note: Battery.available ? Tr.i18n("Battery: %1%", Battery.percent) : Tr.i18n("Sleep, screen"),
          icon: Icons.battery },
        { id: "notifications", name: Tr.i18n("Notifications"), color: "#e5484d", category: system,
          note: Tr.i18n("What can pop up"), icon: Icons.bell },
        { id: "storage", name: Tr.i18n("Storage"), color: "#64748b", category: system, note: storage.free,
          icon: Icons.database },
        { id: "apps", name: Tr.i18n("Applications"), color: "#4f6bed", category: applications,
          note: Tr.i18n("Installed programs"),
          icon: Icons.layoutGrid },
        { id: "defaults", name: Tr.i18n("Default applications"), color: "#7c5cff", category: applications,
          note: Tr.i18n("What opens with what"),
          icon: Icons.externalLink },
        { id: "mouse", name: Tr.i18n("Mouse & touchpad"), color: "#0f9f8c", category: other,
          note: Tr.i18n("Speed, scrolling"),
          icon: Icons.mouse },
        { id: "language", name: Tr.i18n("Language & keyboard"), color: "#0e8f7e", category: other,
          note: Tr.i18n("Keyboard layouts"),
          icon: Icons.languages },
        { id: "shortcuts", name: Tr.i18n("Keyboard shortcuts"), color: "#b0621c", category: other,
          note: Tr.i18n("Keys, own commands"),
          icon: Icons.keyboard },
        { id: "datetime", name: Tr.i18n("Date & time"), color: "#8b5cf6", category: other,
          note: Tr.i18n("Clock, time zone"),
          icon: Icons.clock },
        { id: "accounts", name: Tr.i18n("Accounts"), color: "#2563eb", category: other, note: Account.name,
          icon: Icons.user },
        { id: "about", name: Tr.i18n("About"), color: "#7b859c", category: other,
          note: Tr.i18n("This computer"), icon: Icons.info }
    ].filter(p => (p.id !== "wifi" || Net.wifi !== null)
              && (p.id !== "bluetooth" || Bluetooth.defaultAdapter !== null)
              && (p.id !== "lock" || lockInstalled)
              && (p.id !== "update" || updates.available)
              && (p.id !== "mouse" || mouse.settings.available)
              && (p.id !== "shortcuts" || shortcuts.available))
    // The page is there only if the installed lock screen reads its settings; the same for the
    // login screen's part (an older install would ignore them).
    property bool lockInstalled: false
    property bool loginInstalled: false
    Process {
        running: true
        command: ["sh", "-c",
            'grep -qs lock.conf "${AEVUM_LOCK_DIR:-/usr/local/share/aevum/lock}/contents/lockscreen/LockScreen.qml" "${AEVUM_LOCK_DIR:-/usr/share/aevum/lock}/contents/lockscreen/LockScreen.qml" && echo lock; '
            + 'grep -q lock.conf "${AEVUM_LOGIN_DIR:-/usr/share/sddm/themes/aevum}/Main.qml" 2>/dev/null && echo login; true']
        stdout: StdioCollector {
            onStreamFinished: {
                window.lockInstalled = text.includes("lock")
                window.loginInstalled = text.includes("login")
            }
        }
    }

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
    // The list of backups is a view of the Update page, with no place in the sidebar.
    readonly property string section: current === "backups" ? "update" : current

    function pageOf(id) { return pages.find(p => p.id === id) }
    function pageName(id) { return pageOf(id)?.name ?? "" }
    // A page can go away with its hardware (a Wi-Fi adapter).
    onPagesChanged: if (current && !pageOf(section)) visited.go("home")

    UpdateData {
        id: updates
        shown: window.section === "update"
    }

    SearchIndex {
        id: index
        hasUpdate: updates.available
        hasScreens: display.screensAvailable
        hasSeveralScreens: display.severalScreens
        hasHdr: display.hdrAvailable
        hasProfile: display.profileAvailable
        hasSaturation: display.saturationAvailable
        hasButtons: appearance.buttonsAvailable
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
        hasLock: window.lockInstalled
        hasLogin: window.loginInstalled
        hasMouse: mouse.settings.mice.length > 0
        hasTouchpad: mouse.settings.touchpads.length > 0
    }
    readonly property var results: index.find(field.text, pageName)

    readonly property var views: ({ update: updatePage, backups: backupsPage, home: home, wifi: wifi, bluetooth: bluetooth, appearance: appearance, wallpaper: wallpaper, lock: lockPage, desktop: desktop, music: music,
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

    // A page asked for before it is known whether there is an Update page.
    property string wanted: ""
    Connections {
        target: SystemUpdate
        function onKnownChanged() { window.show(window.wanted) }
    }

    function show(id) {
        if (!SystemUpdate.known && (id === "update" || id === "backups")) {
            wanted = id
            return
        }
        if (views[id] && pageOf(id) || id === "backups" && updates.available)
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
                    selected: !list.searching && entry.modelData.id === window.section
                    dot: entry.from.id === "update" && updates.attention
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
    LockPage {
        id: lockPage
        anchors.fill: parent
        visible: window.current === "lock"
        hasLogin: window.loginInstalled
        onWallpaperRequested: window.show("wallpaper")
    }
    DesktopPage { id: desktop; anchors.fill: parent; visible: window.current === "desktop" }
    MusicPage { id: music; anchors.fill: parent; visible: window.current === "music" }
    UpdatePage {
        id: updatePage
        anchors.fill: parent
        visible: window.current === "update"
        data: updates
        onBackupsRequested: visited.go("backups")
        onStorageRequested: window.show("storage")
    }
    BackupsPage {
        id: backupsPage
        anchors.fill: parent
        visible: window.current === "backups"
        data: updates
        onPicked: backup => {
            visited.go("update")
            Qt.callLater(updatePage.askRestore, backup)
        }
    }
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
