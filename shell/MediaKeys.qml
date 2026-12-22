pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Volume, brightness and playback keys over KWin's kglobalaccel interface. The actions run
// under KDE's standard names (plasma-pa, powerdevil, mprisservice): KWin's locker lets
// them through on a locked screen too, and the saved keys apply here as well.
Singleton {
    id: root

    // The indicator (Osd.qml): what it shows, on which screen, and whether it is visible.
    property string kind: "volume"   // volume | mic | brightness
    property string screenName: ""
    property bool shown: false

    // Qt key codes. The saved setting takes precedence, these matter only for a new entry.
    readonly property int shift: 0x02000000
    readonly property var actions: [
        { component: "kmix", title: "Audio Volume", items: [
            { name: "increase_volume", title: "Increase Volume", key: 0x01000072, run: () => root.volume(.05) },
            { name: "decrease_volume", title: "Decrease Volume", key: 0x01000070, run: () => root.volume(-.05) },
            { name: "mute", title: "Mute", key: 0x01000071, run: () => root.mute() },
            { name: "mic_mute", title: "Mute Microphone", key: 0x01000113, run: () => root.micMute() }
        ] },
        // PowerDevil registers and executes these; the shell only shows the indicator.
        { component: "org_kde_powerdevil", external: true, items: [
            "Increase Screen Brightness", "Decrease Screen Brightness",
            "Increase Screen Brightness Small", "Decrease Screen Brightness Small"
        ].map(name => ({ name: name, run: () => root.brightnessChanged() })) },
        { component: "mediacontrol", title: "Media Controller", items: [
            { name: "playpausemedia", title: "Play/Pause media playback", key: 0x01000080, run: () => Players.playPause() },
            { name: "playmedia", title: "Play media playback", key: 0, run: () => Players.play() },
            { name: "pausemedia", title: "Pause media playback", key: 0x01000085, run: () => Players.pause() },
            { name: "stopmedia", title: "Stop media playback", key: 0x01000081, run: () => Players.stop() },
            { name: "nextmedia", title: "Media playback next", key: 0x01000083, run: () => Players.next() },
            { name: "previousmedia", title: "Media playback previous", key: 0x01000082, run: () => Players.previous() }
        ] }
    ]

    // The player list loads asynchronously: needed already at startup, otherwise the first press is lost.
    Component.onCompleted: Players.current()

    function volume(delta) {
        if (!Audio.sink)
            return
        Audio.step(delta)
        show("volume")
        volumeSound()
    }
    function mute() {
        if (!Audio.sink)
            return
        Audio.sink.muted = !Audio.sink.muted
        show("volume")
        volumeSound()
    }
    // Heard at the new volume; nothing to hear when muted or at zero.
    function volumeSound() {
        if (Audio.sink && !Audio.sink.muted && Audio.sink.volume > 0)
            Sounds.play("volume")
    }
    function micMute() {
        if (!Audio.source)
            return
        Audio.source.muted = !Audio.source.muted
        show("mic")
    }
    // A short delay so that PowerDevil has set the new value. Does not restart while the key is
    // held either, otherwise the indicator would not come until the key is released.
    function brightnessChanged() {
        if (!brightnessDelay.running)
            brightnessDelay.start()
    }
    Timer {
        id: brightnessDelay
        interval: 120
        onTriggered: {
            if (!Backlight.available)
                return
            Backlight.refresh()
            root.show("brightness")
        }
    }

    function show(what) {
        kind = what
        output.running = true
    }

    Process {
        id: output
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.screenName = text.trim()
                root.shown = true
                hide.restart()
            }
        }
    }

    Timer {
        id: hide
        interval: 1500
        onTriggered: root.shown = false
    }

    // A single script registers everything: per action component, name, two labels, key.
    Process {
        running: true
        command: ["sh", "-c",
            'k() { m=$1; shift; gdbus call --session --dest org.kde.kglobalaccel '
            + '--object-path /kglobalaccel --method "org.kde.KGlobalAccel.$m" "$@" >/dev/null; }; '
            + 'while [ $# -ge 5 ]; do id="[\'$1\',\'$2\',\'$3\',\'$4\']"; keys="[$5]"; [ "$5" = 0 ] && keys="@ai []"; '
            // Flag 2 activates the action, keeping the saved key.
            + 'k doRegister "$id"; k setShortcut "$id" "$keys" 2; shift 5; done',
            "sh"].concat(...root.actions.filter(group => !group.external).map(group => [].concat(...group.items.map(
                item => [group.component, item.name, group.title, item.title, String(item.key)]))))
    }

    // Press and (when held) repeat.
    Process {
        running: true
        command: ["gdbus", "monitor", "--session", "--dest", "org.kde.kglobalaccel"]
        stdout: SplitParser {
            onRead: line => {
                const hit = line.match(/globalShortcut(?:Pressed|Repeated) \('([^']+)', '([^']+)'/)
                if (hit)
                    root.actions.find(g => g.component === hit[1])?.items.find(i => i.name === hit[2])?.run()
            }
        }
    }
}
