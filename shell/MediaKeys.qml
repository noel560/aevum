pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Hangerő-, fényerő- és lejátszás-billentyűk a KWin kglobalaccel felületén. A műveletek a
// KDE szabványos nevein futnak (plasma-pa, powerdevil, mprisservice): a KWin zárolója
// ezeket zárolt képernyőn is átengedi, és a mentett billentyűk itt is érvényesek.
Singleton {
    id: root

    // A visszajelzés (Osd.qml): mit mutat, melyik kijelzőn, és látszik-e.
    property string kind: "volume"   // volume | mic | brightness
    property string screenName: ""
    property bool shown: false

    // Qt billentyűkódok. A mentett beállítás elsőbbséget élvez, ezek csak új bejegyzésnél számítanak.
    readonly property int shift: 0x02000000
    readonly property var actions: [
        { component: "kmix", title: "Audio Volume", items: [
            { name: "increase_volume", title: "Increase Volume", key: 0x01000072, run: () => root.volume(.05) },
            { name: "decrease_volume", title: "Decrease Volume", key: 0x01000070, run: () => root.volume(-.05) },
            { name: "mute", title: "Mute", key: 0x01000071, run: () => root.mute() },
            { name: "mic_mute", title: "Mute Microphone", key: 0x01000113, run: () => root.micMute() }
        ] },
        { component: "org_kde_powerdevil", title: "Power Management", items: [
            { name: "Increase Screen Brightness", title: "Increase Screen Brightness",
              key: 0x010000b2, run: () => root.brightness(.05) },
            { name: "Decrease Screen Brightness", title: "Decrease Screen Brightness",
              key: 0x010000b3, run: () => root.brightness(-.05) },
            { name: "Increase Screen Brightness Small", title: "Increase Screen Brightness by 1%",
              key: shift + 0x010000b2, run: () => root.brightness(.01) },
            { name: "Decrease Screen Brightness Small", title: "Decrease Screen Brightness by 1%",
              key: shift + 0x010000b3, run: () => root.brightness(-.01) }
        ] },
        { component: "mediacontrol", title: "Media Controller", items: [
            { name: "playpausemedia", title: "Play/Pause media playback", key: 0x01000080, run: () => Players.playPause() },
            { name: "playmedia", title: "Play media playback", key: 0, run: () => Players.play() },
            { name: "pausemedia", title: "Pause media playback", key: 0x01000085, run: () => Players.pause() },
            { name: "stopmedia", title: "Stop media playback", key: 0x01000081, run: () => Players.stop() },
            { name: "nextmedia", title: "Media playback next", key: 0x01000083, run: () => Players.next() },
            { name: "previousmedia", title: "Media playback previous", key: 0x01000082, run: () => Players.previous() }
        ] }
    ]

    // A lejátszólista aszinkron töltődik: már induláskor kell, különben az első gombnyomás elvész.
    Component.onCompleted: Players.current()

    function volume(delta) {
        if (!Audio.sink)
            return
        Audio.step(delta)
        show("volume")
    }
    function mute() {
        if (!Audio.sink)
            return
        Audio.sink.muted = !Audio.sink.muted
        show("volume")
    }
    function micMute() {
        if (!Audio.source)
            return
        Audio.source.muted = !Audio.source.muted
        show("mic")
    }
    function brightness(delta) {
        if (!Backlight.available)
            return
        Backlight.set(Backlight.level + delta)
        show("brightness")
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
        onTriggered: {
            root.shown = false
            // A fényerőt a gép maga is állíthatja; a következő lépés a valós értékről induljon.
            Backlight.refresh()
        }
    }

    // Egyetlen szkript regisztrál mindent: műveletenként összetevő, név, két felirat, billentyű.
    Process {
        running: true
        command: ["sh", "-c",
            'k() { m=$1; shift; gdbus call --session --dest org.kde.kglobalaccel '
            + '--object-path /kglobalaccel --method "org.kde.KGlobalAccel.$m" "$@" >/dev/null; }; '
            + 'while [ $# -ge 5 ]; do id="[\'$1\',\'$2\',\'$3\',\'$4\']"; keys="[$5]"; [ "$5" = 0 ] && keys="@ai []"; '
            // A 2-es jelző aktiválja a műveletet, a mentett billentyűt megtartva.
            + 'k doRegister "$id"; k setShortcut "$id" "$keys" 2; shift 5; done',
            "sh"].concat(...root.actions.map(group => [].concat(...group.items.map(
                item => [group.component, item.name, group.title, item.title, String(item.key)]))))
    }

    // Lenyomás és (nyomva tartva) ismétlés.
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
