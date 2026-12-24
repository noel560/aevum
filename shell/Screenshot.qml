import QtCore
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "accent.js" as Accent

// The screenshot tool (instead of Spectacle). The whole desktop is taken first and shown frozen
// on every screen; on it one picks an area, a window or a screen. The picture always goes to the
// clipboard, and unless "Copy only" is chosen it is saved to Pictures/Screenshots. The pixels
// come from KWin's ScreenShot2 through tools/screenshot (aevum-screenshot), which answers with a
// JSON line; every outcome ends in a notification, failures too.
Scope {
    id: tool

    readonly property string helper: Quickshell.env("AEVUM_SCREENSHOT_HELPER") || "/usr/local/lib/aevum/aevum-screenshot"
    readonly property string frozenFile: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/aevum-screenshot-frozen.ppm"

    property bool open: false
    // Whether the helper is installed; without it the control center has no button for this.
    property bool available: false
    Process {
        running: true
        command: ["test", "-x", tool.helper]
        onExited: code => tool.available = code === 0
    }
    property bool busy: false
    // area, window or screen
    property string mode: "area"
    // false: clipboard only. Kept for the session.
    property bool save: true
    // The frozen picture's pixels per logical pixel, and the desktop's top left corner.
    property real factor: 1
    property point origin: Qt.point(0, 0)
    // Changes the frozen picture's URL so the image is read again.
    property int shot: 0

    // The picker: Print and the control center (in the mode used last), Meta+Shift+S (area).
    function start(startMode) {
        if (busy || open)
            return
        busy = true
        if (startMode)
            mode = startMode
        freeze.exec([helper, "freeze", frozenFile])
    }
    // Shift+Print, Alt+Print: at once, without the picker. kind: screen (the active one) or active (window).
    function instant(kind) {
        if (busy || open)
            return
        busy = true
        take([kind])
    }
    function cancel() {
        open = false
        busy = false
        Quickshell.execDetached(["rm", "-f", frozenFile])
    }

    // An area of the desktop in global logical coordinates, cut from the frozen picture.
    function takeArea(r) {
        const x = Math.round((r.x - origin.x) * factor), y = Math.round((r.y - origin.y) * factor)
        const w = Math.round((r.x + r.width - origin.x) * factor) - x
        const h = Math.round((r.y + r.height - origin.y) * factor) - y
        if (w < 1 || h < 1)
            return
        open = false
        take(["crop", frozenFile, x, y, w, h].map(String))
    }
    function takeWindow(windowId) {
        open = false
        take(["window", windowId])
    }

    function take(args) {
        let saveArgs = []
        if (save) {
            const pictures = decodeURIComponent(String(StandardPaths.writableLocation(StandardPaths.PicturesLocation)).replace(/^file:\/\//, ""))
            const name = Tr.i18nc("file name of a screenshot; %1 is the date and time", "Screenshot %1",
                Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm.ss"))
            saveArgs = ["--folder", pictures + "/" + Tr.i18nc("folder in Pictures", "Screenshots"), "--name", name]
        }
        capture.exec([helper].concat(args, saveArgs))
    }

    function answer(text) {
        try {
            return JSON.parse(text.trim().split("\n").pop())
        } catch (e) {
            return { error: "capture", detail: text }
        }
    }

    function failed(result) {
        busy = false
        if (result.error === "cancelled")
            return
        const why = result.error === "gone" ? Tr.i18n("The window has closed.")
            : result.error === "save" ? Tr.i18n("The picture could not be saved: %1", result.detail || "")
            : result.error === "denied" ? Tr.i18n("The system did not allow taking the picture.")
            : Tr.i18n("The screen could not be read.")
        notify(["--urgency=critical", "--icon=dialog-error", Tr.i18n("No screenshot was taken"), why])
    }

    function done(result) {
        busy = false
        Sounds.play("shutter")
        const title = result.saved ? Tr.i18n("Screenshot saved") : Tr.i18n("Screenshot copied")
        const body = !result.clipboard ? Tr.i18n("Saved to Pictures, but it could not be put on the clipboard.")
            : result.saved ? Tr.i18n("It is in Pictures, and on the clipboard too.")
            : Tr.i18n("Paste it with Ctrl+V.")
        const actions = result.saved ? ["--action=default=" + Tr.i18n("Open"), "--action=folder=" + Tr.i18n("Show in folder")] : []
        // The shutter was the sound of this one.
        notify(["--icon=camera-photo", "--hint=boolean:suppress-sound:true", "--hint=string:image-path:file://" + encodeURI(result.path)].concat(actions, [title, body]),
            result.saved ? result.path : "")
    }

    // notify-send waits for a click when there are actions; one process per notification.
    Component {
        id: notifier
        Process {
            property string path
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    const action = text.trim()
                    if (action === "default")
                        Quickshell.execDetached(["xdg-open", path])
                    else if (action === "folder")
                        FilesApp.open(path)
                }
            }
            onExited: destroy()
        }
    }
    function notify(args, path) {
        notifier.createObject(tool, { path: path || "", command: ["notify-send", "--app-name=" + Tr.i18n("Screenshot"),
            "--hint=string:desktop-entry:" + NotificationApps.own].concat(args) })
    }

    Process {
        id: freeze
        stdout: StdioCollector {
            onStreamFinished: {
                const result = tool.answer(text)
                if (result.error)
                    return tool.failed(result)
                const screens = Quickshell.screens
                const left = Math.min(...screens.map(s => s.x)), top = Math.min(...screens.map(s => s.y))
                const right = Math.max(...screens.map(s => s.x + s.width))
                tool.origin = Qt.point(left, top)
                tool.factor = result.width / (right - left)
                tool.shot++
                tool.open = true
            }
        }
    }
    Process {
        id: capture
        stdout: StdioCollector {
            onStreamFinished: {
                const result = tool.answer(text)
                Quickshell.execDetached(["rm", "-f", tool.frozenFile])
                if (result.error)
                    tool.failed(result)
                else
                    tool.done(result)
            }
        }
    }

    IpcHandler {
        target: "screenshot"
        // qs ipc call screenshot start area|window|screen
        function start(mode: string): void { tool.start(mode) }
        // The Screenshot app (org.aevum.screenshot-tool.desktop, from the dock or the launcher):
        // the picker with the last mode, a moment later so the closing launcher is not in it.
        function pick(): void { pickTimer.restart() }
        // qs ipc call screenshot instant screen|active
        function instant(kind: string): void { tool.instant(kind) }
        function cancel(): void { if (tool.open) tool.cancel() }
        function state(): string { return JSON.stringify({ open: tool.open, busy: tool.busy, mode: tool.mode, save: tool.save, factor: tool.factor }) }
        // Global logical coordinates, as a drag would give them.
        function area(x: int, y: int, w: int, h: int): void { if (tool.open) tool.takeArea(Qt.rect(x, y, w, h)) }
        function windowAt(x: int, y: int): void { const w = Windows.windowAt(x, y); if (tool.open && w) tool.takeWindow(w.windowId) }
        function setSave(on: bool): void { tool.save = on }
        // For measuring contrast: the bar without its labels and icons.
        function bare(on: bool): void { tool.bare = on }
    }
    property bool bare: false

    Timer { id: pickTimer; interval: 300; onTriggered: tool.start("") }

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData

            // Not an OverlayWindow: the popup effect would fade and slide the frozen picture. The
            // "dock" namespace is one KWin's own effects do not animate either (see CLAUDE.md).
            PanelWindow {
                id: win
                SchemePalette { item: win.contentItem }
                readonly property var modelData: screenScope.modelData
                screen: modelData
                visible: tool.open
                color: "black"
                anchors { top: true; bottom: true; left: true; right: true }
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "dock"
                // The keys go to the bar's window: KWin raises the window with the keyboard
                // within its layer, and the bar must stay above the picture.
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

                // The pointer, in this window and globally.
                property point pointer: Qt.point(-1, -1)
                readonly property point global: Qt.point(pointer.x + modelData.x, pointer.y + modelData.y)
                property bool dragging: false
                property point from
                readonly property var hovered: tool.mode === "window" && pointer.x >= 0 ? Windows.windowAt(global.x, global.y) : null
                // What would be taken, in this window's coordinates.
                readonly property rect target: {
                    if (tool.mode === "area")
                        return dragging ? Qt.rect(Math.min(from.x, pointer.x), Math.min(from.y, pointer.y),
                            Math.abs(pointer.x - from.x), Math.abs(pointer.y - from.y)) : Qt.rect(0, 0, 0, 0)
                    if (tool.mode === "screen")
                        return pointer.x >= 0 ? Qt.rect(0, 0, width, height) : Qt.rect(0, 0, 0, 0)
                    if (hovered)
                        return Qt.rect(hovered.geometry.x - modelData.x, hovered.geometry.y - modelData.y, hovered.geometry.width, hovered.geometry.height)
                    return Qt.rect(0, 0, 0, 0)
                }

                onVisibleChanged: {
                    dragging = false
                    pointer = Qt.point(-1, -1)
                }

                Image {
                    anchors.fill: parent
                    cache: false
                    asynchronous: false
                    smooth: true
                    source: tool.shot ? "file://" + tool.frozenFile + "?" + tool.shot : ""
                    sourceClipRect: Qt.rect((win.modelData.x - tool.origin.x) * tool.factor, (win.modelData.y - tool.origin.y) * tool.factor,
                        win.modelData.width * tool.factor, win.modelData.height * tool.factor)
                }

                // Dimmed outside what would be taken.
                Item {
                    anchors.fill: parent
                    readonly property rect t: win.target
                    readonly property color shade: Qt.rgba(0, 8 / 255, 35 / 255, .4)
                    Rectangle { color: parent.shade; x: 0; y: 0; width: parent.width; height: Math.max(0, parent.t.y) }
                    Rectangle { color: parent.shade; x: 0; y: parent.t.y + parent.t.height; width: parent.width; height: Math.max(0, parent.height - y) }
                    Rectangle { color: parent.shade; x: 0; y: parent.t.y; width: Math.max(0, parent.t.x); height: parent.t.height }
                    Rectangle { color: parent.shade; x: parent.t.x + parent.t.width; y: parent.t.y; width: Math.max(0, parent.width - x); height: parent.t.height }
                    Rectangle {
                        visible: parent.t.width > 0
                        x: parent.t.x - 1; y: parent.t.y - 1
                        width: parent.t.width + 2; height: parent.t.height + 2
                        color: "transparent"
                        border { width: 2; color: Theme.accent }
                    }
                }

                // The size of the area while dragging.
                Rectangle {
                    visible: win.dragging && win.target.width > 0
                    x: Math.min(win.target.x, win.width - width - 8)
                    y: win.target.y + win.target.height + 8 + height > win.height ? win.target.y - height - 8 : win.target.y + win.target.height + 8
                    width: size.implicitWidth + 16
                    height: 26
                    radius: 13
                    color: Qt.rgba(0, 0, 0, .65)
                    Text {
                        id: size
                        anchors.centerIn: parent
                        text: Math.round(win.target.width * tool.factor) + " × " + Math.round(win.target.height * tool.factor)
                        color: "white"
                        font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: tool.mode === "area" ? Qt.CrossCursor : Qt.PointingHandCursor
                    onPositionChanged: mouse => win.pointer = Qt.point(mouse.x, mouse.y)
                    onExited: if (!win.dragging) win.pointer = Qt.point(-1, -1)
                    onPressed: mouse => {
                        win.pointer = Qt.point(mouse.x, mouse.y)
                        if (tool.mode === "area") {
                            win.from = win.pointer
                            win.dragging = true
                        }
                    }
                    onReleased: mouse => {
                        if (mouse.button !== Qt.LeftButton)
                            return
                        if (tool.mode === "area") {
                            // A copy: a rect read from a property stays bound to it, and would
                            // read 0×0 once dragging is false.
                            const t = Qt.rect(win.target.x, win.target.y, win.target.width, win.target.height)
                            win.dragging = false
                            if (t.width >= 4 && t.height >= 4)
                                tool.takeArea(Qt.rect(t.x + win.modelData.x, t.y + win.modelData.y, t.width, t.height))
                        } else if (tool.mode === "screen") {
                            tool.takeArea(Qt.rect(win.modelData.x, win.modelData.y, win.width, win.height))
                        } else if (win.hovered) {
                            tool.takeWindow(win.hovered.windowId)
                        }
                    }
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => { if (mouse.button === Qt.RightButton) tool.cancel() }
                }


            }

            // The bar: a window of its own above the picture. In the picture's window the glass
            // would blur the live desktop behind that window, which the opaque frozen picture then
            // covers again: no blur, lens or tone, just the sharp picture under a faint tint. Here it
            // blurs the frozen, dimmed picture, like the taskbar its background. Not an OverlayWindow
            // either (see above). It has the keyboard, so KWin keeps it above the picture.
            PanelWindow {
                id: barWin
                SchemePalette { item: barWin.contentItem }
                screen: screenScope.modelData
                visible: tool.open
                color: "transparent"
                // Room for the shadow.
                readonly property int pad: 40
                implicitWidth: bar.width + 2 * pad
                implicitHeight: bar.height + 2 * pad
                anchors.bottom: true
                // Above the taskbar or the dock, where they are in the picture.
                margins.bottom: Math.max(0, (Layout.dock && Layout.dockEdge === "bottom" ? Theme.dockBottom + Theme.dockHeight
                    : Layout.reserved("bottom", false, screenScope.modelData)) + 16 - pad, 40 - pad)
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "dock"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
                // Clicks beside the bar (the shadow's room) go to the picture.
                mask: Region { item: bar }

                onVisibleChanged: if (visible) keys.forceActiveFocus()

                Item {
                    id: keys
                    focus: true
                    Keys.onEscapePressed: tool.cancel()
                    // Enter takes the screen under the pointer in any mode.
                    Keys.onReturnPressed: tool.takeArea(Qt.rect(win.modelData.x, win.modelData.y, win.width, win.height))
                    Keys.onEnterPressed: tool.takeArea(Qt.rect(win.modelData.x, win.modelData.y, win.width, win.height))
                    Keys.onTabPressed: tool.mode = { area: "window", window: "screen", screen: "area" }[tool.mode]
                }

                // The bar: what to take, save or copy only, cancel. Out of the way while dragging.
                Glass {
                    id: bar
                    visible: !win.dragging
                    x: barWin.pad
                    y: barWin.pad
                    width: row.implicitWidth + 16
                    height: 56
                    radius: 28
                    level: "glass"
                    textShadow: true

                    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: win.pointer = Qt.point(-1, -1) }

                    Row {
                        id: row
                        anchors.centerIn: parent
                        spacing: 4

                        Repeater {
                            model: [
                                { mode: "area", label: Tr.i18nc("screenshot of", "Area"), icon: Icons.scan },
                                { mode: "window", label: Tr.i18nc("screenshot of", "Window"), icon: Icons.appWindow },
                                { mode: "screen", label: Tr.i18nc("screenshot of", "Screen"), icon: Icons.monitor }
                            ]
                            Choice {
                                required property var modelData
                                label: modelData.label
                                icon: modelData.icon
                                selected: tool.mode === modelData.mode
                                onActivated: tool.mode = modelData.mode
                            }
                        }
                        Rectangle { width: 1; height: 28; anchors.verticalCenter: parent.verticalCenter; color: palette.shadow }
                        Choice {
                            label: tool.save ? Tr.i18n("Save and copy") : Tr.i18n("Copy only")
                            icon: tool.save ? Icons.download : Icons.clipboard
                            onActivated: tool.save = !tool.save
                        }
                        Choice {
                            label: Tr.i18n("Cancel")
                            icon: Icons.x
                            onActivated: tool.cancel()
                        }
                    }
                }

                BackgroundEffect.blurRegion: Region { item: bar.visible ? bar : null; radius: bar.radius }
            }
        }
    }

    component Choice: Rectangle {
        id: choice
        property string label
        property string icon
        property bool selected: false
        signal activated()
        width: content.implicitWidth + 24
        height: 40
        radius: 20
        // The accent darkened until white text on it reaches 4.5:1 (the default blue is 4.1).
        color: selected ? Accent.ink(String(Theme.accent), false) : mouse.pressed ? palette.dark : mouse.containsMouse ? palette.mid : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: label
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 8
            opacity: tool.bare ? 0 : 1
            Icon { anchors.verticalCenter: parent.verticalCenter; path: choice.icon; color: choice.selected ? "white" : palette.windowText }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: choice.label
                color: choice.selected ? "white" : palette.windowText
                font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
            }
        }
        MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: choice.activated() }
    }
}
