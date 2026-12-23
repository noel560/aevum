import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "../settings"
import "../files"

// What the store knows and does: the catalog, the installed apps, the updates, and the queue of
// installing and removing. The pages only show it.
Item {
    id: store

    readonly property string helper: Quickshell.env("AEVUM_STORE_HELPER") || "/usr/local/lib/aevum/aevum-store"
    // Said briefly at the bottom of the window.
    signal message(string text)

    // ---- the categories (tools/store: categories.rs) ----
    readonly property var categories: [
        { id: "internet", name: Tr.i18nc("app category", "Internet"), icon: Icons.globe, color: "#1677ff" },
        { id: "chat", name: Tr.i18nc("app category", "Communication"), icon: Icons.messageCircle, color: "#12a594" },
        { id: "media", name: Tr.i18nc("app category", "Music and video"), icon: Icons.play, color: "#e0447a" },
        { id: "games", name: Tr.i18nc("app category", "Games"), icon: Icons.gamepad2, color: "#7c5ce0" },
        { id: "graphics", name: Tr.i18nc("app category", "Pictures and graphics"), icon: Icons.brush, color: "#e8852b" },
        { id: "office", name: Tr.i18nc("app category", "Office"), icon: Icons.fileText, color: "#3d7bd6" },
        { id: "learning", name: Tr.i18nc("app category", "Learning and science"), icon: Icons.graduationCap, color: "#b0621c" },
        { id: "development", name: Tr.i18nc("app category", "Development"), icon: Icons.code, color: "#47506e" },
        { id: "tools", name: Tr.i18nc("app category", "Tools"), icon: Icons.wrench, color: "#6b7a90" }
    ]
    function category(id) { return categories.find(c => c.id === id) ?? null }

    // Every card seen, so that a page knows its app's name before the answer comes.
    property var seen: ({})
    // So that what reads card() notices new ones.
    property int seenCount: 0
    function remember(cards) {
        for (const card of cards)
            if (card?.id)
                seen[card.id] = card
        seenCount++
    }
    function card(id) {
        const known = seenCount >= 0 && (installedById[id] ?? seen[id])
        return known || { id: id, name: id, categories: [] }
    }

    // ---- the catalog ----
    property bool hasCatalog: false
    property bool refreshing: false
    property int refreshProgress: 0
    // Bumped when the lists have to be asked again.
    property int revision: 0
    // "" or why the catalog cannot be had: offline, source, space, other.
    property string problem: ""

    // NetworkManager says there is no network at all; or a question could not be answered.
    property bool netDown: false
    property bool unanswered: false
    readonly property bool offline: netDown || unanswered

    Process {
        id: network
        command: ["busctl", "get-property", "org.freedesktop.NetworkManager", "/org/freedesktop/NetworkManager",
                  "org.freedesktop.NetworkManager", "Connectivity"]
        stdout: StdioCollector {
            // 1: none. Without an answer nothing is assumed.
            onStreamFinished: {
                const down = text.trim() === "u 1"
                const back = store.netDown && !down
                store.netDown = down
                if (back)
                    store.retry()
            }
        }
    }
    Timer {
        interval: 5000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: network.running = true
    }

    function refresh(now) {
        if (refreshing)
            return
        refreshing = true
        refreshProgress = 0
        catalogQuery.now = now
        catalogQuery.run(now ? ["refresh", "now"] : ["refresh"])
    }
    Query {
        id: catalogQuery
        property bool now: false
        helper: store.helper
        onLine: value => {
            if (value.progress !== undefined)
                store.refreshProgress = value.progress
        }
        onDone: lines => {
            store.refreshing = false
            const last = lines[lines.length - 1] ?? {}
            if (last.catalog) {
                const changed = last.catalog === "new" || !store.hasCatalog
                store.problem = ""
                store.hasCatalog = true
                // "same" may be said without having asked the source.
                if (now || last.catalog === "new")
                    store.unanswered = false
                // The versions of the updates come from the catalog.
                if (last.catalog === "new")
                    store.checkUpdates()
                if (changed)
                    store.reload()
                else if (now)
                    store.message(Tr.i18n("The app list is up to date."))
            } else {
                store.problem = last.error ?? "other"
                if (last.error === "offline")
                    store.unanswered = true
                if (now && store.hasCatalog)
                    store.message(store.sentence(store.problem))
            }
        }
    }

    function reload() {
        revision++
        featuredQuery.run(["featured"])
    }
    function retry() {
        unanswered = false
        refresh(true)
        checkUpdates()
    }

    property var featured: null
    Query {
        id: featuredQuery
        helper: store.helper
        onLine: value => {
            if (!value.popular)
                return
            store.remember(value.popular.concat(value.week, value.day ? [value.day] : []))
            store.featured = value
            store.hasCatalog = true
        }
    }

    // ---- installed and updatable ----
    property var installed: []
    property bool installedKnown: false
    readonly property var installedById: {
        const map = {}
        for (const card of installed)
            map[card.id] = card
        return map
    }
    Query {
        id: installedQuery
        helper: store.helper
        onDone: lines => {
            const cards = lines.filter(l => l.id)
            store.installed = cards
            store.installedKnown = true
        }
    }

    property var updates: []
    // Steps of updating everything: shared parts alone are an update too.
    property int updateSteps: 0
    property real updateDownload: 0
    property string updateProblem: ""
    property bool checked: false
    property string checkedAt
    readonly property bool checking: updatesQuery.busy
    function checkUpdates() { updatesQuery.run(["updates"]) }
    Query {
        id: updatesQuery
        helper: store.helper
        onDone: lines => {
            const head = lines[0] ?? {}
            if (head.error) {
                store.updateProblem = head.error
                if (head.error === "offline")
                    store.unanswered = true
                return
            }
            const cards = lines.slice(1)
            store.remember(cards)
            store.updates = cards
            store.updateSteps = head.steps ?? 0
            store.updateDownload = head.download ?? 0
            store.updateProblem = ""
            store.checked = true
            store.checkedAt = new Date().toLocaleTimeString(Qt.locale(), Config.hour12 ? "h:mm AP" : "H:mm")
        }
    }
    function updatable(id) { return updates.some(card => card.id === id) }

    // ---- sizes ----
    // id → { download, app, shared, installed, free, fits } or { error }.
    property var sizes: ({})
    property var sizeQueue: []
    property var sizeWaiting: ({})
    // then(size) is called when it is known.
    function askSize(id, then) {
        const known = sizes[id]
        if (known && !known.error) {
            then?.(known)
            return
        }
        const list = sizeWaiting[id] ?? []
        if (then)
            list.push(then)
        sizeWaiting[id] = list
        forget(id)
        // The newest question first: that is the one on screen.
        sizeQueue = [id].concat(sizeQueue.filter(other => other !== id))
        nextSize()
    }
    function forget(id) {
        const next = Object.assign({}, sizes)
        delete next[id]
        sizes = next
    }
    function nextSize() {
        if (sizeQuery.busy || !sizeQueue.length)
            return
        sizeQuery.app = sizeQueue[0]
        sizeQueue = sizeQueue.slice(1)
        sizeQuery.run(["size", sizeQuery.app])
    }
    Query {
        id: sizeQuery
        property string app
        helper: store.helper
        onDone: lines => {
            const found = lines[lines.length - 1] ?? { error: "other" }
            if (found.error === "offline")
                store.unanswered = true
            else if (!found.error)
                store.unanswered = false
            const next = Object.assign({}, store.sizes)
            next[app] = found
            store.sizes = next
            const waiting = store.sizeWaiting[app] ?? []
            delete store.sizeWaiting[app]
            waiting.forEach(then => then(found))
            store.nextSize()
        }
    }

    function sizeText(bytes) { return Format.sizeText(bytes) }
    // Sizes of downloads are upper estimates (tools/store: translations).
    function upTo(bytes) { return Tr.i18nc("download size, an upper estimate", "up to %1", sizeText(bytes)) }

    // ---- what an app's button says ----
    function jobOf(id) { return jobs.find(job => job.ids.indexOf(id) !== -1) ?? null }
    // "busy", "queued", "asking", "update", "installed", "system" or "none".
    function stateOf(card) {
        const id = card?.id ?? ""
        const job = jobs.find(j => j.ids.indexOf(id) !== -1 && !j.finished[id])
        if (job)
            return job.started ? "busy" : "queued"
        if (asking === id)
            return "asking"
        if (installedById[id])
            return updatable(id) ? "update" : "installed"
        return card?.system ? "system" : "none"
    }
    // The .desktop file that opens it, "" if there is none.
    function launcherOf(card) {
        const own = installedById[card?.id ?? ""]
        return own ? own.launch ?? "" : card?.system ?? ""
    }
    function open(card) {
        const file = launcherOf(card)
        if (!file)
            return
        Quickshell.execDetached(["kstart", "--application", file.replace(/\.desktop$/, "")])
        message(Tr.i18n("Opening %1…", card.name))
    }

    // ---- questions before a change ----
    // The app whose size is being asked for before installing it from a list.
    property string asking
    function askInstall(card) {
        if (!card?.id || stateOf(card) !== "none")
            return
        asking = card.id
        askSize(card.id, size => {
            if (asking !== card.id)
                return
            asking = ""
            if (size.error) {
                message(sentence(size.error, card.name))
            } else if (!size.fits) {
                message(noRoom(size))
            } else {
                Confirm.ask({
                    title: Tr.i18n("Install %1?", card.name),
                    text: downloadText(size),
                    button: Tr.i18n("Install"),
                    accept: () => install(card)
                })
            }
        })
    }
    function downloadText(size) {
        return size.shared > 0
            ? Tr.i18n("Download: %1. Of this %2 are shared parts, which later apps can use too.", upTo(size.download), sizeText(size.shared))
            : Tr.i18n("Download: %1.", upTo(size.download))
    }
    function noRoom(size) {
        return Tr.i18n("Not enough free space: %1 needed, %2 free.", sizeText(size.installed), sizeText(size.free))
    }
    function askRemove(card) {
        Confirm.ask({
            title: Tr.i18n("Remove %1?", card.name),
            text: Tr.i18n("The app is removed from the computer. Your own files and its settings stay."),
            button: Tr.i18n("Remove"),
            danger: true,
            accept: () => enqueue("remove", card.id, card.name, [card.id])
        })
    }

    // ---- changes, one after the other ----
    property var jobs: []
    function install(card) { if (!jobOf(card.id)) enqueue("install", card.id, card.name, [card.id]) }
    function update(card) { if (!jobOf(card.id)) enqueue("update", card.id, card.name, [card.id]) }
    function updateAll() {
        if (!jobs.some(job => job.kind === "update"))
            enqueue("update", "", "", updates.map(card => card.id))
    }
    function enqueue(kind, target, name, ids) {
        jobs = jobs.concat(jobComponent.createObject(store, { kind: kind, target: target, name: name, ids: ids }))
        next()
    }
    function stop(job) {
        if (job.started) {
            job.stopping = true
            worker.write("cancel\n")
        } else {
            jobs = jobs.filter(other => other !== job)
            job.destroy()
        }
    }
    function next() {
        if (worker.running || !jobs.length)
            return
        const job = jobs[0]
        job.started = true
        worker.command = [helper, job.kind].concat(job.target ? [job.target] : [])
        worker.running = true
    }

    Component {
        id: jobComponent

        QtObject {
            // "install", "update" or "remove"; target "": everything that can be updated.
            property string kind
            property string target
            property string name
            property var ids: []
            property bool started: false
            property bool stopping: false
            // Another program is changing the apps.
            property bool waiting: false
            // Of the whole job, and of the step under way.
            property int progress: 0
            property int part: 0
            property string current
            // id → true once it is through.
            property var finished: ({})
            property bool failed: false
        }
    }

    Process {
        id: worker
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                const job = store.jobs[0]
                let value
                try {
                    value = JSON.parse(line)
                } catch (e) {
                    return
                }
                if (!job)
                    return
                if (value.waiting) {
                    job.waiting = true
                } else if (value.plan) {
                    job.waiting = false
                } else if (value.progress !== undefined) {
                    job.waiting = false
                    job.progress = value.progress
                    job.part = value.part
                    job.current = value.app ?? ""
                } else if (value.done !== undefined) {
                    job.finished = Object.assign({ [value.done]: true }, job.finished)
                    store.unanswered = false
                } else if (value.failed !== undefined || value.error !== undefined) {
                    job.failed = true
                    const why = value.why ?? value.error
                    if (why === "offline")
                        store.unanswered = true
                    const name = value.failed ? store.card(value.failed).name : job.name
                    store.message(why === "space" && value.need !== undefined
                        ? store.noRoom({ installed: value.need, free: value.free })
                        : store.sentence(why, name))
                }
            }
        }
        onExited: code => {
            Qt.callLater(() => {
                const job = store.jobs[0]
                if (!job || !job.started)
                    return
                store.jobs = store.jobs.slice(1)
                if (code === 0 && job.kind === "update" && !job.failed)
                    store.message(job.target ? Tr.i18n("%1 was updated.", job.name) : Tr.i18n("The apps are up to date now."))
                else if (code === 0 && job.kind === "install")
                    store.message(Tr.i18n("%1 is installed. You find it in the launcher too.", job.name))
                else if (code === 0 && job.kind === "remove")
                    store.message(Tr.i18n("%1 was removed.", job.name))
                else if (code !== 0 && !job.failed && !job.stopping)
                    store.message(store.sentence("other", job.name))
                job.destroy()
                // What the sizes were is not true any more.
                store.sizes = ({})
                installedQuery.run(["installed"])
                store.checkUpdates()
                store.next()
            })
        }
    }

    // The sentence for the helper's word (tools/store: "why").
    function sentence(why, name) {
        switch (why) {
        case "offline": return Tr.i18n("No internet connection.")
        case "space": return Tr.i18n("There is not enough free space.")
        case "denied": return Tr.i18n("Permission was not given.")
        case "missing": return Tr.i18n("This app is not available any more.")
        case "installed": return Tr.i18n("It is installed already.")
        case "untrusted": return Tr.i18n("The download could not be verified, so it was not installed.")
        case "source": return Tr.i18n("Flathub, the source of the apps, is not set up on this computer.")
        }
        return name ? Tr.i18n("Something went wrong with %1. Try again later.", name) : Tr.i18n("Something went wrong. Try again later.")
    }

    // ---- automatic updates ----
    // aevum-store auto-update (a timer of the session) reads this file too.
    property bool autoUpdate: true
    function setAutoUpdate(on) {
        autoUpdate = on
        settingsFile.setText(JSON.stringify({ autoUpdate: on }) + "\n")
    }
    FileView {
        id: settingsFile
        path: Config.dir + "/store.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                store.autoUpdate = JSON.parse(text()).autoUpdate !== false
            } catch (e) {
                store.autoUpdate = true
            }
        }
    }

    // Called once, by the window.
    function start() {
        installedQuery.run(["installed"])
        featuredQuery.run(["featured"])
        refresh(false)
        checkUpdates()
    }
}
