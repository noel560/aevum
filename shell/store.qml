//@ pragma AppId org.aevum.store
//@ pragma RespectSystemStyle
//@ pragma NativeTextRendering
import QtQuick
import Quickshell
import Quickshell.Io
import "settings"
import "store"

// The app store (design/store.html, A), a process of its own with a single window:
// session/org.aevum.store.desktop. The work is done by aevum-store (tools/store).
ShellRoot {
    Component.onCompleted: Quickshell.watchFiles = false

    StoreWindow {
        id: window
        // Words to search for, given at the start (session/aevum-appstore).
        Component.onCompleted: {
            const words = Quickshell.env("AEVUM_STORE_SEARCH")
            if (words)
                setSearch(words)
        }
    }

    // qs ipc --pid <pid> call store …: for testing.
    IpcHandler {
        target: "store"
        // From session/aevum-appstore: the one already running comes forward.
        function open(words: string): void { window.open(words) }
        function go(page: string): void { window.go(page) }
        function search(text: string): void { window.setSearch(text) }
        function install(id: string): void { window.store.askInstall(window.store.card(id), false) }
        function installNow(id: string): void { window.store.install(window.store.card(id)) }
        function remove(id: string): void { window.store.askRemove(window.store.card(id)) }
        function update(id: string): void { if (id) window.store.update(window.store.card(id)); else window.store.updateAll() }
        function stop(): void { const job = window.store.jobs[0]; if (job) window.store.stop(job) }
        function confirm(): void { Confirm.accept() }
        function back(): void { window.history.back() }
        function close(): void { window.quit() }
        function mode(value: string): void { Theme.setDark(value === "dark") }
        function state(): string {
            const s = window.store
            return JSON.stringify({
                page: window.current, visible: window.visible, autoUpdate: s.autoUpdate, hasCatalog: s.hasCatalog, offline: s.offline, problem: s.problem,
                installed: s.installed.map(c => c.id), updates: s.updates.map(c => c.id),
                jobs: s.jobs.map(j => ({ kind: j.kind, id: j.target, progress: j.progress, waiting: j.waiting })),
                confirm: Confirm.request ? Confirm.request.title : null, toast: window.toastText
            })
        }
    }
}
