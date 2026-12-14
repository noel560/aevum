import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../settings"
import "files.js" as Files

// What the user does to files: the clipboard, the Trash, deleting for good, renaming, new
// folders and files, and undoing them (Ctrl+Z). The helper does the work (Ops.qml); here are
// the questions before it, the messages after it, and what undo has to do.
Item {
    id: root

    required property var win
    readonly property alias ops: ops
    readonly property alias clipboard: clipboard
    // Newest last: { text, icon, run(done) }.
    property var undoStack: []
    // The one the toast at the bottom offers.
    property var offered: null

    Ops { id: ops; helper: root.win.helper }
    Clipboard { id: clipboard }

    readonly property string trashIcon: "M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 12.5h9l1-12.5M10 11v5M14 11v5"
    readonly property string copyIcon: "M8.5 8.5h11v11h-11zM15.5 8.5V4.5h-11v11h4"
    readonly property string moveIcon: "M4 12h13M13 7l5 5-5 5"
    readonly property string penIcon: "M5 19l1-4L16 5l3 3L9 18zM14 7l3 3"

    function quote(path) { return Files.nameOf(path) }

    // ---------------------------------------------------------------------------------------
    // Messages

    // One failure as a sentence. `name`: the new name, for a rename.
    function failureText(f, name) {
        const n = name || quote(f.path)
        switch (f.why) {
        case "missing": return Tr.i18n("“%1” is no longer there.", n)
        // Reading the original or writing the new one: the helper does not tell which.
        case "denied": return Tr.i18n("Access was denied while handling “%1”.", n)
        case "space": {
            const parts = (f.detail || "").split(" ").map(Number)
            return parts.length === 2 && parts[0] > 0
                ? Tr.i18n("There is not enough free space: %1 is needed, %2 is free.", root.win.sizeText(parts[0]), root.win.sizeText(parts[1]))
                : Tr.i18n("There is not enough free space on the drive.")
        }
        case "readonly": return Tr.i18n("The drive of “%1” can only be read.", n)
        case "exists": return Tr.i18n("There is already an item named “%1” here.", n)
        case "toolong": return Tr.i18n("The name “%1” is too long.", n)
        case "name": return Tr.i18n("This drive does not accept the name “%1”. Leave out these characters: : ? * \" < > | \\", n)
        case "slash": return Tr.i18n("A name cannot contain “/”.")
        case "empty": return Tr.i18n("The name cannot be empty.")
        case "dots": return Tr.i18n("“.” and “..” cannot be used as names.")
        case "busy": return Tr.i18n("“%1” is in use, or it is a whole drive.", n)
        case "itself": return Tr.i18n("A folder cannot be put into itself.")
        case "keep": return Tr.i18n("“%1” was copied, but the original could not be removed.", n)
        case "special": return Tr.i18n("“%1” is a special system file and cannot be copied.", n)
        // Network places and phones.
        case "unsupported": return Tr.i18n("“%1”: this server or drive cannot do that.", n)
        case "nolinks": return Tr.i18n("The link “%1” was left out: this drive cannot hold links.", n)
        case "notdir": return Tr.i18n("“%1” is not a folder.", n)
        case "notrash": return Tr.i18n("“%1” cannot go to the Trash.", n)
        case "intrash": return Tr.i18n("The old “%1” is in the Trash; you can restore it from there.", n)
        // Unpacking (unpack.rs): the path is the archive, or an entry's name inside it.
        case "password": return Tr.i18n("“%1” is protected with a password. Files cannot unpack such archives yet.", n)
        case "damaged": return Tr.i18n("“%1” is damaged, or it is not an archive Files can unpack. Nothing was unpacked.", n)
        case "emptyarchive": return Tr.i18n("“%1” is empty: there was nothing to unpack.", n)
        case "nothing": return Tr.i18n("Nothing could be unpacked from “%1”.", n)
        case "outside": return Tr.i18n("“%1” was left out: it would have been put outside the new folder.", n)
        case "link": return Tr.i18n("The link “%1” was left out: it points outside the new folder.", n)
        case "device": return Tr.i18n("“%1” was left out: it is a special system file.", n)
        default:
            return f.path ? Tr.i18n("Something went wrong with “%1”: %2", n, f.detail)
                          : Tr.i18n("Something went wrong: %1", f.detail)
        }
    }
    // Tells what failed; true if anything did.
    function report(result, name) {
        const failed = result.failed.filter(f => f.why !== "cancelled")
        if (!failed.length)
            return false
        const first = failureText(failed[0], name)
        root.win.flash(failed.length === 1 ? first
            : Tr.i18np("%1 item could not be handled.", "%1 items could not be handled.", failed.length) + " " + first, 6000)
        return true
    }

    function offer(entry) {
        undoStack = undoStack.slice(-19).concat(entry)
        if (entry.text)
            offered = entry
    }
    function undo() {
        const entry = undoStack[undoStack.length - 1]
        if (!entry) {
            root.win.flash(Tr.i18n("There is nothing to undo."))
            return
        }
        undoStack = undoStack.slice(0, -1)
        if (offered === entry)
            offered = null
        entry.run(result => {
            root.win.recountTrash()
            if (!report(result))
                root.win.flash(Tr.i18n("Undone"))
        })
    }

    // ---------------------------------------------------------------------------------------
    // Clipboard

    function copy(paths, cutting) {
        if (!paths.length)
            return
        clipboard.put(paths, cutting)
        root.win.flash(cutting
            ? Tr.i18np("%1 item cut. Paste it where it should go with Ctrl+V.", "%1 items cut. Paste them where they should go with Ctrl+V.", paths.length)
            : Tr.i18np("%1 item copied. Paste it with Ctrl+V.", "%1 items copied. Paste them with Ctrl+V.", paths.length))
    }

    function paste(dest) {
        const list = clipboard.paths.slice()
        if (!list.length || !dest)
            return
        transfer(list, dest, clipboard.cut, true)
    }

    // Dragged files dropped (DropTarget.qml). how: "copy" (Ctrl) or "auto": within a drive they
    // move, onto another drive they are copied, as in Windows.
    function drop(paths, dest, how) {
        if (dest === root.win.trash) {
            trash(paths)
            return
        }
        if (how !== "auto") {
            transfer(paths, dest, how === "move", false)
            return
        }
        const probe = devices.createObject(root, { paths: paths, dest: dest })
        probe.running = true
    }
    Component {
        id: devices
        Process {
            id: probe
            property var paths
            property string dest
            // The drive of the folder (a link to a folder counts as the folder), then of each
            // entry itself (a link is moved as a link). Network places and phones are told
            // apart too: kio-fuse is one file system for all of them.
            command: [root.win.helper, "drives", dest].concat(paths)
            stdout: StdioCollector {
                onStreamFinished: {
                    const ids = text.split("\n").filter(l => l)
                    const same = ids.length === probe.paths.length + 1 && ids.slice(1).every(id => id === ids[0])
                    root.transfer(probe.paths, probe.dest, same, false)
                    probe.destroy()
                }
            }
        }
    }

    // Copies or moves into dest; fromClipboard: the cut files leave the clipboard once moved.
    function transfer(list, dest, moving, fromClipboard) {
        if (list.some(p => Files.within(dest, p))) {
            root.win.flash(Tr.i18n("A folder cannot be put into itself."))
            return
        }
        const args = moving ? ["move", dest].concat(list)
            // "%1" stays for the helper to fill in.
            : ["copy", dest, Tr.i18nc("name of a copy in the same folder, %1 is the original name without its extension", "%1 (copy)", "%1")].concat(list)
        ops.run(args, result => {
            // "Replace" sends the old one to the Trash, which may not have existed to be watched.
            root.win.recountTrash()
            if (moving && fromClipboard && result.done.length)
                clipboard.clear()
            if (!report(result) && result.cancelled)
                root.win.flash(result.done.length
                    ? Tr.i18np("Stopped. %1 item was already done; Ctrl+Z takes it back.", "Stopped. %1 items were already done; Ctrl+Z takes them back.", result.done.length)
                    : Tr.i18n("Stopped. Nothing was changed."))
            const made = result.done.filter(d => d.to)
            if (!made.length)
                return
            if (Files.within(made[0].to, root.win.path))
                root.win.selectWhenShown(made.map(d => d.to))
            const place = root.win.folderLabel(dest)
            // What was replaced is in the Trash: undo brings it back after the new ones went.
            const replaced = result.trashed.map(t => t.to)
            const then = (args, done) => ops.run(args, first => {
                if (!replaced.length)
                    return done(first)
                ops.run(["restore"].concat(replaced), second => done({
                    ok: first.ok && second.ok, done: first.done.concat(second.done),
                    trashed: first.trashed, failed: first.failed.concat(second.failed)
                }))
            })
            if (moving) {
                const back = made.filter(d => d.from)
                if (back.length)
                    offer({
                        text: Tr.i18np("%1 item moved to “%2”", "%1 items moved to “%2”", made.length, place),
                        icon: moveIcon,
                        run: done => then(["put"].concat(...back.map(d => [d.to, d.from])), done)
                    })
            } else {
                offer({
                    text: Tr.i18np("%1 item copied to “%2”", "%1 items copied to “%2”", made.length, place),
                    icon: copyIcon,
                    run: done => then(["trash"].concat(made.map(d => d.to)), done)
                })
            }
        }, moving ? "move" : "copy", dest, list.length)
    }

    // ---------------------------------------------------------------------------------------
    // Trash and deleting

    function trash(paths) {
        if (!paths.length)
            return
        ops.run(["trash"].concat(paths), result => {
            root.win.recountTrash()
            const homeless = result.failed.filter(f => f.why === "notrash").map(f => f.path)
            report({ failed: result.failed.filter(f => f.why !== "notrash") })
            const moved = result.trashed
            if (moved.length) {
                root.win.clearSelection()
                offer({
                    text: moved.length === 1 ? Tr.i18n("“%1” was moved to the Trash", quote(moved[0].from))
                        : Tr.i18np("%1 item was moved to the Trash", "%1 items were moved to the Trash", moved.length),
                    icon: trashIcon,
                    run: done => ops.run(["restore"].concat(moved.map(t => t.to)), done)
                })
            }
            if (homeless.length)
                Confirm.ask({
                    title: homeless.length === 1 ? Tr.i18n("“%1” cannot go to the Trash", quote(homeless[0]))
                        : Tr.i18np("%1 item cannot go to the Trash", "%1 items cannot go to the Trash", homeless.length),
                    text: Tr.i18n("Its drive has no Trash, and none can be made there. You can delete it for good instead; then it cannot be restored."),
                    button: Tr.i18n("Delete for good"),
                    danger: true,
                    accept: () => deleteNow(homeless)
                })
        }, "trash")
    }

    // Shift+Delete outside the Trash.
    function askDelete(paths) {
        if (!paths.length)
            return
        Confirm.ask({
            title: paths.length === 1 ? Tr.i18n("Delete “%1” for good?", quote(paths[0]))
                : Tr.i18np("Delete this %1 item for good?", "Delete these %1 items for good?", paths.length),
            text: Tr.i18np("It does not go to the Trash, so it cannot be restored.", "They do not go to the Trash, so they cannot be restored.", paths.length),
            button: Tr.i18n("Delete for good"),
            danger: true,
            accept: () => deleteNow(paths)
        })
    }
    function deleteNow(paths) {
        ops.run(["delete"].concat(paths), result => {
            report(result)
            if (result.done.length) {
                root.win.clearSelection()
                root.win.flash(Tr.i18np("%1 item deleted for good", "%1 items deleted for good", result.done.length))
            }
        }, "delete")
    }

    // In the Trash.
    function askPurge(paths) {
        if (!paths.length)
            return
        Confirm.ask({
            title: paths.length === 1 ? Tr.i18n("Delete “%1” for good?", root.win.trashName(paths[0]))
                : Tr.i18np("Delete this %1 item for good?", "Delete these %1 items for good?", paths.length),
            text: Tr.i18np("It cannot be restored afterwards.", "They cannot be restored afterwards.", paths.length),
            button: Tr.i18n("Delete for good"),
            danger: true,
            accept: () => ops.run(["purge"].concat(paths), result => {
                root.win.recountTrash()
                root.win.clearSelection()
                report(result)
            }, "delete")
        })
    }
    function askEmpty() {
        const count = root.win.trashCount
        if (!count)
            return
        Confirm.ask({
            title: Tr.i18n("Empty the Trash?"),
            text: Tr.i18np("The %1 item in it is deleted for good and cannot be restored.", "The %1 items in it are deleted for good and cannot be restored.", count),
            button: Tr.i18n("Empty Trash"),
            danger: true,
            accept: () => ops.run(["empty-trash"], result => {
                root.win.recountTrash()
                root.win.clearSelection()
                // Restoring what is no longer there would only fail.
                undoStack = undoStack.filter(e => e.icon !== trashIcon)
                if (offered && offered.icon === trashIcon)
                    offered = null
                report(result)
            }, "delete")
        })
    }
    function restore(paths) {
        if (!paths.length)
            return
        ops.run(["restore"].concat(paths), result => {
            root.win.recountTrash()
            report(result)
            const back = result.done
            if (!back.length)
                return
            root.win.clearSelection()
            root.win.flash(back.length === 1 ? Tr.i18n("Restored to “%1”", root.win.folderLabel(Files.parentOf(back[0].to)))
                : Tr.i18np("%1 item restored", "%1 items restored", back.length))
        }, "restore")
    }

    // ---------------------------------------------------------------------------------------
    // ZIP

    readonly property string zipIcon: "M6.5 3.5h7l4 4v13h-11zM13.5 3.5v4h4M10 6h1.5M10 9h1.5M10 12h1.5M9.5 15h2.5v3h-2.5z"

    // A new archive beside the first one: "name.zip" for one item, "Archive.zip" for more.
    function compress(paths) {
        if (!paths.length)
            return
        const dest = Files.parentOf(paths[0])
        const first = root.win.shown.find(e => e.p === paths[0])
        const stem = paths.length > 1 ? Tr.i18nc("name of a ZIP archive of several items, without .zip", "Archive")
            : Files.stemOf(Files.nameOf(paths[0]), !!first?.d)
        ops.run(["zip", dest, stem + ".zip"].concat(paths), result => {
            const made = result.done.map(d => d.to)
            if (!report(result) && result.cancelled && !made.length)
                root.win.flash(Tr.i18n("Stopped. No archive was made."))
            if (!made.length)
                return
            if (Files.within(made[0], root.win.path))
                root.win.selectWhenShown(made)
            // The failures above tell what is missing from it.
            if (!result.failed.length)
                root.win.flash(Tr.i18n("“%1” is ready.", Files.nameOf(made[0])))
            offer({
                text: Tr.i18n("“%1” was made", Files.nameOf(made[0])),
                icon: zipIcon,
                run: done => ops.run(["trash"].concat(made), done)
            })
        }, "zip", dest, paths.length)
    }

    readonly property string unpackIcon: "M6.5 3.5h7l4 4v13h-11zM13.5 3.5v4h4M12 10.5v6.5M9 14l3 3 3-3"

    // Each archive into its own folder (or as its one item), beside it. Nothing is overwritten:
    // a taken name gets "(2)".
    function extract(paths) {
        for (const archive of paths) {
            const dest = Files.parentOf(archive)
            ops.run(["unpack", dest, archive], result => {
                const made = result.done.map(d => d.to)
                if (!report(result) && result.cancelled)
                    root.win.flash(Tr.i18n("Stopped. Nothing was unpacked."))
                if (!made.length)
                    return
                if (Files.within(made[0], root.win.path))
                    root.win.selectWhenShown(made)
                if (!result.failed.length)
                    root.win.flash(Tr.i18n("“%1” is ready.", Files.nameOf(made[0])))
                offer({
                    text: Tr.i18n("“%1” was unpacked", Files.nameOf(archive)),
                    icon: unpackIcon,
                    run: done => ops.run(["trash"].concat(made), done)
                })
            }, "unpack", dest, 1, Files.nameOf(archive))
        }
    }

    // ---------------------------------------------------------------------------------------
    // Names

    function rename(entry, typed) {
        const name = typed.trim()
        if (!entry || !name || name === entry.n)
            return
        ops.run(["rename", entry.p, name], result => {
            if (report(result, name) || !result.done.length)
                return
            const to = result.done[0].to
            root.win.selectWhenShown([to])
            offer({
                text: "",
                icon: penIcon,
                run: done => ops.run(["rename", to, entry.n], done)
            })
        }, "rename")
    }

    // A new folder or empty text file, named at once.
    function create(folder) {
        const dir = root.win.path
        if (!root.win.canWrite)
            return
        const name = folder ? Tr.i18n("New folder")
            : Tr.i18nc("name of a new empty text file, without its extension", "New text file") + ".txt"
        ops.run([folder ? "new-folder" : "new-file", dir, name], result => {
            if (report(result) || !result.done.length)
                return
            const made = result.done[0].to
            root.win.renameWhenShown(made)
            offer({ text: "", icon: folder ? root.win.icons.folder : penIcon, run: done => ops.run(["trash", made], done) })
        }, "new")
    }
}
