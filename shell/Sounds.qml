pragma Singleton
import QtQuick
import Quickshell

// System sounds, from the sound theme chosen in Settings, Sound (Config.soundTheme; Ocean by
// default). The helper of Files finds the file and plays it with pw-play: what a theme lacks comes
// from Ocean, and the shutter, which Ocean lacks, from the freedesktop theme. Without the helper,
// or when the file cannot be played, the default sound. Credits: theme/sounds/. Settings, Sound
// turns them off. When to stay quiet otherwise is the caller's business.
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
        preview(event)
    }

    // Also with system sounds off: the Play buttons of Settings.
    function preview(event) {
        Quickshell.execDetached(["sh", "-c",
            '"$1" sound-play "$2" "$3" 2>/dev/null || exec pw-play --media-role=Notification "$4"',
            "sh", FilesApp.helper, Config.soundTheme, event, "/usr/share/sounds/" + files[event] + ".oga"])
    }
}
