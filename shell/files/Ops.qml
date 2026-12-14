import QtQuick
import Quickshell
import Quickshell.Io

// Runs the changes of the helper (tools/files: ops.rs, trash.rs), one process each. Its
// events come as JSON lines (tools/files/src/ui.rs); its questions about taken names wait
// in `questions`, one shown at a time, and are answered on its stdin.
Item {
    id: root

    required property string helper
    // [{ job, info }]: info is the "ask" line (ask: the taken path, kind, both, left, src, dst).
    property var questions: []
    readonly property var question: questions.length ? questions[0] : null
    // The jobs running.
    property var jobs: []
    // Every job at its end, before its own callback (JobNotices.qml).
    signal finished(var job, var result)

    // args: the helper's arguments; done(result) at the end, with result: { ok, cancelled,
    // done: [{ from, to, replaced }], trashed: [{ from, to }], failed: [{ path, why, detail }] }.
    // items: how many entries it is about, subject: the one it is about (for the card).
    function run(args, done, kind, dest, items, subject) {
        const job = jobComponent.createObject(root, {
            command: [helper].concat(args), kind: kind || args[0], dest: dest || "", whenDone: done || null,
            items: items || 0, subject: subject || ""
        })
        jobs = jobs.concat(job)
        job.running = true
        return job
    }

    function answer(choice, all) {
        const q = questions[0]
        if (!q)
            return
        questions = questions.slice(1)
        q.job.asking = questions.some(other => other.job === q.job)
        if (q.job.running)
            q.job.write(choice + (all ? " all" : "") + "\n")
    }
    function cancel(job) {
        job.cancelled = true
        if (job.running)
            job.write("cancel\n")
        questions = questions.filter(q => q.job !== job)
    }

    Component {
        id: jobComponent

        Process {
            id: job
            property string kind
            property string dest
            property int items
            property string subject
            property var whenDone
            readonly property real started: Date.now()
            property bool cancelled: false
            property real total: 0
            property real bytes: 0
            property int count: 0
            property string current
            property var done: []
            property var trashed: []
            property var failed: []
            // Shown as a card when it takes a while or is large.
            property bool slow: false
            // Waiting for an answer: the question is shown instead.
            property bool asking: false
            readonly property bool shown: !asking && (slow || total >= 30 * 1024 * 1024)

            stdinEnabled: true
            stdout: SplitParser {
                onRead: line => {
                    let value
                    try {
                        value = JSON.parse(line)
                    } catch (e) {
                        return
                    }
                    if (value.ask !== undefined) {
                        job.asking = true
                        root.questions = root.questions.concat({ job: job, info: value })
                    } else if (value.progress !== undefined) {
                        job.bytes = value.progress
                        job.current = value.name
                    } else if (value.total !== undefined) {
                        job.total = value.total
                        job.count = value.count
                    } else if (value.done !== undefined) {
                        job.done.push({ from: value.from, to: value.done, replaced: value.replaced })
                    } else if (value.trashed !== undefined) {
                        job.trashed.push({ from: value.trashed, to: value.to })
                    } else if (value.failed !== undefined) {
                        job.failed.push({ path: value.failed, why: value.why, detail: value.detail })
                    }
                }
            }
            stderr: StdioCollector {}
            onExited: code => {
                // The last lines may still be on their way.
                Qt.callLater(() => {
                    root.jobs = root.jobs.filter(j => j !== job)
                    root.questions = root.questions.filter(q => q.job !== job)
                    const result = {
                        ok: code === 0, cancelled: job.cancelled, done: job.done,
                        trashed: job.trashed, failed: job.failed
                    }
                    // A helper that could not even start.
                    if (code !== 0 && !job.cancelled && !job.failed.length && !job.done.length && !job.trashed.length)
                        result.failed = [{ path: "", why: "other", detail: job.stderr.text.trim() }]
                    root.finished(job, result)
                    if (job.whenDone)
                        job.whenDone(result)
                    job.destroy()
                })
            }
            // Process takes no children.
            property Timer slowTimer: Timer {
                interval: 700
                running: job.running && !job.asking
                onTriggered: job.slow = true
            }
        }
    }
}
