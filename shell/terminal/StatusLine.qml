import QtQuick
import ".."

// Under the text: what runs and for how long, or whether the last command succeeded and how
// long it took; on the right the shell. Times and results come from our zsh settings only.
Item {
    id: root

    property var view: null
    readonly property var last: view?.last ?? null
    readonly property bool busy: !!view?.running
    height: 28

    function duration(seconds) {
        if (seconds < 60)
            return Tr.i18nc("a duration in seconds", "%1 s", seconds.toLocaleString(Qt.locale(), "f", 1))
        const s = Math.floor(seconds)
        const two = n => String(n).padStart(2, "0")
        return s < 3600 ? Math.floor(s / 60) + ":" + two(s % 60)
            : Math.floor(s / 3600) + ":" + two(Math.floor(s / 60) % 60) + ":" + two(s % 60)
    }

    TermMark {
        id: mark
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        visible: root.busy
        view: root.view ?? ({ running: "", last: null })
    }
    Icon {
        id: result
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.busy && !!root.last
        width: 14
        height: 14
        path: root.last?.ok ? Icons.check : Icons.x
        color: root.last?.ok ? (Theme.dark ? "#98c379" : "#32822d") : (Theme.dark ? "#e06c75" : "#c82832")
    }
    Text {
        anchors { left: parent.left; leftMargin: root.busy || root.last ? 37 : 16; right: shellName.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: {
            if (root.busy) {
                const running = Tr.i18nc("under the name of a terminal tab: the program", "%1 is running", root.view.running)
                return root.view.commandLine ? running + " · " + root.duration(Math.floor((root.view.now - root.view.started) / 1000)) : running
            }
            if (!root.last)
                return ""
            return root.last.command + " · " + (root.last.ok ? root.duration(root.last.seconds)
                : Tr.i18nc("a command failed", "exit code %1", root.last.code))
        }
        color: Theme.sub
        font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
    }
    Text {
        id: shellName
        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
        text: root.view?.shell ?? ""
        textFormat: Text.PlainText
        color: Theme.sub
        font { family: Theme.font; pixelSize: 11 }
    }
}
