import QtQuick
import Quickshell
import ".."

// Oldalsáv kereséssel és a kiválasztott oldal. A címsort a KWin adja, mint minden ablaknak.
FloatingWindow {
    id: window

    title: "Gépház"
    implicitWidth: 920
    implicitHeight: 620
    minimumSize: Qt.size(680, 440)
    color: palette.window
    onClosed: Qt.quit()

    SystemPalette { id: palette }

    // A még el nem készült oldalak (ready: false) látszanak, de nem nyithatók meg.
    readonly property var pages: [
        { name: "Wi-Fi", color: "#1677ff", icon: "M3 9.5a13 13 0 0 1 18 0M6.5 13a8 8 0 0 1 11 0M10 16.5a3 3 0 0 1 4 0M12 19.5h.01" },
        { name: "Bluetooth", color: "#1677ff", icon: "M7 8l10 8-5 4V4l5 4L7 16" },
        { name: "Megjelenés", color: "#2b3148", ready: true, icon: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16M12 8h6M12 12h8M12 16h6" },
        { name: "Asztal és dokk", color: "#5b50d6", icon: "M6.5 5h11a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3h-11a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3zM8 15.5h8" },
        { name: "Kijelző", color: "#12a5b8", icon: "M5 5h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM9 20h6M12 17v3" },
        { name: "Hang", color: "#e5467e", icon: "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10" },
        { name: "Energia", color: "#f07b12", icon: "M13 3L5.5 13.5H11L10 21l8-10.5h-5.5z" },
        { name: "Frissítés", color: "#1f9d55", icon: "M19 8a8 8 0 1 0 1 6M20 4v5h-5" },
        { name: "Névjegy", color: "#7b859c", icon: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 11v5M12 8h.01" }
    ]
    property string current: "Megjelenés"

    // A keresőben csak működő beállítás szerepel.
    readonly property var settings: [
        { id: "mode", title: "Világos vagy sötét mód",
          words: "téma sötét világos mód dark light megjelenés személyre szabás szín éjszakai" },
        { id: "wallpaper", title: "Háttérkép",
          words: "háttér asztal háttere kép fotó személyre szabás wallpaper zárképernyő" }
    ].concat(appearance.buttonsAvailable ? [
        { id: "buttons", title: "Ablakgombok oldala",
          words: "bezárás kicsinyítés teljes méret gomb címsor bal jobb ablak személyre szabás" }
    ] : [])

    readonly property var results: {
        const q = Apps.fold(search.text).trim()
        if (!q)
            return []
        const ranked = [[], []]
        for (const item of window.settings) {
            const rank = Apps.rank(q, item.title, item.words + " megjelenés")
            if (rank >= 0)
                ranked[rank].push(item)
        }
        return ranked[0].concat(ranked[1])
    }

    function openSetting(id) {
        current = "Megjelenés"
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
                selected: !list.searching && modelData.name === window.current
                onClicked: list.searching ? window.openSetting(modelData.id) : window.current = modelData.name
            }

            Text {
                visible: list.searching && !window.results.length
                width: list.width
                topPadding: 8
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "Nincs ilyen beállítás."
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
            text: window.current
            color: Theme.txt
            font { family: Theme.font; pixelSize: 21; weight: Font.Bold }
        }

        AppearancePage {
            id: appearance
            anchors { left: parent.left; right: parent.right; top: heading.bottom; bottom: parent.bottom }
        }
    }
}
