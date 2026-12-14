import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Keyboard shortcuts: the ones that work in Aevum, in groups, and the user's own commands.
// Only in a session with its own shortcut file (session/aevum-shortcuts): otherwise changes
// would reach the Plasma session.
Page {
    id: page

    readonly property bool available: Quickshell.env("AEVUM_SHORTCUTS") === "1"
    targets: ({ shortcuts: search, ownShortcuts: ownSection })
    onVisibleChanged: {
        stop()
        adding = false
        if (visible)
            store.load()
    }
    Component.onCompleted: if (visible) store.load()

    ShortcutStore { id: store }
    LocaleSettings { id: locale }

    // "component|name" being recorded, and what stands in the way of the recorded key.
    property string recording: ""
    property string complaint: ""
    property var clash: null     // { id, keys, others: [id] }

    function record(id) {
        clash = null
        complaint = ""
        recording = id
        recorder.metaOnly = false
        recorder.forceActiveFocus()
    }
    function stop() {
        recording = ""
        complaint = ""
        clash = null
    }

    // Actions that do nothing here: their keys can be taken without asking.
    function idle(id) {
        const [component, name] = id.split("|")
        return component === "ActivityManager" || (component === "plasmashell" && name !== "activate application launcher")
            || (component === "ksmserver" && name !== "Lock Session" && name !== "Log Out")
    }
    function usersOf(keys, except) {
        return Object.keys(store.actions).filter(id => id !== except
            && store.actions[id].keys.some(key => keys.includes(key)))
    }
    function assign(id, keys) {
        const others = usersOf(keys, id)
        const asked = others.filter(other => !idle(other))
        stop()
        if (asked.length)
            clash = { id: id, keys: keys, others: others }
        else
            take(id, keys, others)
    }
    function take(id, keys, others) {
        clash = null
        store.apply(others.map(other => ({ id: other, keys: store.actions[other].keys.filter(k => !keys.includes(k)) }))
                    .concat([{ id: id, keys: keys, friendly: nameOf(id) }]))
    }

    // Actions without a default of their own in KDE: ours, and the volume keys.
    readonly property var ownDefaults: ({
        "plasmashell|activate application launcher": [store.metaAlone, store.altKey | 0x01000030],
        "aevum|search": [store.metaKey | 0x20],
        "aevum|display": [store.metaKey | 0x50, 0x010000d1],
        "aevum|files": [store.metaKey | 0x45],
        "ksmserver|Log Out": [store.ctrlKey | store.altKey | 0x01000007],
        "kmix|increase_volume": [0x01000072], "kmix|decrease_volume": [0x01000070],
        "kmix|mute": [0x01000071], "kmix|mic_mute": [0x01000113],
        "mediacontrol|playpausemedia": [0x01000080], "mediacontrol|stopmedia": [0x01000081],
        "mediacontrol|nextmedia": [0x01000083], "mediacontrol|previousmedia": [0x01000082]
    })
    function defaultsOf(id) { return ownDefaults[id] ?? store.actions[id]?.defaults ?? [] }
    function differs(id) {
        const now = (store.actions[id]?.keys ?? []).slice().sort()
        return now.join() !== defaultsOf(id).slice().sort().join()
    }

    // The catalogue: only what works in this session, under names people understand.
    readonly property var catalogue: {
        const item = (id, name) => ({ id: id, name: name })
        const kwin = (action, name) => item("kwin|" + action, name)
        const several = Quickshell.screens.length > 1
        const spectacle = (action, name) => item("org.kde.spectacle.desktop|" + action, name)
        return [
            { title: Tr.i18nc("group of shortcuts", "Aevum"), items: [
                item("plasmashell|activate application launcher", Tr.i18n("Open the app launcher")),
                item("aevum|search", Tr.i18n("Search apps and commands")),
                item("aevum|display", Tr.i18n("Switch between screen setups")),
                item("ksmserver|Lock Session", Tr.i18n("Lock the screen")),
                item("ksmserver|Log Out", Tr.i18n("Shut down or log out"))
            ].concat(locale.layouts.length > 1 ? [
                item("KDE Keyboard Layout Switcher|Switch to Next Keyboard Layout", Tr.i18n("Next keyboard layout")),
                item("KDE Keyboard Layout Switcher|Switch to Last-Used Keyboard Layout", Tr.i18n("Last used keyboard layout"))
            ] : []) },
            { title: Tr.i18nc("group of shortcuts", "Windows"), items: [
                kwin("Walk Through Windows", Tr.i18n("Switch to the next window")),
                kwin("Walk Through Windows (Reverse)", Tr.i18n("Switch to the previous window")),
                kwin("Walk Through Windows of Current Application", Tr.i18n("Next window of the same app")),
                kwin("Window Close", Tr.i18n("Close the window")),
                kwin("Window Maximize", Tr.i18n("Maximize the window")),
                kwin("Window Minimize", Tr.i18n("Minimize the window")),
                kwin("Window Restore", Tr.i18n("Restore the window")),
                kwin("Window Fullscreen", Tr.i18n("Full screen")),
                kwin("Window Quick Tile Left", Tr.i18n("Snap to the left half")),
                kwin("Window Quick Tile Right", Tr.i18n("Snap to the right half")),
                kwin("Window Quick Tile Top", Tr.i18n("Snap to the top half")),
                kwin("Window Quick Tile Bottom", Tr.i18n("Snap to the bottom half")),
                kwin("Window Move", Tr.i18n("Move the window with the keyboard")),
                kwin("Window Resize", Tr.i18n("Resize the window with the keyboard")),
                kwin("Window Above Other Windows", Tr.i18n("Keep the window on top"))
            ].concat(several ? [
                kwin("Window to Next Screen", Tr.i18n("Move to the next screen")),
                kwin("Window to Previous Screen", Tr.i18n("Move to the previous screen"))
            ] : []).concat([
                kwin("Switch Window Left", Tr.i18n("Go to the window on the left")),
                kwin("Switch Window Right", Tr.i18n("Go to the window on the right")),
                kwin("Switch Window Up", Tr.i18n("Go to the window above")),
                kwin("Switch Window Down", Tr.i18n("Go to the window below")),
                kwin("Activate Window Demanding Attention", Tr.i18n("Go to the window asking for attention")),
                kwin("Kill Window", Tr.i18n("Force a frozen window to close"))
            ]) },
            { title: Tr.i18nc("group of shortcuts", "Desktop and zoom"), items: [
                kwin("Show Desktop", Tr.i18n("Show the desktop")),
                kwin("view_zoom_in", Tr.i18n("Zoom in")),
                kwin("view_zoom_out", Tr.i18n("Zoom out")),
                kwin("view_actual_size", Tr.i18n("Zoom back to normal"))
            ] },
            { title: Tr.i18nc("group of shortcuts", "Apps"), items: [
                item("aevum|files", Tr.i18n("Open the file manager")),
                item("org.kde.konsole.desktop|_launch", Tr.i18n("Open the terminal"))
            ] },
            { title: Tr.i18nc("group of shortcuts", "Screenshots and recording"), items: [
                spectacle("_launch", Tr.i18n("Take a screenshot")),
                spectacle("FullScreenScreenShot", Tr.i18n("Capture the whole screen")),
                spectacle("ActiveWindowScreenShot", Tr.i18n("Capture the active window")),
                spectacle("RectangularRegionScreenShot", Tr.i18n("Capture a selected area")),
                spectacle("RecordScreen", Tr.i18n("Record the screen")),
                spectacle("RecordRegion", Tr.i18n("Record a selected area"))
            ] },
            { title: Tr.i18nc("group of shortcuts", "Sound, media and brightness"), items: [
                item("kmix|increase_volume", Tr.i18n("Volume up")),
                item("kmix|decrease_volume", Tr.i18n("Volume down")),
                item("kmix|mute", Tr.i18n("Mute the sound")),
                item("kmix|mic_mute", Tr.i18n("Mute the microphone")),
                item("mediacontrol|playpausemedia", Tr.i18n("Play or pause")),
                item("mediacontrol|nextmedia", Tr.i18n("Next track")),
                item("mediacontrol|previousmedia", Tr.i18n("Previous track")),
                item("mediacontrol|stopmedia", Tr.i18n("Stop playback"))
            ].concat(Backlight.available ? [
                item("org_kde_powerdevil|Increase Screen Brightness", Tr.i18n("Brightness up")),
                item("org_kde_powerdevil|Decrease Screen Brightness", Tr.i18n("Brightness down"))
            ] : []) }
        ]
    }

    // Not in the row's own handler: removing the command destroys the row.
    function removeOwn(id) {
        stop()
        store.unregister("aevum", id)
        CustomCommands.remove(id)
    }

    function nameOf(id) {
        for (const group of catalogue)
            for (const entry of group.items)
                if (entry.id === id)
                    return entry.name
        const own = CustomCommands.list.find(command => "aevum|" + command.id === id)
        return own?.name ?? store.actions[id]?.friendly ?? id
    }

    // The search field matches the name or the keys.
    function matches(name, id) {
        const words = Apps.fold(search.text).split(" ").filter(w => w)
        const keys = (store.actions[id]?.keys ?? []).map(store.describe).join(" ")
        const all = Apps.fold(name + " " + keys)
        return words.every(word => all.includes(word))
    }
    function shown(items) { return items.filter(entry => store.actions[entry.id] && matches(entry.name, entry.id)) }

    // Takes the keys while recording. KWin lets them through only with the inhibitor.
    Item {
        id: recorder
        property bool metaOnly: false
        onActiveFocusChanged: if (!activeFocus) page.recording = ""

        Keys.onPressed: event => {
            if (!page.recording)
                return
            event.accepted = true
            if (event.isAutoRepeat)
                return
            metaOnly = event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R
            if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
                page.stop()
                return
            }
            const key = store.pressed(event)
            if (key > 0)
                page.assign(page.recording, [key])
            else if (key < 0)
                page.complaint = Tr.i18n("Hold Super, Ctrl or Alt together with this key.")
        }
        Keys.onReleased: event => {
            // Super on its own can open the launcher.
            if (metaOnly && page.recording === "plasmashell|activate application launcher") {
                event.accepted = true
                page.assign(page.recording, [store.metaAlone])
            }
            metaOnly = false
        }
    }

    ShortcutInhibitor {
        window: page.QsWindow.window
        enabled: page.recording !== ""
    }

    component Row_: ShortcutRow {
        id: row
        property string actionId
        keys: (store.actions[actionId]?.keys ?? []).map(store.describe)
        recording: page.recording === actionId
        complaint: recording ? page.complaint : ""
        conflict: page.clash?.id === actionId
            ? Tr.i18n("%1 is already used by: %2", page.clash.keys.map(store.describe).join(", "),
                      page.clash.others.filter(other => !page.idle(other)).map(page.nameOf).join(", "))
            : ""
        onRecord: page.record(actionId)
        onCancel: page.stop()
        onTurnOff: {
            page.stop()
            store.apply([{ id: actionId, keys: [], friendly: page.nameOf(actionId) }])
        }
        onRestore: page.assign(actionId, page.defaultsOf(actionId))
        onReplace: page.take(page.clash.id, page.clash.keys, page.clash.others)
    }

    Item {
        width: parent.width
        height: 56

        SearchField {
            id: search
            function flash() { focusInput() }
            x: 14
            y: 10
            width: Math.min(360, parent.width - 28)
        }
    }

    Repeater {
        // By index, so that the rows stay while their keys change.
        model: page.catalogue.length
        Section {
            id: section
            required property int index
            readonly property var group: page.catalogue[index]
            readonly property var items: page.shown(group.items)
            visible: items.length > 0
            width: parent.width
            title: group.title

            Card {
                width: parent.width
                Repeater {
                    model: section.items
                    Row_ {
                        required property var modelData
                        actionId: modelData.id
                        text: modelData.name
                        changed: page.differs(modelData.id)
                    }
                }
            }
        }
    }

    property bool adding: false
    property string kind: "app"
    property string app: ""

    Section {
        id: ownSection
        readonly property var items: CustomCommands.list.filter(item => page.matches(item.name, "aevum|" + item.id))
        visible: search.text === "" || items.length > 0
        width: parent.width
        title: Tr.i18n("Your own shortcuts")
        note: Tr.i18n("Open an app or run a command with keys of your choice.")

        Card {
            width: parent.width

            Repeater {
                model: ownSection.items
                Row_ {
                    required property var modelData
                    actionId: "aevum|" + modelData.id
                    text: modelData.name
                    removable: true
                    onRemove: page.removeOwn(modelData.id)
                }
            }

            Item {
                visible: !page.adding
                width: parent.width
                height: 44
                TextButton {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Tr.i18n("Add a shortcut")
                    outlined: true
                    onClicked: {
                        page.stop()
                        page.adding = true
                        page.kind = "app"
                        page.app = ""
                        name.text = ""
                        command.text = ""
                        Qt.callLater(() => page.show(form))
                    }
                }
            }

            Column {
                id: form
                visible: page.adding
                width: parent.width
                topPadding: 8
                bottomPadding: 8
                spacing: 10
                // The form grows and shrinks with its kind: keep its buttons in view.
                onHeightChanged: if (page.adding) Qt.callLater(() => page.show(form))

                function create() {
                    const app = page.kind === "app" ? page.app : ""
                    const line = app ? "" : command.text.trim()
                    if (!app && !line)
                        return
                    const title = app ? Apps.appName(app) : name.text.trim() || line
                    const id = CustomCommands.add(title, app, line)
                    page.adding = false
                    // Known to the store at once, so that the keys can be set.
                    store.apply([{ id: "aevum|" + id, keys: [], friendly: title }])
                    page.record("aevum|" + id)
                }

                Segmented {
                    options: [{ value: "app", label: Tr.i18nc("what a shortcut does", "Open an app") },
                              { value: "command", label: Tr.i18nc("what a shortcut does", "Run a command") }]
                    value: page.kind
                    onPicked: value => page.kind = value
                }
                PickerRow {
                    visible: page.kind === "app"
                    text: Tr.i18nc("a program", "App")
                    options: page.adding ? Apps.list.map(entry => ({ value: entry.id, label: Apps.nameOf(entry) })) : []
                    value: page.app
                    placeholder: Tr.i18nc("button of a list", "Choose")
                    onPicked: value => page.app = value
                    onExpanded: item => page.show(item)
                }
                Field {
                    id: command
                    visible: page.kind === "command"
                    placeholder: Tr.i18n("Command, for example: firefox --private-window")
                    onAccepted: form.create()
                }
                Field {
                    id: name
                    visible: page.kind === "command"
                    placeholder: Tr.i18nc("name of a new shortcut", "Name")
                    onAccepted: form.create()
                }
                Row {
                    spacing: 6
                    TextButton {
                        text: Tr.i18n("Add and choose the keys")
                        primary: true
                        enabled: page.kind === "app" ? page.app !== "" : command.text.trim() !== ""
                        onClicked: form.create()
                    }
                    TextButton {
                        text: Tr.i18n("Cancel")
                        outlined: true
                        onClicked: page.adding = false
                    }
                }
            }
        }
    }

    component Field: Rectangle {
        property alias text: input.text
        property string placeholder
        signal accepted()
        width: parent.width
        height: 34
        radius: 10
        color: Theme.fill2
        border { width: input.activeFocus ? 2 : 1; color: input.activeFocus ? Theme.accent : Theme.line }

        TextInput {
            id: input
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            verticalAlignment: TextInput.AlignVCenter
            onAccepted: parent.accepted()
            activeFocusOnTab: true
            clip: true
            color: Theme.txt
            selectionColor: Theme.accent
            selectedTextColor: "white"
            font { family: Theme.font; pixelSize: Theme.fontSize }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !input.text && !input.preeditText
                width: parent.width
                elide: Text.ElideRight
                text: parent.parent.placeholder
                color: Theme.sub
                font: input.font
            }
        }
    }
}
