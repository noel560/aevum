import QtQuick
import "files.js" as Files

// Takes dragged files into a folder or the Trash: from this window, another window of Files or
// another program (text/uri-list). Only local files are taken; a drag with anything else in it
// (a web link, text) is refused as a whole, so nothing is dropped half.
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

    onEntered: drag => {
        hot = takes(pathsOf(drag))
        drag.accepted = hot
        if (hot)
            drag.accept(drag.proposedAction)
    }
    onPositionChanged: drag => {
        if (hot)
            drag.accept(drag.proposedAction)
        else
            drag.accepted = false
    }
    onExited: hot = false
    onDropped: drop => {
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
