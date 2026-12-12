pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// The default audio output and microphone. Shared by the control center and the volume keys.
Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var source: Pipewire.defaultAudioSource?.audio ?? null
    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }

    function setVolume(value) {
        if (!sink)
            return
        sink.muted = false
        sink.volume = value
    }

    // Keys go up to 100% at most; a higher value set elsewhere is not pulled back by "up".
    function step(delta) {
        if (sink)
            setVolume(Math.max(0, Math.min(Math.max(1, sink.volume), sink.volume + delta)))
    }
}
