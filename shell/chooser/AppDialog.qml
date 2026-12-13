import QtQuick
import Quickshell
import ".."
import "../settings"

// "Open with": the apps that know the file first, then all the others.
AppWindow {
    id: window

    required property var request
    signal answered(var lines)

    property string app                 // desktop entry id
    property bool always: false

    title: Tr.i18n("Open With")
    heading: title
    implicitWidth: 440
    implicitHeight: 560
    minimumSize: Qt.size(380, 420)
    sidebarWidth: 0
    onClosed: Qt.quit()
    onCloseRequested: Qt.quit()

    readonly property var suggested: {
        DesktopEntries.applications.values
        return (request.choices ?? []).map(id => DesktopEntries.byId(id)).filter(e => e)
    }
    readonly property var others: Apps.list.filter(e => !suggested.some(s => s.id === e.id))
    readonly property var rows: {
        const q = Apps.fold(search.text).trim()
        const match = e => !q || Apps.rankEntry(q, e) >= 0
        const first = suggested.filter(match), rest = others.filter(match)
        const row = heading => e => ({ entry: e, heading: heading })
        return first.map(row(Tr.i18n("Suggested apps"))).concat(rest.map(row(Tr.i18n("Other apps"))))
    }

    function preselect() {
        if (!app)
            app = suggested.find(e => e.id === request.last)?.id ?? suggested[0]?.id ?? ""
    }
    onSuggestedChanged: preselect()
    Component.onCompleted: { preselect(); search.focusInput() }

    function accept() {
        if (!rows.some(r => r.entry.id === app))
            return
        // The default for this type of file (mimeapps.list, the same as in Settings).
        if (always && request.type)
            Quickshell.execDetached(["xdg-mime", "default", app + ".desktop", request.type])
        answered(["app " + app])
    }

    function step(by) {
        const at = rows.findIndex(r => r.entry.id === app)
        const next = Math.max(0, Math.min(rows.length - 1, at + by))
        if (rows.length) {
            app = rows[next].entry.id
            list.positionViewAtIndex(next, ListView.Contain)
        }
    }

    Shortcut { sequence: "Escape"; onActivated: Qt.quit() }
    Shortcut { sequence: "Up"; onActivated: window.step(-1) }
    Shortcut { sequence: "Down"; onActivated: window.step(1) }
    Shortcut { sequences: ["Return", "Enter"]; onActivated: window.accept() }

    Item {
        anchors.fill: parent
        anchors.margins: 10
        anchors.topMargin: 0

        Text {
            id: what
            visible: text !== ""
            width: parent.width
            height: visible ? 24 : 0
            elide: Text.ElideMiddle
            text: window.request.name ?? ""
            textFormat: Text.PlainText
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
        SearchField {
            id: search
            anchors.top: what.bottom
            width: parent.width
            onTextChanged: if (window.rows.length && !window.rows.some(r => r.entry.id === window.app))
                               window.app = window.rows[0].entry.id
            onAccepted: window.accept()
        }

        ListView {
            id: list
            anchors { top: search.bottom; topMargin: 8; bottom: footer.top; bottomMargin: 8; left: parent.left; right: parent.right }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 2
            model: window.rows

            delegate: Column {
                id: line
                required property var modelData
                required property int index
                readonly property bool headed: window.rows[index - 1]?.heading !== modelData.heading
                width: list.width

                Text {
                    visible: line.headed
                    leftPadding: 10
                    topPadding: 6
                    bottomPadding: 4
                    text: line.modelData.heading
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 11; weight: Font.DemiBold }
                }
                Rectangle {
                    readonly property bool selected: line.modelData.entry.id === window.app
                    width: parent.width
                    height: 40
                    radius: 11
                    color: selected ? Theme.accent : mouse.containsMouse ? Theme.fill2 : "transparent"

                    Image {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26
                        height: 26
                        sourceSize: Qt.size(52, 52)
                        source: Apps.iconSource(line.modelData.entry.id)
                    }
                    Text {
                        anchors { left: parent.left; leftMargin: 46; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        elide: Text.ElideRight
                        text: Apps.nameOf(line.modelData.entry)
                        textFormat: Text.PlainText
                        color: parent.selected ? "white" : Theme.txt
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: window.app = line.modelData.entry.id
                        onDoubleClicked: window.accept()
                    }
                }
            }
        }

        Column {
            id: footer
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            spacing: 10

            Row {
                // Unrecognised files share one type: a default for it would take them all.
                visible: !!window.request.type && window.request.type !== "application/octet-stream"
                spacing: 10

                Toggle {
                    id: keep
                    label: alwaysText.text
                    checked: window.always
                    onToggled: value => window.always = value
                }
                Text {
                    id: alwaysText
                    anchors.verticalCenter: keep.verticalCenter
                    text: Tr.i18n("Always use this app for this kind of file")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
            Row {
                anchors.right: parent.right
                spacing: 8

                TextButton {
                    outlined: true
                    text: Tr.i18n("Cancel")
                    onClicked: Qt.quit()
                }
                TextButton {
                    primary: true
                    enabled: window.app !== ""
                    text: Tr.i18n("Open")
                    onClicked: window.accept()
                }
            }
        }
    }
}
