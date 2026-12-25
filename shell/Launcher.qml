import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

// Launcher (#launch in the design): search, the pinned apps or the list of all of them, user,
// lock and power at the bottom. Searching looks through every app.
// Covers the whole screen transparently; a click outside the panel and Esc close it. The
// taskbar is left out: its clicks go to the taskbar, over a full-screen window too.
Scope {
    id: scope
    required property var screen
    property bool open: false
    // The top bar is a strip (Layout.taskbarRect).
    property bool compact: false
    // Next to the launcher button that opened it ({ edge, inset, along }, Layout.place); null:
    // above a bottom dock, otherwise in the middle of the screen.
    property var anchor: null
    signal closeRequested()
    signal confirmRequested(var choice)

    // The alphabetical list of every app instead of the pinned ones.
    property bool allApps: false
    readonly property var pinned: Config.launcherPins
        .map(id => Apps.list.find(e => e.id === id)).filter(e => e)

    function isPinned(entry) { return Config.launcherPins.indexOf(entry.id) !== -1 }
    function togglePinned(entry) {
        const list = Array.from(Config.launcherPins)
        const at = list.indexOf(entry.id)
        at === -1 ? list.push(entry.id) : list.splice(at, 1)
        Config.launcherPins = list
    }
    // Creates the singleton with the launcher, so it records the installed apps from the start.
    readonly property bool hasNew: NewApps.fresh.some(id => Apps.list.some(e => e.id === id))

    onOpenChanged: {
        powerMenu.open = false
        userMenu.open = false
        contextMenu.open = false
        if (open) {
            portrait.running = true
            input.text = ""
            allApps = false
            body.reset()
        }
    }

    // The full name if set, otherwise the user name.
    property string userName: Quickshell.env("USER") || ""
    Process {
        running: true
        command: ["sh", "-c", 'getent passwd "$(id -un)" | cut -d: -f5 | cut -d, -f1']
        stdout: StdioCollector { onStreamFinished: if (text.trim()) scope.userName = text.trim() }
    }

    // The account's picture (file path, empty without one), read again at every opening: it may
    // have changed in Settings. The revision makes the image reload although the path stays.
    property string picture
    property int revision: 0
    Process {
        id: portrait
        command: ["sh", "-c",
            'p=$(busctl --system --json=short call org.freedesktop.Accounts /org/freedesktop/Accounts '
            + 'org.freedesktop.Accounts FindUserById x "$(id -u)" 2>/dev/null | grep -o "/org/freedesktop/Accounts/User[0-9]*"); '
            + 'i=$([ -n "$p" ] && busctl --system --json=short get-property org.freedesktop.Accounts "$p" '
            + 'org.freedesktop.Accounts.User IconFile 2>/dev/null | sed -n \'s/.*"data":"\\(.*\\)".*/\\1/p\'); '
            + '[ -f "$i" ] && echo "$i"']
        stdout: StdioCollector {
            onStreamFinished: {
                scope.revision++
                scope.picture = text.trim()
            }
        }
    }

    // Menu of the power button, above the button. The launcher stays open under it.
    PopupMenu {
        id: powerMenu
        screen: scope.screen
        fromBottom: true
        // Aligned to the right edge of the button, its bottom at the top of the button.
        menuX: panel.x + panel.width - panel.pad - menuWidth / 2
        menuY: root.height - (panel.y + panel.height - panel.pad - footer.height)
        entries: SessionActions.powerEntries(choice => scope.confirmRequested(choice)).map(
            item => ({ label: item.label, icon: item.icon,
                       action: () => { scope.closeRequested(); item.action() } }))
        onCloseRequested: {
            open = false
            if (scope.open)
                input.forceActiveFocus()
        }
    }

    // Menu of the user's name and picture, above them.
    PopupMenu {
        id: userMenu
        screen: scope.screen
        fromBottom: true
        // Aligned to the left edge of the name, at the height of the power menu.
        menuX: panel.x + panel.pad + menuWidth / 2
        menuY: root.height - (panel.y + panel.height - panel.pad - footer.height)
        entries: (SettingsApp.entry
            ? [{ label: Tr.i18n("Account Settings"), icon: Icons.user,
                 action: () => { scope.closeRequested(); SettingsApp.open("accounts") } }] : []).concat([
            { label: SessionActions.lock.label, icon: SessionActions.lock.icon,
              action: () => { scope.closeRequested(); SessionActions.lock.action() } },
            { label: SessionActions.logout.label, icon: SessionActions.logout.icon,
              action: () => { scope.closeRequested(); scope.confirmRequested(SessionActions.logout) } }
        ])
        onCloseRequested: {
            open = false
            if (scope.open)
                input.forceActiveFocus()
        }
    }

    // Right click: on an app its actions, elsewhere on the panel those of the launcher.
    PopupMenu {
        id: contextMenu
        screen: scope.screen

        // x, y: screen coordinates; the menu slides inwards at the edge of the screen.
        function openAt(list, x, y) {
            if (!list.length)
                return
            entries = list
            menuX = Math.max(8, Math.min(x, screen.width - menuWidth - 8))
            menuY = Math.max(8, Math.min(y, screen.height - menuHeight - 8))
            open = true
        }
        function showApp(entry, x, y) {
            const url = "applications:" + entry.id + ".desktop"
            openAt([
                { label: Tr.i18n("Open"), icon: Icons.plus, action: () => body.launch(entry) },
                scope.isPinned(entry)
                    ? { label: Tr.i18n("Unpin from Launcher"), icon: Icons.minus,
                        action: () => scope.togglePinned(entry) }
                    : { label: Tr.i18n("Pin to Launcher"), icon: Icons.layoutGrid,
                        action: () => scope.togglePinned(entry) },
                Windows.isPinned(url)
                    ? { label: Layout.taskbar ? Tr.i18n("Unpin from Taskbar") : Tr.i18n("Remove from Dock"), icon: Icons.minus,
                        action: () => Windows.unpin(url) }
                    : { label: Layout.taskbar ? Tr.i18n("Pin to Taskbar") : Tr.i18n("Keep in Dock"),
                        icon: Icons.download, action: () => Windows.pin(url) }
            ], x, y)
        }
        function showLauncher(x, y) {
            if (SettingsApp.entry)
                openAt([{ label: Tr.i18nc("name of the system settings app", "Settings"), icon: SettingsApp.gearIcon,
                          action: () => { scope.closeRequested(); SettingsApp.open() } }], x, y)
        }
        onCloseRequested: {
            open = false
            if (scope.open)
                input.forceActiveFocus()
        }
    }

    component NewMark: Rectangle {
        width: label.implicitWidth + 10
        height: 15
        radius: 7.5
        color: Theme.accent
        Text {
            id: label
            anchors.centerIn: parent
            text: Tr.i18nc("mark of a newly installed app", "New")
            color: "white"
            font { family: Theme.font; pixelSize: 9; weight: Font.Bold }
        }
    }

    OverlayWindow {
        id: root
        screen: scope.screen

        visible: scope.open
        // The field cannot take focus before the window exists.
        onVisibleChanged: if (visible) input.forceActiveFocus()

        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        readonly property rect taskbar: Layout.taskbarOn(scope.screen)
            ? Layout.taskbarRect(scope.screen.width, scope.screen.height, scope.compact) : Qt.rect(0, 0, 0, 0)
        mask: Region {
            item: backdrop
            Region {
                intersection: Intersection.Subtract
                x: root.taskbar.x
                y: root.taskbar.y
                width: root.taskbar.width
                height: root.taskbar.height
            }
        }

        MouseArea {
            id: backdrop
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: scope.closeRequested()
        }

        Glass {
            id: panel
            level: "panel"
            textShadow: true
            readonly property int pad: 18
            // From the screen size: the window is not sized yet when it opens.
            readonly property point anchored: scope.anchor
                ? Layout.place(scope.anchor, width, height, scope.screen.width, scope.screen.height) : Qt.point(0, 0)
            // Whole pixels, as in Layout.place.
            // A taskbar at the top may be below the top bar (Layout.taskbarRect): under both then.
            readonly property real under: scope.anchor?.edge === "top" && root.taskbar.height > 0
                && Layout.taskbarEdge === "top" ? root.taskbar.y + root.taskbar.height + 8 : 0
            x: scope.anchor ? anchored.x : Math.round((scope.screen.width - width) / 2)
            y: scope.anchor ? Math.max(anchored.y, under)
                : Math.round(Layout.dock && Layout.dockEdge === "bottom" ? scope.screen.height - Theme.dockBottom - Theme.dockHeight - 14 - height
                : (scope.screen.height - height) / 2)
            width: Math.min(580, scope.screen.width - 16)
            height: col.implicitHeight + pad * 2
            radius: 30

            // A click on the panel must not close it.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: event => {
                    if (event.button !== Qt.RightButton)
                        return
                    const at = mapToItem(null, event.x, event.y)
                    contextMenu.showLauncher(at.x, at.y)
                }
            }

            Column {
                id: col
                x: panel.pad
                y: panel.pad
                width: parent.width - panel.pad * 2
                spacing: 14

                // Search field (.field)
                Rectangle {
                    width: parent.width
                    height: 40
                    radius: 20
                    color: palette.light
                    border.width: input.activeFocus ? 2 : 1
                    border.color: input.activeFocus ? Theme.accent : palette.shadow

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
                        anchors.rightMargin: 15
                        clip: true
                        color: palette.windowText
                        selectionColor: Theme.accent
                        selectedTextColor: "white"
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                        onTextChanged: body.reset()

                        Keys.onEscapePressed: {
                            if (body.listMode) {
                                scope.allApps = false
                                body.reset()
                            } else {
                                scope.closeRequested()
                            }
                        }
                        Keys.onTabPressed: {
                            if (!input.text) {
                                scope.allApps = !scope.allApps
                                body.reset()
                            }
                        }
                        Keys.onReturnPressed: body.launchCurrent()
                        Keys.onEnterPressed: body.launchCurrent()
                        // In the list the side arrows stay with the text cursor.
                        Keys.onLeftPressed: event => body.listMode ? event.accepted = false : body.step(-1)
                        Keys.onRightPressed: event => body.listMode ? event.accepted = false : body.step(1)
                        Keys.onUpPressed: body.step(body.listMode ? -1 : -grid.columns)
                        Keys.onDownPressed: body.step(body.listMode ? 1 : grid.columns)

                        Text {
                            visible: !input.text && !input.preeditText
                            text: Tr.i18n("Search applications")
                            color: palette.placeholderText
                            font: input.font
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 30

                    Text {
                        x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        text: input.text ? Tr.i18n("Results")
                            : scope.allApps ? Tr.i18n("All apps") : Tr.i18nc("apps pinned in the launcher", "Pinned")
                        color: palette.windowText
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    }
                    TextButton {
                        id: toggle
                        visible: !input.text
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: scope.allApps ? Tr.i18n("Back") : Tr.i18n("All apps")
                        onClicked: {
                            scope.allApps = !scope.allApps
                            body.reset()
                            input.forceActiveFocus()
                        }
                    }
                    // Something new is waiting in the list.
                    Rectangle {
                        visible: toggle.visible && !scope.allApps && scope.hasNew
                        anchors { right: toggle.right; top: toggle.top }
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.accent
                    }
                }

                // A fixed height, so the panel does not jump between the views and while typing.
                Item {
                    id: body
                    width: parent.width
                    height: Math.min(3 * grid.cellHeight, Math.max(grid.cellHeight, root.height - 340))

                    readonly property bool listMode: scope.allApps && !input.text
                    readonly property Item view: listMode ? list : grid
                    // Moved with the arrows: the selection shows with an empty search too.
                    property bool keyboard: false

                    function reset() {
                        keyboard = false
                        for (const v of [grid, list]) {
                            v.currentIndex = 0
                            v.positionViewAtBeginning()
                        }
                    }
                    function step(by) {
                        if (keyboard || input.text)
                            view.currentIndex = Math.max(0, Math.min(view.count - 1, view.currentIndex + by))
                        keyboard = true
                        view.positionViewAtIndex(view.currentIndex, listMode ? ListView.Contain : GridView.Contain)
                    }
                    function launch(entry) {
                        NewApps.opened(entry.id)
                        Apps.launch(entry)
                        scope.closeRequested()
                    }
                    function launchCurrent() {
                        if (view.currentIndex >= 0 && view.currentIndex < view.count)
                            launch(view.model[view.currentIndex])
                    }
                    function selected(index) {
                        return index === view.currentIndex && (keyboard || input.text !== "")
                    }
                    function clicked(entry, item, event) {
                        if (event.button !== Qt.RightButton)
                            return launch(entry)
                        const at = item.mapToItem(null, event.x, event.y)
                        contextMenu.showApp(entry, at.x, at.y)
                    }

                    // The pinned apps, and the results of a search.
                    GridView {
                        id: grid
                        readonly property int columns: Math.max(1, Math.floor(width / 100))
                        visible: !body.listMode
                        anchors.fill: parent
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        cellWidth: width / columns
                        cellHeight: 104
                        model: input.text ? Apps.search(input.text) : scope.pinned

                        delegate: Item {
                            id: cell
                            required property var modelData
                            required property int index
                            width: grid.cellWidth
                            height: grid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: 18
                                color: ma.containsMouse || body.selected(cell.index) ? palette.light : "transparent"
                                scale: ma.pressed ? .95 : 1
                                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }

                                Image {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: 11
                                    width: 52
                                    height: 52
                                    source: Windows.iconSource(cell.modelData.id)
                                    sourceSize: Qt.size(104, 104)
                                    mipmap: true
                                }
                                NewMark {
                                    visible: NewApps.isNew(cell.modelData.id)
                                    anchors { right: parent.right; rightMargin: 4; top: parent.top; topMargin: 4 }
                                }
                                Text {
                                    x: 2
                                    y: 72
                                    width: parent.width - 4
                                    height: 17
                                    verticalAlignment: Text.AlignVCenter
                                    // A longer name (e.g. "Text Editor") fits with a smaller font.
                                    fontSizeMode: Text.HorizontalFit
                                    minimumPixelSize: 11
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: Apps.nameOf(cell.modelData)
                                    textFormat: Text.PlainText
                                    color: palette.windowText
                                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
                                }
                                MouseArea {
                                    id: ma
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: event => body.clicked(cell.modelData, ma, event)
                                }
                            }
                        }
                    }

                    // Every app by name, with a letter above the first of each.
                    ListView {
                        id: list
                        visible: body.listMode
                        anchors.fill: parent
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: Apps.list

                        function letter(entry) {
                            const first = Apps.fold(Apps.nameOf(entry)).charAt(0).toUpperCase()
                            return first.toLowerCase() === first ? "#" : first
                        }

                        delegate: Column {
                            id: line
                            required property var modelData
                            required property int index
                            width: list.width

                            Text {
                                visible: line.index === 0
                                    || list.letter(line.modelData) !== list.letter(list.model[line.index - 1])
                                leftPadding: 12
                                height: 26
                                verticalAlignment: Text.AlignVCenter
                                text: list.letter(line.modelData)
                                color: palette.placeholderText
                                font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                            }
                            Rectangle {
                                width: parent.width
                                height: 40
                                radius: 14
                                color: row.containsMouse || body.selected(line.index) ? palette.light : "transparent"

                                Image {
                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 28
                                    height: 28
                                    source: Windows.iconSource(line.modelData.id)
                                    sourceSize: Qt.size(56, 56)
                                    mipmap: true
                                }
                                Text {
                                    x: 50
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - x - (mark.visible ? mark.width + 20 : 10)
                                    elide: Text.ElideRight
                                    text: Apps.nameOf(line.modelData)
                                    textFormat: Text.PlainText
                                    color: palette.windowText
                                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
                                }
                                NewMark {
                                    id: mark
                                    visible: NewApps.isNew(line.modelData.id)
                                    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                }
                                MouseArea {
                                    id: row
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: event => body.clicked(line.modelData, row, event)
                                }
                            }
                        }
                    }

                    Text {
                        visible: body.view.count === 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 36
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: input.text ? Tr.i18n("No such application.")
                            : Tr.i18n("Nothing is pinned. Right-click an app under All apps to pin it.")
                        color: palette.placeholderText
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: palette.shadow }

                Item {
                    id: footer
                    width: parent.width
                    height: 36

                    // The user; a click opens userMenu.
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: who.width + 16
                        height: 36
                        radius: 18
                        color: whoArea.containsMouse || userMenu.open ? palette.light : "transparent"

                        Row {
                            id: who
                            anchors.verticalCenter: parent.verticalCenter
                            x: 4
                            spacing: 10
                            // The picture, or the initial on the accent color.
                            ClippingRectangle {
                                width: 32
                                height: 32
                                radius: 16
                                color: Theme.accent
                                Text {
                                    anchors.centerIn: parent
                                    visible: face.status !== Image.Ready
                                    text: scope.userName.charAt(0).toUpperCase()
                                    color: "white"
                                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                                }
                                Image {
                                    id: face
                                    anchors.fill: parent
                                    source: scope.picture ? "file://" + scope.picture + "?" + scope.revision : ""
                                    sourceSize: Qt.size(64, 64)
                                    fillMode: Image.PreserveAspectCrop
                                    cache: false
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: scope.userName
                                textFormat: Text.PlainText
                                color: palette.windowText
                                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                            }
                        }
                        MouseArea {
                            id: whoArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: userMenu.open = true
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: 6

                        RoundButton {
                            path: SessionActions.lock.icon
                            onClicked: {
                                scope.closeRequested()
                                SessionActions.lock.action()
                            }
                        }
                        RoundButton {
                            path: SessionActions.poweroff.icon
                            onClicked: powerMenu.open = true
                        }
                    }
                }
            }
        }
    }
}
