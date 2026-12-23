import QtQuick
import Quickshell
import Quickshell.Wayland

// Search (#cmd in the design): programs and system commands, Meta+Space. A click outside the
// panel and Esc close it. KWin animates opening and closing (namespace: utility).
Scope {
    id: scope
    required property var screen
    property bool open: false
    signal closeRequested()

    readonly property int maxResults: 6
    property string query: ""
    property int selected: 0
    // Index of the result awaiting confirmation; -1 if none.
    property int armed: -1
    onSelectedChanged: armed = -1
    onQueryChanged: { selected = 0; armed = -1 }
    onOpenChanged: {
        if (open) {
            query = ""
            selected = 0
            armed = -1
            NightLight.refresh()
        }
    }

    // First those matching at a word start in the name; with equal rank programs come first.
    readonly property var results: {
        const apps = Apps.list.map(e => ({ kind: Tr.i18n("Application"), name: Apps.nameOf(e), app: e }))
        const commands = Commands.list.map(c => Object.assign({ kind: Tr.i18n("Command") }, c))
        const all = apps.concat(commands)
        const q = Apps.fold(scope.query).trim()
        if (!q)
            return all.slice(0, scope.maxResults)
        const ranked = [[], []]
        for (const item of all) {
            const rank = item.app ? Apps.rankEntry(q, item.app) : Apps.rank(q, item.name, item.words)
            if (rank >= 0)
                ranked[rank].push(item)
        }
        const found = ranked[0].concat(ranked[1]).slice(0, scope.maxResults)
        // Nothing here by that name: the Store may have it.
        if (!found.length && DesktopEntries.byId("org.aevum.store"))
            return [{ kind: Tr.i18nc("name of the app store", "Store"), name: Tr.i18n("Search the Store for “%1”", scope.query.trim()),
                      icon: Icons.download, run: () => StoreLaunch.search(scope.query.trim()) }]
        return found
    }

    function step(by) {
        if (results.length)
            selected = (selected + by + results.length) % results.length
    }
    function run(index) {
        const item = results[index]
        if (!item)
            return
        if (item.confirm && armed !== index) {
            selected = index
            armed = index
            return
        }
        closeRequested()
        if (item.app) {
            NewApps.opened(item.app.id)
            Apps.launch(item.app)
        } else {
            item.run()
        }
    }

    OverlayWindow {
        id: root
        screen: scope.screen

        visible: scope.open

        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        onVisibleChanged: {
            if (visible) {
                input.text = ""
                input.forceActiveFocus()
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: scope.closeRequested()
        }

        Glass {
            id: panel
            readonly property int pad: 10
            x: Math.round((root.width - width) / 2)
            y: Math.round(root.height * .16)
            width: Math.min(560, root.width - 20)
            height: col.height + pad * 2
            radius: 28
            level: "panel"
            textShadow: true

            // A click on the panel must not close it.
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

            Column {
                id: col
                x: panel.pad
                y: panel.pad
                width: parent.width - panel.pad * 2
                spacing: 8

                Rectangle {
                    width: parent.width
                    height: 44
                    radius: 22
                    color: palette.light
                    border.width: 2
                    border.color: Theme.accent

                    Icon {
                        x: 15
                        anchors.verticalCenter: parent.verticalCenter
                        color: palette.placeholderText
                        path: Icons.search
                    }
                    TextInput {
                        id: input
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                        anchors.leftMargin: 42
                        anchors.rightMargin: 16
                        focus: true
                        clip: true
                        color: palette.windowText
                        selectionColor: Theme.accent
                        selectedTextColor: "white"
                        font { family: Theme.font; pixelSize: 15 }
                        onTextChanged: scope.query = text

                        Keys.onEscapePressed: scope.closeRequested()
                        Keys.onUpPressed: scope.step(-1)
                        Keys.onDownPressed: scope.step(1)
                        Keys.onTabPressed: scope.step(1)
                        Keys.onBacktabPressed: scope.step(-1)
                        // A held Enter must not confirm itself.
                        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) scope.run(scope.selected) }
                        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) scope.run(scope.selected) }

                        Text {
                            visible: !input.text && !input.preeditText
                            text: Tr.i18n("Search or run a command")
                            color: palette.placeholderText
                            font: input.font
                        }
                    }
                }

                Column {
                    width: parent.width

                    Repeater {
                        model: scope.results

                        Rectangle {
                            id: row
                            required property var modelData
                            required property int index
                            readonly property bool current: index === scope.selected
                            readonly property color ink: current ? "white" : palette.windowText

                            width: parent.width
                            height: 42
                            radius: 16
                            color: current ? Theme.accent : "transparent"

                            Image {
                                visible: !!row.modelData.app
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28
                                height: 28
                                source: row.modelData.app ? Windows.iconSource(row.modelData.app.id) : ""
                                sourceSize: Qt.size(56, 56)
                                mipmap: true
                            }
                            // For a command a gray tile with its own line icon.
                            Rectangle {
                                visible: !row.modelData.app
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28
                                height: 28
                                radius: 8
                                gradient: Gradient {
                                    GradientStop { position: 0; color: "#9aa6c0" }
                                    GradientStop { position: 1; color: "#5a6685" }
                                }
                                Icon {
                                    anchors.centerIn: parent
                                    color: "white"
                                    path: row.modelData.icon ?? ""
                                }
                            }
                            Text {
                                x: 49
                                width: kind.x - x - 10
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: row.modelData.name
                                textFormat: Text.PlainText
                                color: row.ink
                                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
                            }
                            Text {
                                id: kind
                                x: parent.width - width - 12
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property bool asking: scope.armed === row.index
                                text: asking ? Tr.i18n("Press again to confirm") : row.modelData.kind
                                color: row.ink
                                opacity: asking ? 1 : .65
                                font { family: Theme.font; pixelSize: 12; weight: asking ? Font.DemiBold : Font.Normal }
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                // Only on movement: a pointer resting under it on open must not take the selection.
                                onPositionChanged: scope.selected = row.index
                                onClicked: scope.run(row.index)
                            }
                        }
                    }

                    Text {
                        visible: !scope.results.length
                        width: parent.width
                        height: 42
                        leftPadding: 10
                        verticalAlignment: Text.AlignVCenter
                        text: Tr.i18n("No results. Try the name of an application.")
                        color: palette.placeholderText
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                }
            }
        }
    }
}
