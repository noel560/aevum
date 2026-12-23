import QtQuick
import Quickshell
import ".."
import "../settings"

// The window: sidebar, header with the search, and the pages (design/store.html, A).
AppWindow {
    id: window

    property alias store: data
    readonly property string current: visited.current
    // "app", "category", or the whole name.
    readonly property string kind: current.split(":")[0]
    readonly property string argument: current.slice(kind.length + 1)
    // Only the icons of the sidebar in a small window.
    readonly property bool compact: width < 760
    property string toastText
    // Pages that show the catalog.
    readonly property bool browsing: ["home", "categories", "category", "search", "app"].includes(kind)

    title: Tr.i18nc("name of the app store", "Store")
    implicitWidth: 980
    implicitHeight: 680
    minimumSize: Qt.size(600, 440)
    sidebarWidth: compact ? 56 : 210

    page: current
    history: History { id: visited; entries: ["home"] }

    function go(to) { visited.go(to) }
    function setSearch(text) { field.text = text }
    property string lastWords
    // Which app's page and list the pages keep while another page is shown.
    property string appId
    property string category
    onCurrentChanged: {
        Confirm.cancel()
        shotView.close()
        // Read from `current` itself: `kind` and `argument` may not have followed it yet.
        const at = current.indexOf(":")
        const to = at < 0 ? current : current.slice(0, at)
        const what = at < 0 ? "" : current.slice(at + 1)
        if (to === "search" && !field.text)
            field.text = lastWords
        if (to === "app")
            appId = what
        else if (to === "category")
            category = what
        // Back on the search page the words stay.
        if (to !== "search" && to !== "app")
            field.text = ""
    }

    // Closed while something is being changed: the work goes on (StoreNotices.qml).
    function quit() {
        Confirm.cancel()
        if (notices.close())
            Qt.quit()
    }
    onCloseRequested: quit()
    onClosed: quit()
    // Opened again while it runs (IPC "open"), with words to search for, if any.
    function open(words) {
        if (notices.active)
            notices.show()
        if (words)
            setSearch(words)
    }

    function say(text) {
        toastText = text
        toastTime.restart()
    }
    Timer {
        id: toastTime
        interval: 6000
        onTriggered: window.toastText = ""
    }

    Store {
        id: data
        onMessage: text => window.say(text)
        Component.onCompleted: start()
    }
    StoreNotices {
        id: notices
        win: window
        store: data
    }

    Shortcut {
        sequences: [StandardKey.Find]
        // Not from behind a picture or a question.
        enabled: !shotView.open && !Confirm.request
        onActivated: field.focusInput()
    }

    tools: Item {
        anchors.fill: parent

        // Dragging by the empty part moves the window, as elsewhere in the header.
        Text {
            anchors { left: parent.left; leftMargin: 4; right: field.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            text: window.kind === "app" ? data.card(window.argument).name : window.title
            textFormat: Text.PlainText
            color: Theme.txt
            font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
        }
        SearchField {
            id: field
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: Math.min(parent.width - 90, window.compact ? 190 : 270)
            height: 32
            placeholder: window.compact ? Tr.i18n("Search") : Tr.i18n("Search the apps")
            onTextChanged: {
                if (text.trim()) {
                    window.lastWords = text
                    window.go("search")
                // Not `kind`: when leaving the page clears the field, that may still say "search",
                // and a second step back would be taken.
                } else if (window.current === "search")
                    window.history.back()
            }
        }
    }

    component Place: SidebarItem {
        required property string to
        width: parent.width
        compact: window.compact
        selected: window.current === to
        onClicked: window.go(to)
    }
    component Heading: Text {
        visible: !window.compact
        leftPadding: 10
        topPadding: 10
        bottomPadding: 4
        color: Theme.sub
        font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
    }

    sidebar: Column {
        x: 10
        y: 10
        width: parent.width - 20
        spacing: 2

        Place { to: "home"; text: Tr.i18nc("start page of the store", "Home"); icon: Icons.house; chipColor: "#1677ff" }
        Place {
            to: "categories"
            selected: window.current === to || window.kind === "category"
            text: Tr.i18n("Categories")
            icon: Icons.layoutGrid
            chipColor: "#7c5ce0"
        }
        Heading { text: Tr.i18n("On this computer") }
        Place { to: "installed"; text: Tr.i18nc("apps", "Installed"); icon: Icons.download; chipColor: "#12a594" }
        Place {
            to: "updates"
            text: Tr.i18nc("page of the store", "Updates")
            icon: Icons.refreshCw
            chipColor: "#e8852b"
            badge: data.updates.length
        }
        Heading { text: Tr.i18nc("other pages", "Other") }
        Place { to: "settings"; text: Tr.i18nc("page of the store", "Settings"); icon: Icons.settings; chipColor: "#6b7a90" }
    }

    Item {
        anchors.fill: parent

        Banner {
            id: offline
            // With a catalog the apps can still be looked at.
            visible: window.browsing && data.hasCatalog && data.offline
            anchors { left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
            icon: Icons.wifiOff
            title: Tr.i18n("No internet connection")
            text: Tr.i18n("You can look around; installing needs the internet.")
            button: Tr.i18n("Try again")
            onClicked: data.retry()
        }

        Item {
            anchors { left: parent.left; right: parent.right; top: offline.bottom; bottom: parent.bottom }
            anchors.topMargin: offline.visible ? 8 : 0

            // Without a catalog there is nothing to browse.
            EmptyState {
                anchors.fill: parent
                visible: window.browsing && !data.hasCatalog
                icon: data.refreshing ? Icons.download : data.offline ? Icons.wifiOff : Icons.triangleAlert
                title: data.refreshing ? Tr.i18n("Downloading the app list… %1%", data.refreshProgress)
                    : data.offline ? Tr.i18n("No internet connection")
                    : data.problem ? Tr.i18n("The app list could not be downloaded") : Tr.i18n("Loading…")
                text: data.refreshing ? Tr.i18n("This happens once, and takes a moment.")
                    : data.offline ? Tr.i18n("The list of apps has to be downloaded once. The installed apps work without it.")
                    : data.problem ? data.sentence(data.problem) : ""
                button: !data.refreshing && (data.problem || data.offline) ? Tr.i18n("Try again") : ""
                onClicked: data.retry()
            }

            Item {
                anchors.fill: parent
                visible: !window.browsing || data.hasCatalog

                StoreHome {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    visible: window.kind === "home"
                    store: data
                    onPicked: card => window.go("app:" + card.id)
                    onCategoryPicked: id => window.go("category:" + id)
                }
                StoreCategories {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    visible: window.kind === "categories"
                    store: data
                    onCategoryPicked: id => window.go("category:" + id)
                }
                StoreList {
                    anchors.fill: parent
                    visible: window.kind === "category"
                    store: data
                    category: window.category
                    onPicked: card => window.go("app:" + card.id)
                }
                StoreList {
                    anchors.fill: parent
                    visible: window.kind === "search"
                    store: data
                    words: field.text
                    onPicked: card => window.go("app:" + card.id)
                }
                StoreApp {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    visible: window.kind === "app"
                    store: data
                    appId: window.appId
                    onViewShot: (shots, index) => shotView.show(shots, index)
                }
                StoreInstalled {
                    anchors.fill: parent
                    visible: window.kind === "installed"
                    store: data
                    onPicked: card => window.go("app:" + card.id)
                }
                StoreUpdates {
                    anchors.fill: parent
                    visible: window.kind === "updates"
                    store: data
                    onPicked: card => window.go("app:" + card.id)
                }
                StoreSettings {
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    visible: window.kind === "settings"
                    store: data
                }
            }
        }

        // .undo in the design: what has happened.
        Rectangle {
            visible: window.toastText !== ""
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 }
            width: Math.min(parent.width - 24, message.implicitWidth + 62)
            height: Math.max(40, message.height + 18)
            radius: 20
            color: Theme.dark ? "#f0262b3d" : "#f7ffffff"
            border.width: 1
            border.color: Theme.line

            MouseArea { anchors.fill: parent }
            Text {
                id: message
                anchors { left: parent.left; leftMargin: 18; right: dismiss.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                text: window.toastText
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                Accessible.role: Accessible.AlertMessage
                Accessible.name: text
            }
            SmallButton {
                id: dismiss
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                path: Icons.x
                label: Tr.i18nc("window button", "Close")
                onClicked: window.toastText = ""
            }
        }
    }

    overlay: [
        Shots { id: shotView; anchors.fill: parent; corner: window.corner },
        ConfirmOverlay { anchors.fill: parent; corner: window.corner }
    ]
}
