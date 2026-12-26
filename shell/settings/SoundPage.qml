import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire
import ".."

// Sound: default output and input device (with its jack, AudioPorts.qml), volume and mute (PipeWire), the
// volume of each application (Mixer.qml), and the system sounds
// with their sound pack (the helper of Files, tools/files/src/sounds.rs). What has no device is
// not shown.
Page {
    id: page
    targets: ({ output: output, mixer: applications, input: input, sounds: sounds })

    // "auto_null" is PipeWire's stand-in when there is no sound card.
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.name !== "auto_null")
    readonly property var outputs: nodes.filter(n => n.isSink)
    readonly property var inputs: nodes.filter(n => !n.isSink)

    PwObjectTracker { objects: page.nodes }
    AudioPorts { id: ports; active: page.visible }
    Mixer { id: mixing; active: page.visible }

    // { id, name, imported } of the installed sound themes; empty with a helper too old to tell,
    // and then nothing about sound packs is shown.
    property var themes: []
    property bool adding: false
    property string failed
    onVisibleChanged: if (visible) reload(); else { adding = false; failed = "" }
    Component.onCompleted: reload()

    function reload() { lister.running = true }

    function add(path) {
        if (importer.running)
            return
        failed = ""
        importer.command = [FilesApp.helper, "sound-import", path]
        importer.running = true
    }

    function askRemove(theme) {
        Confirm.ask({ title: Tr.i18n("Remove %1?", theme.name),
            text: Tr.i18n("This sound pack is deleted. The files you added it from stay."),
            button: Tr.i18nc("button: remove a sound pack", "Remove"), danger: true,
            accept: () => {
                remover.theme = theme.id
                remover.command = [FilesApp.helper, "sound-remove", theme.id]
                remover.running = true
            } })
    }

    function problem(why) {
        switch (why) {
        case "nosounds": return Tr.i18n("No sounds that can be used were found in it.")
        case "damaged": return Tr.i18n("This is not a ZIP or tar archive, or it is damaged.")
        case "password": return Tr.i18n("Archives with a password cannot be opened.")
        case "toolarge":
        case "space": return Tr.i18n("It is too large for a sound pack, or there is not enough free space.")
        case "denied": return Tr.i18n("You are not allowed to read it.")
        default: return Tr.i18n("The sound pack could not be added.")
        }
    }

    Process {
        id: lister
        command: [FilesApp.helper, "sound-themes"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                for (const line of text.split("\n")) {
                    try { found.push(JSON.parse(line)) } catch (e) {}
                }
                page.themes = found.sort((a, b) => a.name.localeCompare(b.name))
            }
        }
    }
    Process {
        id: importer
        stdout: StdioCollector {
            onStreamFinished: {
                let result = {}
                try { result = JSON.parse(text) } catch (e) {}
                if (result.added?.length) {
                    Config.soundTheme = result.added[0]
                    page.adding = false
                } else {
                    page.failed = page.problem(result.error)
                }
                page.reload()
            }
        }
    }
    Process {
        id: remover
        property string theme
        onExited: code => {
            if (code === 0 && Config.soundTheme === theme)
                Config.soundTheme = "ocean"
            else if (code !== 0)
                page.failed = Tr.i18n("The sound pack could not be removed.")
            page.reload()
        }
    }

    Text {
        visible: !page.outputs.length && !page.inputs.length
        width: parent.width
        topPadding: 14
        horizontalAlignment: Text.AlignHCenter
        text: Tr.i18n("No sound device found.")
        color: Theme.sub
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }

    Section {
        id: output
        visible: page.outputs.length > 0
        width: parent.width
        title: Tr.i18nc("sound: speakers, headphones", "Output")

        DeviceList {
            width: parent.width
            devices: ports.entries(page.outputs)
            isCurrent: entry => ports.isCurrent(entry, Pipewire.defaultAudioSink)
            audio: page.outputs.length ? Audio.sink : null
            feedback: true
            onPicked: entry => ports.choose(entry)
        }
    }

    Section {
        id: applications
        visible: page.outputs.length > 0
        width: parent.width
        title: Tr.i18n("Applications")

        Card {
            width: parent.width

            MixerList {
                width: parent.width
                mixer: mixing
                wide: true
            }
        }
    }

    Section {
        id: input
        visible: page.inputs.length > 0
        width: parent.width
        title: Tr.i18nc("sound: microphones", "Input")

        DeviceList {
            width: parent.width
            devices: ports.entries(page.inputs)
            isCurrent: entry => ports.isCurrent(entry, Pipewire.defaultAudioSource)
            audio: page.inputs.length ? Audio.source : null
            onPicked: entry => ports.choose(entry)
        }
    }

    Section {
        id: sounds
        visible: page.outputs.length > 0
        width: parent.width
        title: Tr.i18n("System sounds")
        note: page.failed

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("System sounds")
                detail: Tr.i18n("Notifications, volume changes and screenshots.")
                Toggle {
                    label: Tr.i18n("System sounds")
                    checked: Config.sounds
                    onToggled: on => Config.sounds = on
                }
            }
            PickerRow {
                visible: page.themes.length > 0
                text: Tr.i18n("Sound pack")
                options: page.themes.map(t => ({ value: t.id, label: t.name }))
                value: Config.soundTheme
                placeholder: "Ocean"
                onPicked: value => Config.soundTheme = value
                onExpanded: item => page.show(item)
            }
            Repeater {
                model: [
                    { event: "message", text: Tr.i18n("Notification sound"), label: Tr.i18n("Play the notification sound") },
                    { event: "volume", text: Tr.i18n("Volume sound"), label: Tr.i18n("Play the volume sound") },
                    { event: "shutter", text: Tr.i18n("Screenshot sound"), label: Tr.i18n("Play the screenshot sound") }
                ]

                SettingRow {
                    required property var modelData
                    text: modelData.text
                    SmallButton {
                        path: Icons.play
                        label: modelData.label
                        onClicked: Sounds.preview(modelData.event)
                    }
                }
            }
            Repeater {
                model: page.themes.filter(t => t.imported)

                SettingRow {
                    id: pack
                    required property var modelData
                    text: modelData.name
                    detail: Tr.i18n("Added by you")
                    SmallButton {
                        path: Icons.trash2
                        label: Tr.i18n("Remove %1", pack.modelData.name)
                        onClicked: page.askRemove(pack.modelData)
                    }
                }
            }
            SettingRow {
                visible: page.themes.length > 0
                text: Tr.i18n("Your own sounds")
                detail: importer.running ? Tr.i18n("Adding…") : Tr.i18n("A folder, ZIP or tar archive.")
                TextButton {
                    outlined: true
                    enabled: !importer.running
                    activeFocusOnTab: true
                    Keys.onReturnPressed: clicked()
                    Keys.onSpacePressed: clicked()
                    text: page.adding ? Tr.i18n("Cancel") : Tr.i18n("Add sound pack")
                    onClicked: {
                        page.failed = ""
                        page.adding = !page.adding
                    }
                }
            }
            // Made anew each time, so that it starts in the home folder with the files of now.
            Loader {
                id: chooser
                width: parent.width
                active: page.adding
                visible: active
                onHeightChanged: if (active) Qt.callLater(() => page.show(chooser))
                sourceComponent: FileBrowser {
                    pictures: false
                    filters: ["*.zip", "*.tar", "*.tar.gz", "*.tgz", "*.tar.xz", "*.txz", "*.tar.bz2", "*.tbz2", "*.tar.zst", "*.tzst"]
                    emptyText: Tr.i18n("No folders or archives here.")
                    folderButton: true
                    folderButtonText: Tr.i18n("Add this folder")
                    onPicked: path => page.add(path)
                    onFolderPicked: path => page.add(path)
                }
            }
        }
    }
}
