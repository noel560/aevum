pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The primary screen as set in Settings. Quickshell.screens[0] is not that one: it lists the screens in the
// order they were announced, and a monitor that was away (many DisplayPort ones do that when they turn
// off) comes back as the last. The order comes from KWin, through tools/screens.
Singleton {
    id: root

    // null while there is no screen at all.
    readonly property var primary: {
        const all = Quickshell.screens
        const names = all.map(s => s.name)
        // The list of the screens and the order come separately: until both are here, what was
        // last known of this set of screens counts.
        const order = known.find(o => same(o, names)) ?? known[0] ?? []
        const name = order.find(n => names.includes(n))
        return all.find(s => s.name === name) ?? all[0] ?? null
    }
    readonly property string primaryName: primary?.name ?? ""

    // The order of every set of screens seen so far, the primary one first in each; the newest set first.
    property var known: []
    // Set by the shell only: it writes them down, for its next start and for the lock screen
    // (theme/lock/contents/lockscreen/LockState.qml), where the order cannot be asked.
    property bool save: false
    onSaveChanged: write()
    onKnownChanged: write()

    function same(a, b) { return a.length === b.length && a.every(n => b.includes(n)) }
    function learn(line) {
        const order = line.split(" ").filter(n => n)
        if (order.length)
            known = [order].concat(known.filter(o => !same(o, order))).slice(0, 16)
    }
    function write() {
        // Quoted: a bare ";" starts a comment in an INI file.
        const text = '[General]\norder="' + known.map(o => o.join(" ")).join(";") + '"\n'
        if (save && known.length && text !== file.text())
            file.setText(text)
    }

    FileView {
        id: file
        path: Config.dir + "/screens.conf"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        const found = file.text().match(/^order="([\w \-;]*)"$/m)
        known = found ? found[1].split(";").map(o => o.split(" ").filter(n => n)).filter(o => o.length) : []
        watcher.running = true
    }

    Process {
        id: watcher
        command: [Quickshell.env("AEVUM_SCREENS_HELPER") || "/usr/local/lib/aevum/aevum-screens"]
        stdout: SplitParser { onRead: line => root.learn(line) }
        // 1: this compositor does not tell the order.
        onExited: code => { if (code !== 1) again.restart() }
    }
    Timer { id: again; interval: 5000; onTriggered: watcher.running = true }
}
