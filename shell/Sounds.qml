pragma Singleton
import QtQuick
import Quickshell

// System sounds: the Ocean theme, and for the shutter, which Ocean lacks, the freedesktop theme
// (the fallback of the sound theme specification). Credits: theme/sounds/. Played with pw-play;
// Settings, Sound turns them off. When to stay quiet otherwise is the caller's business.
Singleton {
    id: root

    readonly property var files: ({
        message: "ocean/stereo/message-new-instant",
        warning: "ocean/stereo/dialog-warning",
        volume: "ocean/stereo/audio-volume-change",
        shutter: "freedesktop/stereo/camera-shutter"
    })
    // No sooner again, in ms: a burst of notifications or a held volume key must not pile up.
    readonly property var gaps: ({ message: 1500, warning: 1500, volume: 120, shutter: 300 })
    property var last: ({})

    function play(event) {
        const now = Date.now()
        if (!Config.sounds || now - (last[event] ?? 0) < gaps[event])
            return
        last[event] = now
        Quickshell.execDetached(["pw-play", "--media-role=Notification", "/usr/share/sounds/" + files[event] + ".oga"])
    }
}
