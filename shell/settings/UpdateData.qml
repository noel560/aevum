import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// What the Update page shows: the state of the updates (aevum-update, tools/update) and of the
// backups (aevum-restore, tools/restore). The work itself runs in a system service, so closing
// Settings does not stop it; this only starts it and watches.
Scope {
    id: root

    // For trying the page with stand-ins: they are run as they are, without pkexec.
    readonly property string testUpdate: Quickshell.env("AEVUM_UPDATE_HELPER") || ""
    readonly property string testRestore: Quickshell.env("AEVUM_RESTORE_HELPER") || ""
    readonly property string updateHelper: testUpdate || "/usr/local/lib/aevum/aevum-update"
    readonly property string restoreHelper: testRestore || "/usr/local/lib/aevum/aevum-restore"
    function updateCommand(word) {
        return testUpdate ? [testUpdate, word] : ["pkexec", "--disable-internal-agent", updateHelper, word]
    }
    function restoreCommand(args) {
        return (testRestore ? [testRestore] : ["pkexec", "--disable-internal-agent", restoreHelper]).concat(args)
    }

    // The page is there only on a system that can be updated and restored: the helpers are
    // installed (install-backup.sh) and / is on Aevum's Btrfs layout (@, or a backup of it).
    property bool available: false
    // The page is on screen.
    property bool shown: false

    // aevum-update status
    property string job: ""
    property string phase: ""
    property real done: 0
    property real total: 0
    property int updated: 0
    property var problems: []
    property string errorKind: ""
    property var errorDetails: []
    property int interrupted: 0
    property bool restartNeeded: false
    property bool statusLoaded: false

    readonly property bool running: ["checking", "downloading", "backup", "installing", "finishing"].includes(phase)

    // aevum-update check: null until it has answered once.
    property var plan: null
    property var checkFailure: null    // { kind, details }
    property date checked
    readonly property bool checking: checker.running

    // aevum-restore list
    property var backups: []
    property bool pending: false
    property bool previous: false
    property int started: 0
    property bool listLoaded: false

    // A job that failed and has not been put away yet: { kind, details }.
    property var failure: null
    // It failed while the page was watching; an old failure is only shown while there is
    // something to update.
    property bool failureSeen: false
    property bool stopped: false       // the user has stopped a download
    property string starting: ""       // "install" or "download" while its service starts
    property string changing: ""       // "restore" or "undo" while it runs
    property var changeFailure: null   // the same for those two

    readonly property bool busy: running || starting !== "" || changing !== ""

    // The one word that decides what the page says.
    readonly property string view: {
        if (changing)
            return "restoring"
        if (!statusLoaded || !listLoaded)
            return "checking"
        if (running) {
            if (phase === "checking")
                return job === "install" ? "preparing" : "downloading"
            return phase
        }
        if (starting)
            return "preparing"
        if (changeFailure)
            return "restoreFailed"
        if (pending)
            return "restored"
        if (started)
            return "fromBackup"
        if (interrupted)
            return "interrupted"
        const updates = plan?.updates.length ?? 0
        if (failure && (failureSeen || updates > 0 || (plan?.questions.length ?? 0) > 0))
            return "failed"
        if (restartNeeded)
            return problems.length ? "problem" : "restart"
        if (checking)
            return "checking"
        if (checkFailure)
            return "checkFailed"
        if (plan?.questions.length)
            return "question"
        if (updates)
            return plan.download > 0 ? "available" : "ready"
        if (phase === "done" && job === "install" && updated > 0)
            return problems.length ? "problem" : "done"
        return "uptodate"
    }
    // Something waits for the user: the dot in the sidebar.
    readonly property bool attention: ["available", "ready", "restart", "problem", "interrupted", "restored", "fromBackup"].includes(view)

    function lines(text) { return text.split("\n").filter(l => l).map(l => l.split("\t")) }

    function readStatus(text) {
        const rows = lines(text)
        const value = name => rows.find(row => row[0] === name)?.[1] ?? ""
        const all = name => rows.filter(row => row[0] === name).map(row => row[1] ?? "")
        const progress = rows.find(row => row[0] === "progress")
        const wasRunning = running
        const first = !statusLoaded
        job = value("job")
        done = Number(progress?.[1] ?? 0)
        total = Number(progress?.[2] ?? 0)
        updated = Number(value("updated") || 0)
        problems = all("problem")
        interrupted = Number(value("interrupted") || 0)
        restartNeeded = rows.some(row => row[0] === "restart")
        errorKind = value("error")
        errorDetails = all("detail")
        phase = value("phase")
        statusLoaded = true
        // An automatic download that fails says nothing; the next one may work.
        if (phase === "failed" && (wasRunning || first) && (job === "install" || wasRunning)) {
            failure = { kind: errorKind || "failed", details: errorDetails }
            failureSeen = wasRunning
        }
        if (wasRunning && !running) {
            stopped = phase === "cancelled"
            loadBackups()
            if (phase !== "failed")
                check()
        }
    }

    function readCheck(text) {
        const rows = lines(text)
        const error = rows.find(row => row[0] === "error")
        if (error) {
            checkFailure = { kind: error[1], details: rows.filter(row => row[0] === "detail").map(row => row[1]) }
            plan = null
            return
        }
        const size = rows.find(row => row[0] === "size")
        plan = {
            updates: rows.filter(row => row[0] === "update")
                .map(row => ({ name: row[1], old: row[2] === "-" ? "" : row[2], version: row[3], repository: row[5] })),
            download: Number(size?.[1] ?? 0),
            questions: rows.filter(row => row[0] === "question").map(row => row[1]),
            restart: rows.some(row => row[0] === "restart"),
            rebuild: rows.filter(row => row[0] === "rebuild").map(row => row[1])
        }
        checkFailure = null
        checked = new Date()
    }

    function refresh() { if (!statusReader.running) statusReader.running = true }
    function loadBackups() { if (!list.running) list.running = true }
    function check() { if (available && !checker.running) checker.running = true }

    // The button of the user: forgets what went wrong before.
    function checkNow() {
        failure = null
        changeFailure = null
        stopped = false
        refresh()
        loadBackups()
        check()
    }

    function start(kind) {
        if (busy)
            return
        failure = null
        stopped = false
        starting = kind
        starter.command = updateCommand(kind)
        starter.running = true
    }
    function cancel() { canceller.running = true }

    // kind: "restore" with the number of a backup, or "undo".
    function change(kind, number) {
        if (busy)
            return
        changeFailure = null
        changing = kind
        changer.command = restoreCommand(kind === "undo" ? ["undo"] : ["restore", String(number)])
        changer.running = true
    }

    // Each time the page comes up.
    onShownChanged: {
        if (!shown || !available)
            return
        refresh()
        loadBackups()
        if (!plan && !running)
            check()
    }
    onAvailableChanged: {
        if (!available)
            return
        refresh()
        loadBackups()
        if (shown)
            check()
    }

    Timer {
        interval: root.running || root.starting ? 700 : 5000
        running: root.available && (root.shown || root.running)
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        running: true
        command: ["sh", "-c",
            '[ -n "$2" ] || case "$(findmnt -nro FSROOT -t btrfs --mountpoint /)" in /@*) ;; *) exit 1;; esac; [ -x "$0" ] && [ -x "$1" ]',
            root.updateHelper, root.restoreHelper, root.testUpdate]
        onExited: code => root.available = code === 0
    }
    Process {
        id: statusReader
        command: [root.updateHelper, "status"]
        stdout: StdioCollector { id: statusText }
        onExited: code => { if (code === 0) root.readStatus(statusText.text) }
    }
    Process {
        id: checker
        command: [root.updateHelper, "check"]
        stdout: StdioCollector { id: checkText }
        stderr: StdioCollector { id: checkProblem }
        onExited: code => {
            if (code !== 0 && !checkText.text.startsWith("error\t"))
                root.checkFailure = { kind: "failed", details: [checkProblem.text.trim()] }
            else
                root.readCheck(checkText.text)
        }
    }
    Process {
        id: list
        command: root.restoreCommand(["list"])
        stdout: StdioCollector { id: listText }
        onExited: code => {
            const rows = code === 0 ? root.lines(listText.text) : []
            root.pending = rows.some(row => row[0] === "pending")
            root.previous = rows.some(row => row[0] === "previous")
            root.started = Number(rows.find(row => row[0] === "started")?.[1] ?? 0)
            root.backups = rows.filter(row => row[0] === "backup").map(row => ({
                number: Number(row[1]), time: new Date(row[2]), kind: row[3], usable: row[5] === "ok",
                description: row[6] ?? ""
            }))
            root.listLoaded = true
        }
    }
    Process {
        id: starter
        stderr: StdioCollector { id: startProblem }
        onExited: code => {
            const kind = root.starting
            // 126: the password dialog was closed.
            if (code !== 0 && code !== 126) {
                root.failure = { kind: "failed", details: [startProblem.text.trim()] }
                root.failureSeen = true
            } else if (code === 0) {
                // Anything from here on is this job's, also if it has ended already.
                root.phase = "checking"
                root.job = kind
            }
            root.starting = ""
            root.refresh()
        }
    }
    Process {
        id: canceller
        command: root.updateCommand("cancel")
        onExited: root.refresh()
    }
    Process {
        id: changer
        stderr: StdioCollector { id: changeProblem }
        onExited: code => {
            const kind = root.changing
            if (code !== 0 && code !== 126)
                root.changeFailure = { kind: kind, details: [changeProblem.text.trim()] }
            else if (code === 0)
                root.changed(kind)
            root.listLoaded = false
            root.changing = ""
            root.loadBackups()
            root.refresh()
        }
    }
    signal changed(string kind)
}
