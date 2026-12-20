import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

// Launcher (#launch in the design): search, icon grid, user, lock and power at the bottom.
// Covers the whole screen transparently; a click outside the panel and Esc close it.
Scope {
    id: scope
    required property var screen
    property bool open: false
    // Next to the launcher button that opened it ({ edge, inset, along }, Layout.place); null:
    // above a bottom dock, otherwise in the middle of the screen.
    property var anchor: null
    signal closeRequested()
    signal confirmRequested(var choice)

    // Edit mode: every app is shown and a click hides it or brings it back.
    property bool editing: false
    readonly property var apps: editing ? Apps.list : Apps.list.filter(e => !isHidden(e))

    function isHidden(entry) { return Config.launcherHidden.indexOf(entry.id) !== -1 }
    function toggleHidden(entry) {
        const list = Array.from(Config.launcherHidden)
        const at = list.indexOf(entry.id)
        at === -1 ? list.push(entry.id) : list.splice(at, 1)
        Config.launcherHidden = list
    }

    onOpenChanged: {
        powerMenu.open = false
        userMenu.open = false
        contextMenu.open = false
        editing = false
        if (open) {
            portrait.running = true
            input.text = ""
            grid.currentIndex = 0
            grid.keyboard = false
            grid.positionViewAtBeginning()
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
            ? [{ label: Tr.i18n("Account Settings"), icon: "M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0-8zM5 20a7 7 0 0 1 14 0",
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
                { label: Tr.i18n("Open"), icon: "M12 5v14M5 12h14", action: () => grid.launch(entry) },
                Windows.isPinned(url)
                    ? { label: Layout.taskbar ? Tr.i18n("Unpin from Taskbar") : Tr.i18n("Remove from Dock"), icon: "M5 12h14",
                        action: () => Windows.unpin(url) }
                    : { label: Layout.taskbar ? Tr.i18n("Pin to Taskbar") : Tr.i18n("Keep in Dock"),
                        icon: "M12 4v11M7.5 11l4.5 4.5L16.5 11M5 20h14", action: () => Windows.pin(url) }
            ], x, y)
        }
        function showLauncher(x, y) {
            const list = [scope.editing
                ? { label: Tr.i18n("Done"), icon: "M5 12.5l4.5 4.5L19 7.5", action: () => scope.editing = false }
                : { label: Tr.i18nc("menu item: edit the launcher", "Edit"), icon: "M5 19l1-4L15.5 5.5l3 3L9 18zM13.5 7.5l3 3",
                    action: () => { input.text = ""; scope.editing = true } }]
            if (SettingsApp.entry)
                list.push({ label: Tr.i18nc("name of the system settings app", "Settings"), icon: SettingsApp.gearIcon,
                            action: () => { scope.closeRequested(); SettingsApp.open() } })
            openAt(list, x, y)
        }
        onCloseRequested: {
            open = false
            if (scope.open)
                input.forceActiveFocus()
        }
    }

    OverlayWindow {
        id: root
        screen: scope.screen

        visible: scope.open
        // The field cannot take focus before the window exists.
        onVisibleChanged: if (visible) input.forceActiveFocus()

        BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }

        MouseArea {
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
            x: scope.anchor ? anchored.x : (scope.screen.width - width) / 2
            y: scope.anchor ? anchored.y
                : Layout.dock && Layout.dockEdge === "bottom" ? scope.screen.height - Theme.dockBottom - Theme.dockHeight - 14 - height
                : (scope.screen.height - height) / 2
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
                        path: "M11 4.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13zM16 16l4 4"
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
                        onTextChanged: {
                            grid.currentIndex = 0
                            grid.positionViewAtBeginning()
                        }

                        Keys.onEscapePressed: scope.editing ? scope.editing = false : scope.closeRequested()
                        Keys.onReturnPressed: grid.launchCurrent()
                        Keys.onEnterPressed: grid.launchCurrent()
                        Keys.onLeftPressed: grid.step(-1)
                        Keys.onRightPressed: grid.step(1)
                        Keys.onUpPressed: grid.step(-grid.columns)
                        Keys.onDownPressed: grid.step(grid.columns)

                        Text {
                            visible: !input.text && !input.preeditText
                            text: Tr.i18n("Search applications")
                            color: palette.placeholderText
                            font: input.font
                        }
                    }
                }

                // Height follows all apps, so the panel does not jump while typing.
                Item {
                    width: parent.width
                    height: Math.min(Math.max(1, Math.ceil(scope.apps.length / grid.columns)) * grid.cellHeight,
                                     Math.max(grid.cellHeight, root.height - 300))

                    GridView {
                        id: grid
                        readonly property int columns: Math.max(1, Math.floor(width / 100))
                        // Moved with the arrows: the selection shows with an empty search too.
                        property bool keyboard: false

                        function step(by) {
                            if (keyboard || input.text)
                                currentIndex = Math.max(0, Math.min(count - 1, currentIndex + by))
                            keyboard = true
                            positionViewAtIndex(currentIndex, GridView.Contain)
                        }
                        function launch(entry) {
                            Apps.launch(entry)
                            scope.closeRequested()
                        }
                        // A click or Enter on an app.
                        function choose(entry) {
                            scope.editing ? scope.toggleHidden(entry) : launch(entry)
                        }
                        function launchCurrent() {
                            if (currentIndex >= 0 && currentIndex < count)
                                choose(model[currentIndex])
                        }

                        anchors.fill: parent
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        cellWidth: width / columns
                        cellHeight: 104
                        // While editing the list does not depend on what is hidden, so a click
                        // does not rebuild it and the grid stays where it was scrolled.
                        model: Apps.search(input.text).filter(e => scope.editing || !scope.isHidden(e))

                        delegate: Item {
                            id: cell
                            required property var modelData
                            required property int index
                            readonly property bool away: scope.editing && scope.isHidden(modelData)
                            width: grid.cellWidth
                            height: grid.cellHeight

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 2
                                radius: 18
                                color: ma.containsMouse
                                    || (cell.index === grid.currentIndex && (grid.keyboard || input.text))
                                    ? palette.light : "transparent"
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
                                    opacity: cell.away ? .35 : 1
                                }
                                // Edit mode: what a click does, hide (minus) or bring back (plus).
                                Rectangle {
                                    visible: scope.editing
                                    x: parent.width / 2 + 14
                                    y: 3
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: cell.away ? Theme.accent : Theme.cover("popup", palette.window.hslLightness < .5)
                                    border.width: cell.away ? 0 : 1
                                    border.color: palette.shadow
                                    Icon {
                                        anchors.centerIn: parent
                                        width: 13
                                        height: 13
                                        color: cell.away ? "white" : palette.windowText
                                        path: cell.away ? "M12 5v14M5 12h14" : "M5 12h14"
                                    }
                                }
                                Text {
                                    opacity: cell.away ? .5 : 1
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
                                    onClicked: event => {
                                        if (event.button !== Qt.RightButton)
                                            return grid.choose(cell.modelData)
                                        if (scope.editing)
                                            return
                                        const at = mapToItem(null, event.x, event.y)
                                        contextMenu.showApp(cell.modelData, at.x, at.y)
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: grid.count === 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 36
                        text: input.text ? Tr.i18n("No such application.") : Tr.i18n("Every application is hidden.")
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
                        visible: !scope.editing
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

                    Text {
                        visible: scope.editing
                        anchors { left: parent.left; leftMargin: 4; verticalCenter: parent.verticalCenter }
                        width: parent.width - done.width - 16
                        elide: Text.ElideRight
                        text: Tr.i18n("Click an app to hide or show it")
                        color: palette.placeholderText
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                    TextButton {
                        id: done
                        visible: scope.editing
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        primary: true
                        text: Tr.i18n("Done")
                        onClicked: {
                            scope.editing = false
                            input.forceActiveFocus()
                        }
                    }

                    Row {
                        visible: !scope.editing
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
