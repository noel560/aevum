import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Launcher (#launch in the design): search, icon grid, user, lock and power at the bottom.
// Covers the whole screen transparently; a click outside the panel and Esc close it.
Scope {
    id: scope
    required property var screen
    property bool open: false
    signal closeRequested()
    signal confirmRequested(var choice)

    onOpenChanged: {
        powerMenu.open = false
        if (open) {
            input.text = ""
            grid.currentIndex = 0
            grid.keyboard = false
            grid.positionViewAtBeginning()
            input.forceActiveFocus()
        }
    }

    // The full name if set, otherwise the user name.
    property string userName: Quickshell.env("USER") || ""
    Process {
        running: true
        command: ["sh", "-c", 'getent passwd "$(id -un)" | cut -d: -f5 | cut -d, -f1']
        stdout: StdioCollector { onStreamFinished: if (text.trim()) scope.userName = text.trim() }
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

    PanelWindow {
        id: root
        screen: scope.screen

        visible: scope.open || panel.opacity > 0
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "aevum-launcher"
        WlrLayershell.keyboardFocus: scope.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        BackgroundEffect.blurRegion: scope.open ? blur : null
        // With bindings, because Region item: does not follow the scale and Translate animation.
        Region {
            id: blur
            readonly property real w: panel.width * panel.scale
            readonly property real h: panel.height * panel.scale
            x: Math.round(panel.x + (panel.width - w) / 2)
            y: Math.round(panel.y + slide.y + panel.height - h)
            width: Math.round(w)
            height: Math.round(h)
            radius: Math.round(panel.radius * panel.scale)
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: scope.closeRequested()
        }

        Glass {
            id: panel
            readonly property int pad: 18
            x: (root.width - width) / 2
            y: root.height - Theme.dockBottom - Theme.dockHeight - 14 - height
            width: Math.min(580, root.width - 16)
            height: col.implicitHeight + pad * 2
            radius: 30
            transformOrigin: Item.Bottom

            opacity: scope.open ? 1 : 0
            scale: scope.open ? 1 : .94
            transform: Translate {
                id: slide
                y: scope.open ? 0 : 14
                Behavior on y { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Behavior on scale { NumberAnimation { duration: 350; easing.type: Easing.OutBack } }

            // A click on the panel must not close it.
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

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
                    color: Theme.fill
                    border.width: input.activeFocus ? 2 : 1
                    border.color: input.activeFocus ? Theme.accent : Theme.line

                    Icon {
                        x: 15
                        anchors.verticalCenter: parent.verticalCenter
                        color: Theme.sub
                        path: "M11 4.5a6.5 6.5 0 1 0 0 13a6.5 6.5 0 1 0 0-13zM16 16l4 4"
                    }
                    TextInput {
                        id: input
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
                        anchors.leftMargin: 42
                        anchors.rightMargin: 15
                        clip: true
                        color: Theme.txt
                        selectionColor: Theme.accent
                        selectedTextColor: "white"
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                        onTextChanged: {
                            grid.currentIndex = 0
                            grid.positionViewAtBeginning()
                        }

                        Keys.onEscapePressed: scope.closeRequested()
                        Keys.onReturnPressed: grid.launchCurrent()
                        Keys.onEnterPressed: grid.launchCurrent()
                        Keys.onLeftPressed: grid.step(-1)
                        Keys.onRightPressed: grid.step(1)
                        Keys.onUpPressed: grid.step(-grid.columns)
                        Keys.onDownPressed: grid.step(grid.columns)

                        Text {
                            visible: !input.text && !input.preeditText
                            text: Tr.i18n("Search applications")
                            color: Theme.sub
                            font: input.font
                        }
                    }
                }

                // Height follows all apps, so the panel does not jump while typing.
                Item {
                    width: parent.width
                    height: Math.min(Math.max(1, Math.ceil(Apps.list.length / grid.columns)) * grid.cellHeight,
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
                        function launchCurrent() {
                            if (currentIndex >= 0 && currentIndex < count)
                                launch(model[currentIndex])
                        }

                        anchors.fill: parent
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        cellWidth: width / columns
                        cellHeight: 104
                        model: Apps.search(input.text)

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
                                color: ma.containsMouse
                                    || (cell.index === grid.currentIndex && (grid.keyboard || input.text))
                                    ? Theme.fill : "transparent"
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
                                    color: Theme.txt
                                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.Medium }
                                }
                                MouseArea {
                                    id: ma
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: grid.launch(cell.modelData)
                                }
                            }
                        }
                    }

                    Text {
                        visible: grid.count === 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 36
                        text: Tr.i18n("No such application.")
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.line }

                Item {
                    id: footer
                    width: parent.width
                    height: 36

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: 4
                        spacing: 10
                        Rectangle {
                            width: 32
                            height: 32
                            radius: 16
                            color: Theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: scope.userName.charAt(0).toUpperCase()
                                color: "white"
                                font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: scope.userName
                            textFormat: Text.PlainText
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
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
