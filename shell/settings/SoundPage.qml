import QtQuick
import Quickshell.Services.Pipewire
import ".."

// Sound: default output and input device with volume and mute (PipeWire). What has no
// device is not shown.
Page {
    id: page
    targets: ({ output: output, input: input, sounds: sounds })

    // "auto_null" is PipeWire's stand-in when there is no sound card.
    readonly property var nodes: Pipewire.nodes.values.filter(n => n.audio && !n.isStream && n.name !== "auto_null")
    readonly property var outputs: nodes.filter(n => n.isSink)
    readonly property var inputs: nodes.filter(n => !n.isSink)

    PwObjectTracker { objects: page.nodes }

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
            devices: page.outputs
            current: Pipewire.defaultAudioSink
            audio: page.outputs.length ? Audio.sink : null
            feedback: true
            onPicked: node => Pipewire.preferredDefaultAudioSink = node
        }
    }

    Section {
        id: input
        visible: page.inputs.length > 0
        width: parent.width
        title: Tr.i18nc("sound: microphones", "Input")

        DeviceList {
            width: parent.width
            devices: page.inputs
            current: Pipewire.defaultAudioSource
            audio: page.inputs.length ? Audio.source : null
            onPicked: node => Pipewire.preferredDefaultAudioSource = node
        }
    }

    Section {
        id: sounds
        visible: page.outputs.length > 0
        width: parent.width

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
        }
    }
}
