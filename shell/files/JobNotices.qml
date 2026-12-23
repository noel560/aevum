import QtQuick
import Quickshell
import ".."
import "../settings"
import "files.js" as Files

// The work still going on when the window is closed goes on: the window only hides, and the
// shell shows the jobs as notifications (org.freedesktop.Notifications), with progress and a
// Stop button; a click on one brings the window back. A question (a taken name, a confirmation)
// asks for that with a notification of its own. Each job ends with one saying how it went. Files
// quits when nothing is left. If no notification can be shown, the window comes back instead,
// so nothing goes on unseen.
Item {
    id: root

    required property var win
    readonly property var ops: win.actions.ops
    // The window is closed and the work goes on.
    property bool active: false
    // The notification of each job, and of a confirmation ("confirm"): key → Notice.
    readonly property var notices: new Map()

    readonly property string icon: "system-file-manager"

    // From FilesWindow when it is closed: true if it may quit at once.
    function close() {
        if (!ops.jobs.length && !Confirm.request)
            return true
        active = true
        root.win.visible = false
        monitor.running = true
        update()
        return false
    }
    // The window again, with its own cards and questions: the notifications go.
    function show() {
        if (!active)
            return
        active = false
        root.win.visible = true
        // What already ended stays in the list; the rest is in the window now.
        for (const [key, n] of Array.from(notices))
            if (n.ending)
                notices.delete(key)
            else
                drop(key)
    }

    function title(job) {
        return ({
            copy: Tr.i18np("Copying %1 item", "Copying %1 items", job.items),
            move: Tr.i18np("Moving %1 item", "Moving %1 items", job.items),
            zip: Tr.i18np("Compressing %1 item", "Compressing %1 items", job.items),
            unpack: Tr.i18n("Unpacking “%1”", job.subject),
            trash: Tr.i18n("Moving to the Trash"),
            restore: Tr.i18n("Restoring"),
            delete: Tr.i18n("Deleting")
        })[job.kind] ?? Tr.i18n("Files is working")
    }
    function progressText(job) {
        const parts = []
        if (job.dest)
            parts.push(Tr.i18nc("where files are copied or moved", "to “%1”", root.win.folderLabel(job.dest)))
        if (job.total > 0)
            parts.push(Tr.i18nc("progress of copying: done of all", "%1 of %2", root.win.sizeText(job.bytes), root.win.sizeText(job.total)))
        return parts.join(" · ")
    }
    function percent(job) {
        return job.total > 0 ? Math.max(0, Math.min(100, Math.floor(job.bytes / job.total * 100))) : 0
    }

    // How it went, once a job has ended while the window was closed.
    function ending(job, result) {
        const failed = result.failed.filter(f => f.why !== "cancelled")
        const made = result.done.filter(d => d.to)
        const count = made.length || result.trashed.length
        const place = root.win.folderLabel(job.dest)
        if (result.cancelled && !failed.length)
            return {
                summary: Tr.i18nc("a job of Files was stopped", "Stopped"),
                body: job.kind === "zip" ? Tr.i18n("No archive was made.")
                    : job.kind === "unpack" ? Tr.i18n("Nothing was unpacked.")
                    : count ? Tr.i18np("%1 item was already done.", "%1 items were already done.", count)
                    : Tr.i18n("Nothing was changed.")
            }
        let summary = ""
        switch (job.kind) {
        case "copy": summary = made.length ? Tr.i18np("%1 item copied to “%2”", "%1 items copied to “%2”", made.length, place) : ""; break
        case "move": summary = made.length ? Tr.i18np("%1 item moved to “%2”", "%1 items moved to “%2”", made.length, place) : ""; break
        case "zip": summary = made.length ? Tr.i18n("“%1” was made", Files.nameOf(made[0].to)) : ""; break
        case "unpack": summary = made.length ? Tr.i18n("“%1” was unpacked", job.subject) : ""; break
        case "trash": summary = result.trashed.length ? Tr.i18np("%1 item was moved to the Trash", "%1 items were moved to the Trash", result.trashed.length) : ""; break
        case "restore": summary = made.length ? Tr.i18np("%1 item restored", "%1 items restored", made.length) : ""; break
        case "delete": summary = made.length ? Tr.i18np("%1 item deleted for good", "%1 items deleted for good", made.length) : ""; break
        }
        if (!failed.length)
            return { summary: summary || Tr.i18nc("a job of Files has ended", "Done"), body: "" }
        // What went wrong, after what went well, if anything did.
        const missed = Tr.i18np("%1 item could not be handled.", "%1 items could not be handled.", failed.length)
        const first = root.win.actions.failureText(failed[0])
        return summary ? { summary: summary, body: missed + " " + first, error: true }
                       : { summary: missed, body: first, error: true }
    }

    Connections {
        target: root.ops
        function onFinished(job, result) {
            if (!root.active)
                return
            const notice = root.notices.get(job)
            const end = root.ending(job, result)
            // A quick job that went well needs no word; a shown one is always closed with one.
            if (!notice && !end.error && !result.cancelled)
                return
            const target = notice ?? root.notice(job)
            target.finish(end)
        }
    }

    function notice(key) {
        const made = noticeComponent.createObject(root)
        notices.set(key, made)
        return made
    }

    // Brings the notifications in line with the jobs, about once a second.
    function update() {
        if (!active)
            return
        for (const job of ops.jobs) {
            // Only what runs for a while is shown (a second; at once when asking).
            if (!notices.has(job) && !job.asking && Date.now() - job.started < 1000)
                continue
            const n = notices.get(job) ?? notice(job)
            const question = ops.questions.find(q => q.job === job)
            if (question)
                n.send({
                    summary: Tr.i18n("Files is waiting for your answer"),
                    body: root.questionText(question.info), asking: true
                })
            else
                n.send({ summary: title(job), body: progressText(job), value: percent(job), stop: ["copy", "move", "zip", "unpack"].indexOf(job.kind) !== -1 })
        }
        if (Confirm.request && !notices.has("confirm"))
            notice("confirm").send({ summary: Tr.i18n("Files is waiting for your answer"), body: Confirm.request.title, asking: true })
        else if (!Confirm.request && notices.has("confirm"))
            drop("confirm")
        // Nothing left to do or to tell: done.
        if (!ops.jobs.length && !Confirm.request && Array.from(notices.values()).every(n => n.settled))
            Qt.quit()
    }
    function drop(key) {
        const n = notices.get(key)
        if (!n)
            return
        n.close()
        notices.delete(key)
    }
    function questionText(info) {
        const name = Files.nameOf(info.ask)
        const place = root.win.folderLabel(Files.parentOf(info.ask))
        return info.kind === "folders" ? Tr.i18n("There is already a folder named “%1” in “%2”", name, place)
            : info.kind === "files" ? Tr.i18n("There is already a file named “%1” in “%2”", name, place)
            : Tr.i18n("There is already an item named “%1” in “%2”", name, place)
    }
    // A notification could not be shown: the window is the only way left to tell.
    function unseen() {
        show()
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        onTriggered: root.update()
    }
    Connections {
        target: root.ops
        enabled: root.active
        function onQuestionsChanged() { Qt.callLater(root.update) }
    }
    Connections {
        target: Confirm
        enabled: root.active
        function onRequestChanged() { Qt.callLater(root.update) }
    }

    // A click on a notification or its Stop button.
    NoticeClicks {
        id: monitor
        onClosed: id => {
            // The next update shows it anew.
            for (const n of root.notices.values())
                if (n.id === id && !n.ending)
                    n.id = 0
        }
        onInvoked: (id, action) => {
            const entry = Array.from(root.notices).find(([, notice]) => notice.id === id)
            if (!entry)
                return
            if (action === "stop" && entry[0] !== "confirm")
                root.ops.cancel(entry[0])
            else if (action === "default" || action === "show")
                root.show()
        }
    }

    Component {
        id: noticeComponent

        Notice {
            appName: Tr.i18n("Files")
            appIcon: root.icon
            desktopEntry: "org.aevum.files"
            onFailed: root.unseen()
            onDelivered: root.update()
        }
    }
}
