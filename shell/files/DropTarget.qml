import QtQuick
import "files.js" as Files

// Takes dragged files into a folder or the Trash: from this window, another window of Files or
// another program (text/uri-list). Only local files are taken; a drag with anything else in it
// (a web link, text) is refused as a whole, so nothing is dropped half. Held over a folder for
// a moment, the folder opens and the drag goes on in it.
DropArea {
    id: root

    required property var win
    // The folder dropped into, or the Trash folder; "" takes nothing.
    property string dest
    // Over it with something it takes.
    property bool hot: false

    keys: ["text/uri-list", "application/x-aevum-uri-list"]

    function pathsOf(drag) {
        let urls = Array.from(drag.urls ?? []).map(u => u.toString())
        // Qt reads the list through the document portal when the source offers it there, and
        // gives nothing when that fails; our own windows send it once more.
        if (!urls.length && drag.formats.indexOf("application/x-aevum-uri-list") !== -1)
            urls = drag.getDataAsString("application/x-aevum-uri-list").split(/\r?\n/).map(l => l.trim()).filter(l => l && !l.startsWith("#"))
        const paths = urls.map(Files.fromUri).filter(p => p)
        return paths.length && paths.length === urls.length ? paths : []
    }
    // Ctrl copies; otherwise the drive decides (Actions.drop). The key is only known for a drag
    // from this window: Qt proposes Move without a key and with Shift alike, and for another
    // program's drag it proposes Copy without one.
    function intent(drag) {
        return root.win.dragging.length && drag.proposedAction === Qt.CopyAction ? "copy" : "auto"
    }
    function takes(paths) {
        if (!dest || !paths.length)
            return false
        // A folder into itself or below itself.
        if (paths.some(p => Files.within(dest, p)))
            return false
        // Back into the folder they are in: nothing to do.
        return dest === root.win.trash || paths.some(p => Files.parentOf(p) !== dest)
    }
    // What the source is told: a copy whenever it allows it, so no program deletes its
    // originals on its own after a move done here.
    function reply(drag) {
        return drag.supportedActions & Qt.CopyAction ? Qt.CopyAction : drag.supportedActions & Qt.MoveAction ? Qt.MoveAction : drag.proposedAction
    }

    // Held over it for a moment: false keeps it shut; with `opensFolder` false only `sprung`
    // tells about it (a tab is shown instead).
    property bool springs: true
    property bool opensFolder: true
    signal sprung()
    // Not the folder shown (the space beside the items) and not the Trash.
    readonly property bool opens: springs && dest !== "" && dest !== root.win.trash && (dest !== root.win.path || root.win.query !== "")
    Timer {
        id: spring
        interval: 800
        onTriggered: {
            if (!root.hot || !root.opens)
                return
            root.sprung()
            if (root.opensFolder)
                root.win.go(root.dest)
        }
    }

    // What the drag carries, read once it is over this area. A folder opened while dragging
    // (spring) changes `dest` under a drag that is already here.
    property var carried: []
    // Lets the drag in even where it cannot go, with "nothing" as the action: refused once, Qt
    // would not offer it to this area again while it stays over it, not even after `dest`
    // changed. Only for the area under all others (the folder shown): one above would keep
    // the drag from what is below it.
    property bool keepsDrag: false
    function update(drag) {
        const was = hot
        hot = takes(carried)
        if (hot)
            drag.accept(drag.proposedAction)
        else if (keepsDrag)
            drag.accept(Qt.IgnoreAction)
        else
            drag.accepted = false
        if (hot && !was && opens)
            spring.restart()
    }
    onDestChanged: {
        spring.stop()
        hot = containsDrag && takes(carried)
    }

    onEntered: drag => {
        carried = pathsOf(drag)
        hot = false
        update(drag)
    }
    onPositionChanged: drag => update(drag)
    onExited: {
        hot = false
        carried = []
        spring.stop()
    }
    onDropped: drop => {
        spring.stop()
        const paths = pathsOf(drop)
        const ok = hot && takes(paths)
        hot = false
        if (!ok) {
            drop.accepted = false
            return
        }
        const how = intent(drop)
        drop.accept(reply(drop))
        // After the drag has ended: the source waits for the answer.
        Qt.callLater(() => root.win.actions.drop(paths, root.dest, how))
    }
}
