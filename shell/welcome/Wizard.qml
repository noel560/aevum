import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."
import "../settings"

// The panel of the first start wizard (design/welcome.html, variant B). The settings behind the
// steps are those of Aevum Settings; the desktop beside the panel is the running shell, which
// follows them. Every choice applies at once; "Skip" puts the step back as it was when it was
// entered.
//
// Which steps there are:
//   language  not for a new account (it belongs to the whole computer), nor if the installer
//             has asked it
//   keyboard  not if the installer has asked it
//   Wi-Fi     only with an adapter
// A new account is one with the marker welcome-pending (from /etc/skel). The installer says
// what it asked and for whom in /etc/aevum/installer.conf:
//   user=<name>
//   asked=language keyboard
PanelWindow {
    id: wizard

    readonly property string marker: Config.dir + "/welcome-pending"
    property bool markerFound: false
    readonly property bool newAccount: markerFound || Quickshell.env("AEVUM_WELCOME_NEW") === "1"
    property string installerUser: ""
    property var installerAsked: []
    readonly property var asked: installerUser === Quickshell.env("USER") ? installerAsked : []

    FileView {
        path: wizard.marker
        blockLoading: true
        printErrors: false
        onLoaded: wizard.markerFound = true
    }
    FileView {
        path: Quickshell.env("AEVUM_INSTALLER_CONF") || "/etc/aevum/installer.conf"
        blockLoading: true
        printErrors: false
        onLoaded: {
            const user = text().match(/^user=(.+)$/m)
            const asked = text().match(/^asked=(.*)$/m)
            wizard.installerUser = user ? user[1].trim() : ""
            wizard.installerAsked = asked ? asked[1].trim().split(/\s+/) : []
        }
    }

    LocaleSettings { id: locale }

    // The layouts come from two places; a system without any must not keep the wizard away.
    property bool waited: false
    Timer { interval: 2000; running: true; onTriggered: wizard.waited = true }
    readonly property bool loaded: locale.probed && locale.generated.length > 0
        && (locale.layouts.length > 0 || waited)
    readonly property bool hasLanguage: locale.canWriteSystem && locale.languages.length > 1
        && !asked.includes("language")
        && !(newAccount && installerUser !== Quickshell.env("USER"))
    readonly property var steps: ["lang", "kb", "net", "look", "wall", "lay", "done"].filter(id =>
        id === "lang" ? hasLanguage
        : id === "kb" ? !asked.includes("keyboard")
        : id === "net" ? Net.wifi !== null
        : true)
    property string step: ""
    readonly property int index: steps.indexOf(step)
    // The values the step started with, for "Skip".
    property var keep: ({})

    onLoadedChanged: start()
    function start() {
        if (!loaded || step)
            return
        // Started again in another language: it goes on where it was.
        const from = Quickshell.env("AEVUM_WELCOME_STEP") || ""
        const kept = Quickshell.env("AEVUM_WELCOME_KEEP") || ""
        step = steps.includes(from) ? from : steps[0]
        keep = from === step && kept ? JSON.parse(kept) : snapshot()
    }

    function snapshot() {
        const layout = {}
        for (const key in Config.layoutDefaults)
            layout[key] = Config[key]
        return { language: locale.language, layouts: locale.layouts.slice(), dark: Theme.dark,
                 wallpaper: Config.wallpaper, layout: layout }
    }
    function enter(id) {
        step = id
        more = false
        keep = snapshot()
        body.contentY = 0
        panel.forceActiveFocus()
    }
    function after(id) { return steps[Math.min(steps.length - 1, steps.indexOf(id) + 1)] }
    function next() {
        if (switching || finishing)
            return
        if (step === "done")
            finish()
        else if (step !== "net" || online)
            enter(after(step))
    }
    function back() {
        if (!switching && index > 0)
            enter(steps[index - 1])
    }
    // Puts the step back as it was; true if that needs another language first.
    function restore() {
        if (step === "look" && Theme.dark !== keep.dark)
            Theme.setDark(keep.dark)
        if (step === "wall" && Config.wallpaper !== keep.wallpaper)
            Config.setWallpaper(keep.wallpaper)
        if (step === "lay" && !Config.isLayout(keep.layout))
            Config.setLayout(keep.layout)
        if ((step === "kb" || step === "lang") && keep.layouts.length && locale.layouts.join() !== keep.layouts.join())
            locale.setLayouts(keep.layouts.slice())
        return step === "lang" && keep.language !== "" && locale.language !== keep.language
    }
    function skip() {
        if (switching || finishing || step === "done")
            return
        const target = after(step)
        if (restore())
            switchLanguage(keep.language, target)
        else
            enter(target)
    }
    function skipAll() {
        if (switching || finishing)
            return
        restore()
        if (step === "lang" && keep.language !== "" && locale.language !== keep.language)
            locale.setLanguage(keep.language)
        finish()
    }

    // ── Language ────────────────────────────────────────────────────────────────────────
    // The system's language is changed, then the wizard starts again in it: a running program
    // cannot switch its translations. The rest of the session follows after a restart.
    property string switching: ""
    property string switchStep: ""
    readonly property bool relang: locale.restartNeeded

    function chooseLanguage(id) {
        if (switching || id === locale.language)
            return
        // The keyboard that goes with it, unless another one has been chosen.
        if (steps.includes("kb") && ["hu", "us"].includes(locale.layouts[0]))
            chooseLayout(id === "hu" ? "hu" : "us")
        switchLanguage(id, "lang")
    }
    function switchLanguage(id, target) {
        switching = id
        switchStep = target
        locale.setLanguage(id)
        settled.restart()
    }
    Connections {
        target: locale
        function onBusyChanged() { settled.restart() }
    }
    // busy drops for a moment between the helper and the re-reading of the system's values.
    Timer {
        id: settled
        interval: 300
        onTriggered: {
            if (locale.busy || !wizard.switching)
                return
            if (locale.failed === "language" || locale.language !== wizard.switching) {
                wizard.switching = ""
                return
            }
            const env = ["env", "LANGUAGE=" + (wizard.switching === "hu" ? "hu_HU" : "en_US"),
                         "AEVUM_WELCOME_STEP=" + wizard.switchStep,
                         "AEVUM_WELCOME_KEEP=" + (wizard.switchStep === "lang" ? JSON.stringify(wizard.keep) : ""),
                         "AEVUM_WELCOME_NEW=" + (wizard.newAccount ? "1" : "")]
            Quickshell.execDetached(env.concat(["qs", "--path", Quickshell.shellDir + "/welcome.qml"]))
            handOver.start()
        }
    }
    // The new one is drawn over this one, then this one leaves.
    Timer { id: handOver; interval: 900; onTriggered: Qt.quit() }

    // ── Keyboard ────────────────────────────────────────────────────────────────────────
    property bool more: false
    onMoreChanged: if (!more) search.text = ""
    readonly property string layout: locale.layouts[0] || ""
    // The chosen one goes first; the others the user has stay.
    function chooseLayout(id) {
        const list = locale.layouts.slice()
        if (id === list[0])
            return
        const at = list.indexOf(id)
        if (at >= 0)
            list.splice(at, 1)
        else
            list.shift()
        locale.setLayouts([id].concat(list))
    }
    readonly property string suggestions: {
        const usual = locale.language === "hu" || (Quickshell.env("LANGUAGE") || Quickshell.env("LANG") || "").startsWith("hu")
            ? ["hu", "hu:qwerty", "us"] : ["us", "gb", "hu"]
        return (usual.includes(layout) || !layout ? usual : [layout].concat(usual.slice(0, 2))).join()
    }
    // The top row of letters of the chosen layout (tools/keyrow).
    property var keys: []
    onLayoutChanged: readKeys()
    function readKeys() {
        if (!layout || keyrow.running)
            return
        keyrow.asked = layout
        keyrow.running = true
    }
    Process {
        id: keyrow
        property string asked
        command: [Quickshell.env("AEVUM_KEYROW") || "/usr/local/lib/aevum/aevum-keyrow", asked]
        stdout: StdioCollector {
            onStreamFinished: wizard.keys = text.trim() ? text.replace(/\n$/, "").split("\t") : []
        }
        onExited: if (asked !== wizard.layout) Qt.callLater(wizard.readKeys)
    }

    // ── Wi-Fi ───────────────────────────────────────────────────────────────────────────
    readonly property bool online: Net.active !== null || Net.wired
    Binding { target: Net; property: "scanning"; value: wizard.step === "net" }

    // ── Leaving ─────────────────────────────────────────────────────────────────────────
    property bool finishing: false
    property bool rebootAfter: false
    function finish() {
        finishing = true
        Quickshell.execDetached(["rm", "-f", marker])
        leave.start()
    }
    // A keyboard layout may still be on its way to the login screen.
    Timer {
        id: leave
        interval: 400
        repeat: true
        onTriggered: {
            if (locale.busy)
                return
            if (wizard.rebootAfter)
                SessionActions.reboot.action()
            Qt.quit()
        }
    }

    function describe() {
        return JSON.stringify({ step: step, steps: steps, newAccount: newAccount, layouts: locale.layouts,
                                language: locale.language, restartNeeded: relang, keys: keys.join(""),
                                switching: switching })
    }

    // ── Window ──────────────────────────────────────────────────────────────────────────
    // As wide as the panel and its shadow, at the left edge, between the bars; the desktop
    // beside it stays usable.
    screen: Quickshell.screens[0]
    visible: step !== "" && !finishing
    anchors { top: true; bottom: true; left: true }
    exclusiveZone: 0
    implicitWidth: panel.x + panel.width + 50
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "utility"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    mask: Region { item: panel }
    BackgroundEffect.blurRegion: Region { item: panel; radius: panel.radius }
    SchemePalette { item: wizard.contentItem }

    Glass {
        id: panel
        x: 20 + (Layout.dock && Layout.dockEdge === "left" ? Theme.dockHeight + Theme.dockBottom : 0)
        y: 8
        width: 436
        height: Math.max(360, Math.min(700, wizard.height - y
            - (Layout.dock && Layout.dockEdge === "bottom" ? Theme.dockHeight + Theme.dockBottom + 8 : 12)))
        radius: 28
        // Follows the system's mode, like the settings controls on it, with a dense cover.
        dark: Theme.dark
        color: Qt.alpha(Theme.tone("glassBase", darkness), .84)
        textShadow: true
        focus: true
        Keys.onReturnPressed: wizard.next()
        Keys.onEnterPressed: wizard.next()

        // Progress and "Skip everything".
        Item {
            id: head
            x: 24
            y: 16
            width: parent.width - 48
            height: 30
            visible: wizard.step !== "done"

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Repeater {
                    model: wizard.steps.length - 1
                    Item {
                        required property int index
                        width: 26
                        height: 20
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width
                            height: 5
                            radius: 2.5
                            color: index <= wizard.index ? Theme.accent : palette.windowText
                            opacity: index === wizard.index ? 1 : index < wizard.index ? .55 : .2
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: index < wizard.index
                            onClicked: wizard.enter(wizard.steps[index])
                        }
                    }
                }
            }
            Button {
                anchors { right: parent.right; rightMargin: -10; verticalCenter: parent.verticalCenter }
                height: 28
                quiet: true
                text: Tr.i18n("Skip everything")
                onClicked: wizard.skipAll()
            }
        }

        Flickable {
            id: body
            anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: foot.top; topMargin: 10; bottomMargin: 8 }
            contentWidth: width
            contentHeight: content.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: content
                x: 24
                width: body.width - 48
                spacing: 8
                enabled: !wizard.switching

                Image {
                    visible: wizard.step === "done" || wizard.index === 0
                    width: 60
                    height: 60
                    source: "../icons/launcher.svg"
                    sourceSize: Qt.size(width, height)
                }

                // Language
                Column {
                    visible: wizard.step === "lang"
                    width: parent.width
                    spacing: 8

                    Heading {
                        width: parent.width
                        title: Tr.i18n("Welcome to Aevum")
                        lead: Tr.i18n("A few quick questions to make this computer yours. Which language should we use?")
                    }
                    Repeater {
                        model: locale.languages
                        ChoiceRow {
                            required property var modelData
                            width: parent.width
                            label: modelData.label
                            selected: (wizard.switching || locale.language) === modelData.id
                            onPicked: wizard.chooseLanguage(modelData.id)
                        }
                    }
                    Note {
                        visible: wizard.relang
                        width: parent.width
                        text: Tr.i18n("This window already uses the new language. Everything else follows after the next restart.")
                    }
                    Text {
                        visible: locale.failed === "language"
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Tr.i18n("The language was not changed.")
                        color: "#d9363e"
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }

                // Keyboard
                Column {
                    visible: wizard.step === "kb"
                    width: parent.width
                    spacing: 8

                    Heading {
                        width: parent.width
                        title: Tr.i18n("What does your keyboard look like?")
                        lead: wizard.keys.length
                            ? Tr.i18n("Look at the top row of letters. If it matches this one, you are all set.")
                            : Tr.i18n("Choose the layout of your keyboard.")
                    }
                    Row {
                        visible: wizard.keys.length > 0
                        width: parent.width
                        spacing: 4
                        Repeater {
                            model: wizard.keys
                            Rectangle {
                                required property string modelData
                                required property int index
                                // What differs from the American layout stands out.
                                readonly property bool differs: modelData !== "QWERTYUIOP[]"[index]
                                width: (parent.width - 11 * 4) / 12
                                height: 32
                                radius: 7
                                color: differs ? Theme.accent : palette.midlight
                                border.width: 1
                                border.color: palette.shadow
                                Text {
                                    anchors.centerIn: parent
                                    text: parent.modelData
                                    textFormat: Text.PlainText
                                    color: parent.differs ? "white" : palette.windowText
                                    font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                                }
                            }
                        }
                    }

                    Column {
                        visible: !wizard.more
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: wizard.suggestions.split(",")
                            ChoiceRow {
                                required property string modelData
                                width: parent.width
                                label: locale.nameOf(modelData)
                                selected: wizard.layout === modelData
                                onPicked: wizard.chooseLayout(modelData)
                            }
                        }
                        Field {
                            width: parent.width
                            placeholder: Tr.i18n("Try it here: z, y, @, #")
                        }
                        Button {
                            quiet: true
                            icon: Icons.search
                            text: Tr.i18n("Find another layout")
                            onClicked: {
                                wizard.more = true
                                search.focusInput()
                            }
                        }
                    }

                    Column {
                        visible: wizard.more
                        width: parent.width
                        spacing: 8
                        // Enter in the search field is not "Next".
                        Keys.onReturnPressed: {}
                        Keys.onEnterPressed: {}

                        SearchField {
                            id: search
                            width: parent.width
                        }
                        Card {
                            width: parent.width
                            ListView {
                                id: found
                                width: parent.width
                                height: 190
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                model: {
                                    if (!wizard.more)
                                        return []
                                    const q = Apps.fold(search.text).trim()
                                    return locale.available.filter(l => !q
                                        || Apps.fold(Tr.xkb(l.name) + " " + l.name + " " + l.code).includes(q))
                                }
                                delegate: Rectangle {
                                    required property var modelData
                                    function choose() {
                                        wizard.chooseLayout(modelData.id)
                                        wizard.more = false
                                        panel.forceActiveFocus()
                                    }
                                    width: found.width
                                    height: 36
                                    radius: 10
                                    color: pointer.containsMouse || activeFocus ? palette.mid : "transparent"
                                    activeFocusOnTab: true
                                    Keys.onReturnPressed: choose()
                                    Keys.onSpacePressed: choose()
                                    Text {
                                        anchors { left: parent.left; right: parent.right; margins: 8; verticalCenter: parent.verticalCenter }
                                        elide: Text.ElideRight
                                        text: Tr.xkb(parent.modelData.name)
                                        color: palette.windowText
                                        font { family: Theme.font; pixelSize: Theme.fontSize }
                                    }
                                    MouseArea { id: pointer; anchors.fill: parent; hoverEnabled: true; onClicked: parent.choose() }
                                }
                            }
                        }
                        Button {
                            quiet: true
                            icon: Icons.chevronLeft
                            text: Tr.i18n("Back to the suggestions")
                            onClicked: wizard.more = false
                        }
                    }
                }

                // Wi-Fi
                Column {
                    id: netStep
                    visible: wizard.step === "net"
                    width: parent.width
                    spacing: 8
                    // What NetworkRow asks of its list.
                    property string selected
                    property string error
                    // Enter in the password field connects; it must not also go on.
                    Keys.onReturnPressed: {}
                    Keys.onEnterPressed: {}

                    Heading {
                        width: parent.width
                        title: Tr.i18n("Connect to Wi-Fi")
                        lead: wizard.online ? Tr.i18n("Done, you are online.")
                            : Net.blocked ? Tr.i18n("Wi-Fi is turned off by a switch on the computer.")
                            : !Net.wifiOn ? Tr.i18n("Wi-Fi is turned off.")
                            : Tr.i18n("Pick your home network.")
                    }
                    Button {
                        visible: !Net.wifiOn && !Net.blocked
                        text: Tr.i18n("Turn on Wi-Fi")
                        onClicked: Net.toggle()
                    }
                    Card {
                        visible: Net.wifiOn && Net.networks.length > 0
                        width: parent.width
                        Repeater {
                            model: wizard.step === "net" && Net.wifiOn ? Net.networks : []
                            NetworkRow {
                                width: parent.width
                                owner: netStep
                                detailed: true
                            }
                        }
                    }
                }

                // Light or dark
                Column {
                    visible: wizard.step === "look"
                    width: parent.width
                    spacing: 8

                    Heading {
                        width: parent.width
                        title: Tr.i18n("Light or dark?")
                        lead: Tr.i18n("Click one and see it right away.")
                    }
                    Row {
                        width: parent.width
                        spacing: 12
                        Repeater {
                            model: [{ dark: false, name: Tr.i18nc("color mode", "Light"), window: "#ffffff", ink: "#e4e9f3" },
                                    { dark: true, name: Tr.i18nc("color mode", "Dark"), window: "#1b2030", ink: "#343b52" }]
                            Picture {
                                id: look
                                required property var modelData
                                width: (parent.width - 12) / 2
                                label: modelData.name
                                selected: Theme.dark === modelData.dark
                                onPicked: Theme.setDark(modelData.dark)
                                Backdrop {
                                    anchors.fill: parent
                                    dark: look.modelData.dark
                                    wallpaper: Config.wallpaper
                                    pictureSize: Qt.size(384, 240)
                                }
                                Rectangle {
                                    x: parent.width * .2
                                    y: parent.height * .22
                                    width: parent.width * .6
                                    height: parent.height * .54
                                    radius: 7
                                    color: look.modelData.window
                                    Rectangle { x: 6; y: 6; width: parent.width * .26; height: parent.height - 12; radius: 4; color: look.modelData.ink }
                                    Rectangle { x: parent.width * .26 + 11; y: 6; width: parent.width - x - 6; height: parent.height - 12; radius: 4; color: look.modelData.ink }
                                }
                            }
                        }
                    }
                }

                // Wallpaper
                Column {
                    visible: wizard.step === "wall"
                    width: parent.width
                    spacing: 10

                    Heading {
                        width: parent.width
                        title: Tr.i18n("Pick a wallpaper")
                        lead: Tr.i18n("The buttons take their color from it. You can add your own pictures later in Settings.")
                    }
                    Repeater {
                        model: [{ from: 0, to: 2, columns: 2, gap: 12 }, { from: 2, to: 7, columns: 5, gap: 8 }]
                        Row {
                            id: line
                            required property var modelData
                            width: parent.width
                            spacing: modelData.gap
                            Repeater {
                                model: Config.builtinWallpapers.slice(line.modelData.from, line.modelData.to)
                                Picture {
                                    required property var modelData
                                    width: (line.width - (line.modelData.columns - 1) * line.modelData.gap) / line.modelData.columns
                                    ratio: line.modelData.columns === 2 ? .625 : 1
                                    named: line.modelData.columns === 2
                                    label: modelData.label
                                    selected: Config.wallpaper === modelData.id
                                    onPicked: Config.setWallpaper(modelData.id)
                                    Backdrop {
                                        anchors.fill: parent
                                        dark: Theme.dark
                                        wallpaper: modelData.id
                                        pictureSize: Qt.size(384, 240)
                                    }
                                }
                            }
                        }
                    }
                }

                // Layout
                Column {
                    visible: wizard.step === "lay"
                    width: parent.width
                    spacing: 10

                    Heading {
                        width: parent.width
                        title: Tr.i18n("Where should your apps be?")
                        lead: Tr.i18n("Whichever you pick, every part of it can be changed in Settings.")
                    }
                    Grid {
                        width: parent.width
                        columns: 2
                        spacing: 12
                        Repeater {
                            model: Layout.presets
                            Picture {
                                id: preset
                                required property var modelData
                                width: (parent.width - 12) / 2
                                ratio: 80 / 132
                                label: modelData.name
                                note: modelData.note
                                // Looked at again when a key of the layout changes.
                                selected: Config.isLayout(modelData.values)
                                onPicked: Config.setLayout(modelData.values)
                                Item {
                                    anchors.fill: parent
                                    LayoutPreview {
                                        values: preset.modelData.values
                                        transformOrigin: Item.TopLeft
                                        scale: parent.width / width
                                    }
                                }
                            }
                        }
                    }
                }

                // Done
                Column {
                    visible: wizard.step === "done"
                    width: parent.width
                    spacing: 4

                    Heading {
                        width: parent.width
                        title: Tr.i18n("You are all set")
                        lead: Tr.i18n("Three things worth knowing:")
                    }
                    Repeater {
                        model: [
                            { key: "Meta", title: Tr.i18n("All your apps in one place"),
                              text: Tr.i18n("The key with the Windows logo, bottom left.") },
                            { key: Tr.i18nc("keyboard shortcut", "Meta + Space"), title: Tr.i18nc("the search of the desktop", "Search"),
                              text: Tr.i18n("Type what you want to open.") },
                            { key: "", title: Tr.i18nc("name of the system settings app", "Settings"),
                              text: Tr.i18n("Change anything you chose here, any time.") }
                        ]
                        Item {
                            id: tip
                            required property var modelData
                            width: parent.width
                            height: Math.max(52, about.implicitHeight + 18)

                            Rectangle {
                                visible: tip.modelData.key !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                width: 108
                                height: 28
                                radius: 8
                                color: palette.midlight
                                border.width: 1
                                border.color: palette.shadow
                                Text {
                                    anchors.centerIn: parent
                                    text: tip.modelData.key
                                    color: palette.windowText
                                    font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                                }
                            }
                            Rectangle {
                                visible: tip.modelData.key === ""
                                x: 37
                                anchors.verticalCenter: parent.verticalCenter
                                width: 34
                                height: 34
                                radius: 10
                                color: Theme.accent
                                Icon { anchors.centerIn: parent; color: "white"; path: Icons.settings }
                            }
                            Column {
                                id: about
                                anchors { left: parent.left; leftMargin: 122; right: parent.right; verticalCenter: parent.verticalCenter }
                                Text {
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: tip.modelData.title
                                    color: palette.windowText
                                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                                }
                                Text {
                                    width: parent.width
                                    wrapMode: Text.WordWrap
                                    text: tip.modelData.text
                                    color: palette.placeholderText
                                    font { family: Theme.font; pixelSize: 12 }
                                }
                            }
                        }
                    }
                    Note {
                        visible: wizard.relang
                        width: parent.width
                        icon: Icons.rotateCw
                        text: Tr.i18n("The new language applies everywhere after a restart.")
                    }
                }
            }
        }

        Item {
            id: foot
            x: 24
            width: parent.width - 48
            anchors { bottom: parent.bottom; bottomMargin: 18 }
            height: 36
            enabled: !wizard.switching

            Button {
                visible: wizard.index > 0
                x: -10
                quiet: true
                icon: Icons.chevronLeft
                text: Tr.i18nc("button: previous step", "Back")
                onClicked: wizard.back()
            }
            Row {
                anchors.right: parent.right
                spacing: 8

                Button {
                    visible: wizard.step !== "done"
                    quiet: wizard.step !== "net" || wizard.online
                    text: Tr.i18nc("button: leave this step as it was", "Skip")
                    onClicked: wizard.skip()
                }
                Button {
                    visible: wizard.step !== "done" && (wizard.step !== "net" || wizard.online)
                    primary: true
                    text: Tr.i18nc("button: next step", "Next")
                    onClicked: wizard.next()
                }
                Button {
                    visible: wizard.step === "done" && wizard.relang
                    quiet: true
                    text: Tr.i18nc("button: restart some other time", "Later")
                    onClicked: wizard.finish()
                }
                Button {
                    visible: wizard.step === "done"
                    primary: true
                    text: wizard.relang ? Tr.i18n("Restart now") : Tr.i18nc("button: leave the wizard", "Start")
                    onClicked: {
                        wizard.rebootAfter = wizard.relang
                        wizard.finish()
                    }
                }
            }
        }
    }
}
