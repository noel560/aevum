pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Az alapértelmezett hangkimenet és mikrofon. A vezérlőközpont és a hangerő-billentyűk közös.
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

    // Billentyűvel legfeljebb 100%; a máshol beállított nagyobb értéket a „fel” nem veszi vissza.
    function step(delta) {
        if (sink)
            setVolume(Math.max(0, Math.min(Math.max(1, sink.volume), sink.volume + delta)))
    }
}
