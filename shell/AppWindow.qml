import QtQuick
import Quickshell
import Quickshell.Wayland

// The window of our own apps as in the design (.win): an optional sidebar over the full height,
// beside it the pane with its header (back and forward, title, window buttons) and the content.
// Follows the window style (WindowLook.qml). The app id has to start with "org.aevum.": our
// window frame then leaves off its title bar, and the header moves the window.
//
//   AppWindow {
//       heading: "Page"; page: history.current; history: History { entries: ["start"] }
//       sidebar: Item { anchors.fill: parent }
//       onCloseRequested: Qt.quit()
//       Item { anchors.fill: parent }   // the content, below the header
//   }
FloatingWindow {
    id: window
    SchemePalette { item: window.contentItem }

    default property alias content: body.data
    property alias sidebar: side.data
    // Covers the whole window: questions that must be answered first.
    property alias overlay: dialogs.data
    // Something in the overlay that a dialog can open over (the quick look of Files).
    property bool overlayCovered: false
    // In place of the heading: the app's own controls in the header (the path bar of Files).
    property alias tools: headerTools.data
    // Under the header, above the content, and still while the content changes (the tabs of
    // Files): sized by its first child's height.
    property alias strip: stripItem.data
    // 0: no sidebar.
    property int sidebarWidth: 228
    // The window's own colour, seen through when translucent.
    property color background: WindowLook.window
    // The colour of the pane: the sheet of the header and the content (Terminal has its own).
    property color paneColor: WindowLook.pane
    property string heading
    // Without one there are no back and forward buttons.
    property var history: null
    // What the content shows; a change brings the new content in with a short animation.
    property string page
    signal closeRequested()

    // Without our window frame KWin's title bar stays: no buttons of ours, and only the bottom
    // corners are ours to round.
    readonly property bool ownHeader: WindowLook.appFrame
    readonly property int corner: maximized || fullscreen ? 0 : 19
    readonly property int topCorner: ownHeader ? corner : 0
    readonly property bool buttonsLeft: WindowLook.buttonSide === "left"

    color: "transparent"
    BackgroundEffect.blurRegion: WindowLook.translucent ? everywhere : null

    Region {
        id: everywhere
        width: window.width
        height: window.height
        topLeftRadius: window.topCorner
        topRightRadius: window.topCorner
        bottomLeftRadius: window.corner
        bottomRightRadius: window.corner
    }
    // Tab can lead below the visible part of a page: the page follows the focus.
    readonly property Item focused: contentItem.Window.activeFocusItem
    onFocusedChanged: {
        const item = focused
        // Not the rows of a list that follows its current one itself (Files): a clicked row
        // moving under the pointer would spoil the double click.
        if (!item?.activeFocusOnTab)
            return
        for (let view = item.parent; view; view = view.parent) {
            // A text being edited is taller than its view; it scrolls by its cursor.
            if (!(view instanceof Flickable) || item.height + 16 > view.height)
                continue
            const at = item.mapToItem(view.contentItem, 0, 0).y
            const top = view.originY - view.topMargin
            const bottom = Math.max(top, view.originY + view.contentHeight + view.bottomMargin - view.height)
            if (at - 8 < view.contentY)
                view.contentY = Math.max(top, at - 8)
            else if (at + item.height + 8 > view.contentY + view.height)
                view.contentY = Math.min(bottom, at + item.height + 8 - view.height)
        }
    }
    onPageChanged: enter.restart()
    // .content.in in the design: fades in while rising 8 px.
    ParallelAnimation {
        id: enter
        NumberAnimation {
            target: body; property: "opacity"; from: 0; to: 1; duration: 350
            easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease
        }
        NumberAnimation {
            target: shift; property: "y"; from: 8; to: 0; duration: 350
            easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.ease
        }
    }

    Shortcut { sequences: ["Alt+Left"]; enabled: !!window.history; onActivated: window.history.back() }
    Shortcut { sequences: ["Alt+Right"]; enabled: !!window.history; onActivated: window.history.forward() }

    // Moving by the header and by the margin above the sidebar; double click maximizes.
    component MoveArea: MouseArea {
        property point from
        onPressed: event => from = Qt.point(event.x, event.y)
        onPositionChanged: event => {
            if (pressed && Math.hypot(event.x - from.x, event.y - from.y) > 4)
                window.startSystemMove()
        }
        onDoubleClicked: window.maximized = !window.maximized
    }
    // What the window shows, below its dialogs.
    Item {
        id: below
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            color: window.background
            topLeftRadius: window.topCorner
            topRightRadius: window.topCorner
            bottomLeftRadius: window.corner
            bottomRightRadius: window.corner
        }

        MoveArea { width: parent.width; height: 8 }

        Rectangle {
            id: side
            visible: window.sidebarWidth > 0
            x: 8
            y: 8
            width: window.sidebarWidth
            height: parent.height - 16
            radius: 19
            color: WindowLook.sidebar
            border.width: 1
            border.color: WindowLook.cardEdge
        }

        Rectangle {
            anchors.fill: pane
            radius: 19
            color: window.paneColor
        }

        Item {
            id: pane
            anchors { fill: parent; margins: 8 }
            anchors.leftMargin: side.visible ? side.x + side.width + 8 : 8

            Item {
                id: bar
                width: parent.width
                height: 44

                MoveArea { anchors.fill: parent }

                WindowButtons {
                    id: buttons
                    visible: window.ownHeader
                    width: visible ? implicitWidth : 0
                    anchors.verticalCenter: parent.verticalCenter
                    x: window.buttonsLeft ? 6 : parent.width - width - 6
                    target: window
                    reversed: window.buttonsLeft
                    onCloseRequested: window.closeRequested()
                }

                // .nav in the design.
                Rectangle {
                    id: nav
                    visible: !!window.history
                    x: window.buttonsLeft && buttons.visible ? buttons.x + buttons.width + 6 : 6
                    anchors.verticalCenter: parent.verticalCenter
                    width: visible ? arrows.width : 0
                    height: 30
                    radius: 15
                    color: Theme.fill
                    border.width: 1
                    border.color: Theme.line

                    Row {
                        id: arrows

                        Repeater {
                            model: [
                                { step: -1, path: Icons.chevronLeft, label: Tr.i18nc("button in the header", "Back") },
                                { step: 1, path: Icons.chevronRight, label: Tr.i18nc("button in the header", "Forward") }
                            ]

                            Rectangle {
                                id: arrow
                                required property var modelData
                                function go() {
                                    if (modelData.step < 0)
                                        window.history.back()
                                    else
                                        window.history.forward()
                                }
                                width: 32
                                height: 30
                                radius: 15
                                enabled: !!window.history
                                    && (modelData.step < 0 ? window.history.canGoBack : window.history.canGoForward)
                                opacity: enabled ? 1 : .3
                                color: mouse.containsMouse && enabled ? Theme.fill2 : "transparent"
                                border.width: activeFocus ? 2 : 0
                                border.color: Theme.accent
                                activeFocusOnTab: enabled
                                Keys.onReturnPressed: go()
                                Keys.onSpacePressed: go()
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.label

                                Icon { anchors.centerIn: parent; path: arrow.modelData.path }
                                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: arrow.go() }
                            }
                        }
                    }
                }

                Item {
                    id: headerTools
                    x: nav.x + nav.width + 8
                    width: (window.buttonsLeft || !buttons.visible ? parent.width - 6 : buttons.x - 8) - x
                    height: parent.height
                }

                Text {
                    visible: headerTools.children.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    x: nav.x + nav.width + 10
                    width: (window.buttonsLeft ? parent.width - 8 : buttons.x - 8) - x
                    elide: Text.ElideRight
                    text: window.heading
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
                }
            }

            Item {
                id: stripItem
                anchors { left: parent.left; right: parent.right; top: bar.bottom }
                height: children.length && children[0].visible ? children[0].height : 0
            }

            Item {
                anchors { left: parent.left; right: parent.right; top: stripItem.bottom; bottom: parent.bottom }
                clip: true

                Item {
                    id: body
                    width: parent.width
                    height: parent.height
                    transform: Translate { id: shift }
                }
            }
        }
    }

    // While a dialog is open (DialogSheet.qml): the window dimmed, without the part under the
    // dialog's glass, which shows that part blurred. below itself is not drawn then; it stays
    // where it is, and is live.
    ShaderEffectSource {
        id: snapshot
        anchors.fill: parent
        visible: false
        sourceItem: dialogs.cut ? below : null
        hideSource: true
    }
    Loader {
        anchors.fill: parent
        active: dialogs.cut !== null
        sourceComponent: ShaderEffect {
            readonly property var source: snapshot
            readonly property real windowCorner: Math.max(.01, window.corner)
            readonly property real corner: dialogs.cut?.shape.corner ?? 1
            readonly property real roundness: dialogs.cut?.shape.roundness ?? 2
            readonly property real shown: dialogs.cut?.shown ?? 0
            readonly property size extent: Qt.size(width, height)
            // Dialogs stand in the middle.
            readonly property real grown: dialogs.cut?.scale ?? 1
            readonly property real w: (dialogs.cut?.width ?? 0) * grown
            readonly property real h: (dialogs.cut?.height ?? 0) * grown
            readonly property vector4d hole: Qt.vector4d((width - w) / 2, (height - h) / 2, w, h)
            readonly property color dim: dialogs.cut?.dim ?? "transparent"
            fragmentShader: "shaders/sheetcut.frag.qsb"
        }
    }

    Item {
        id: dialogs
        // For DialogSheet.qml, which finds it by this.
        readonly property bool dialogHost: true
        readonly property Item backdrop: below
        // The dialog open, and whether something else of the overlay is under it.
        property Item sheet: null
        property bool covered: window.overlayCovered
        readonly property Item cut: sheet?.cutting ? sheet : null
        anchors.fill: parent
        z: 1
    }

    // The side buttons of a mouse.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onClicked: event => {
            if (!window.history)
                return
            if (event.button === Qt.BackButton)
                window.history.back()
            else
                window.history.forward()
        }
    }
}
