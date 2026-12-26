import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The system update (design/update.html, variant A): one card that says what the situation is
// and what to do, then the settings and the way back to a backup.
Page {
    id: page

    required property UpdateData data
    signal backupsRequested()
    signal storageRequested()

    targets: ({ update: hero, autoDownload: autoSection, backups: backupSection })

    readonly property string view: data.view
    readonly property var plan: data.plan

    // The apps of the launcher by their packages, so that the changes can name them.
    Packages { id: packages }
    readonly property var appIds: Apps.list.map(e => e.id)
    onAppIdsChanged: if (visible) packages.load(appIds)
    onVisibleChanged: if (visible) packages.load(appIds)
    readonly property var changedApps: {
        const found = []
        for (const id in packages.owners) {
            // Our own packages carry apps (Files, Settings…), but they are the desktop, not those apps.
            const update = plan?.updates.find(u => u.name === packages.owners[id].pkg && !u.name.startsWith("aevum-"))
            if (update && !found.some(f => f.update === update))
                found.push({ name: Apps.list.find(e => e.id === id)?.name ?? update.name, update: update })
        }
        return found
    }
    function versions(update) {
        const to = UpdateTexts.version(update.version)
        return update.old ? UpdateTexts.version(update.old) + " → " + to : to
    }

    readonly property int apps: changedApps.length
    readonly property int parts: (plan?.updates.length ?? 0) - apps
    readonly property string appCount: Tr.i18np("%1 app", "%1 apps", apps)
    readonly property string partCount: Tr.i18np("%1 part of the system", "%1 parts of the system", parts)
    readonly property string summary: !apps ? Tr.i18np("%1 part of the system will be renewed", "%1 parts of the system will be renewed", parts)
        : !parts ? Tr.i18np("%1 app will be renewed", "%1 apps will be renewed", apps)
        : Tr.i18nc("%1 is like '3 apps', %2 like '44 parts of the system'", "%1 and %2 will be renewed", appCount, partCount)

    // Our own parts that are built for one version of Qt and KWin. Our package repository sends them
    // with the new version, so this is for an update that comes without them.
    readonly property string rebuildWarning: plan?.rebuild.includes("quickshell")
        ? Tr.i18n("This update changes a part the desktop is built on. If the desktop does not appear after the restart, turn the computer on again, and choose “Saved states” in the menu that appears first.")
        : plan?.rebuild.includes("effects")
        ? Tr.i18n("After this update the glass look may be partly missing for a while. A later update brings it back.") : ""

    function askInstall() {
        Confirm.ask({
            title: Tr.i18n("Install the update?"),
            text: [Tr.i18n("A backup of the present state is made first. Do not turn the computer off while it installs, and put a laptop on its charger. You decide when to restart."), rebuildWarning].filter(s => s).join("\n\n"),
            button: Tr.i18nc("button: starts installing updates", "Install"),
            accept: () => data.start("install")
        })
    }
    function showChanges() {
        const rows = changedApps.map(a => ({ name: a.name, value: versions(a.update) }))
        if (parts)
            rows.push({ name: Tr.i18n("Parts of the system"), value: Tr.i18np("%1 updated", "%1 updated", parts) })
        const shown = changedApps.map(a => a.update)
        const language = Tr.i18nc("language of the list of new things: “en” or “hu”", "en")
        const news = plan.changes.slice(0, 5).map(c => language === "hu" ? c.hu : c.en)
        // Nothing to tell about the desktop: say why, rather than show nothing.
        const desktop = plan.updates.some(u => u.name.startsWith("aevum-"))
        Confirm.ask({
            title: Tr.i18n("What changes?"),
            text: news.length ? ""
                : desktop ? Tr.i18n("Aevum and parts of the system get newer versions.")
                : Tr.i18n("This update brings newer parts of the system. Aevum itself stays the same."),
            bullets: news,
            link: { text: Tr.i18n("All Changes"), url: "https://github.com/noel560/aevum/releases/latest" },
            rows: rows,
            advanced: plan.updates.filter(u => !shown.includes(u)).map(u => ({ name: u.name, value: versions(u) }))
        })
    }
    function showDetails(lines, terminal) {
        Confirm.ask({
            title: Tr.i18n("Details"),
            text: Tr.i18n("This is the message of the system, in English. If you ask for help, send it along."),
            output: lines.join("\n") + (terminal ? "\n\n" + Tr.i18n("For advanced users, in Terminal:") + "\nsudo pacman -Syu" : "")
        })
    }
    function askRestore(backup) {
        Confirm.ask({
            title: Tr.i18n("Restore this state?"),
            text: backup.time ? Tr.i18nc("%1 is the name of a backup, %2 when it was made", "%1, %2",
                      UpdateTexts.backupName(backup.description), UpdateTexts.when(backup.time)) : "",
            parts: [
                { title: Tr.i18n("Stays"), text: Tr.i18n("Your files and pictures, your password, and the apps installed from the Store.") },
                { title: Tr.i18n("Goes back"), text: Tr.i18n("The system and its settings. What has come to the computer since then (a program installed as part of the system, a new account, a Wi-Fi network) will be gone.") }
            ],
            note: Tr.i18n("It asks for your password. Restart the computer afterwards."),
            button: Tr.i18nc("button: restores a backup", "Restore"),
            danger: true,
            accept: () => {
                memory.restoredTo = backup.time ? backup.time.toISOString() : ""
                data.change("restore", backup.number)
            }
        })
    }
    function backupByNumber(number) {
        return data.backups.find(b => b.number === number) ?? { number: number, time: null, description: "" }
    }

    // What the list of the restore tool cannot tell: which state was chosen.
    FileView {
        id: state
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/aevum-update.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: memory
            property string restoredTo: ""
            property bool undone: false
        }
    }
    Connections {
        target: page.data
        function onChanged(kind) { memory.undone = kind === "undo" }
    }
    readonly property string restoredTo: memory.restoredTo ? UpdateTexts.when(new Date(memory.restoredTo)) : ""

    // Everything the card says in one place.
    readonly property var card: {
        const d = data
        const blue = Theme.accent
        const green = Theme.dark ? "#4fd08a" : "#1f9d55"
        const amber = Theme.dark ? "#f0b45a" : "#b7720c"
        const red = Theme.dark ? "#ff7a7f" : "#d93a40"
        const restart = { text: Tr.i18n("Restart"), run: () => SessionActions.reboot.action() }
        const details = lines => ({ text: Tr.i18n("Details"), run: () => showDetails(lines, false) })
        const again = { text: Tr.i18n("Try Again"), run: () => d.start("install") }
        const install = { text: Tr.i18n("Update Now"), run: askInstall }
        const changes = { text: Tr.i18n("What Changes?"), run: showChanges }
        const power = Tr.i18n("Do not turn the computer off from here on.")
        switch (view) {
        case "uptodate":
            // Nothing newer, but only because nothing new has arrived for long.
            if (plan?.old) return {
                tone: amber, icon: Icons.triangleAlert, title: Tr.i18n("No updates for a while"),
                text: Tr.i18np("The last one came out %1 day ago. Your computer works fine, but it gets no security fixes for now. Check that it is connected to the internet.",
                    "The last one came out %1 days ago. Your computer works fine, but it gets no security fixes for now. Check that it is connected to the internet.", plan.old),
                other: { text: Tr.i18n("Check Now"), run: () => d.checkNow() } }
            return {
            tone: green, icon: Icons.check, title: Tr.i18n("The system is up to date"),
            text: d.checked.getTime() ? Tr.i18nc("%1 is like 'today, 13:40'", "Last checked: %1", UpdateTexts.when(d.checked)) : "",
            other: { text: Tr.i18n("Check Now"), run: () => d.checkNow() } }
        case "checking": return {
            tone: blue, icon: Icons.refreshCw, spin: true, title: Tr.i18n("Looking for updates…"),
            text: Tr.i18n("This changes nothing on the computer."), any: true }
        case "available": return {
            tone: blue, icon: Icons.download, title: Tr.i18n("An update is available"),
            text: Tr.i18nc("%1 says what is renewed, %2 is a size", "%1 · %2 to download", summary, Units.size(plan.download)),
            hintIcon: rebuildWarning ? Icons.triangleAlert : Icons.shieldCheck,
            hint: rebuildWarning || Tr.i18n("A backup is made first, so you can go back to the present state. Restart the computer at the end."),
            main: install, other: changes }
        case "ready": return {
            tone: blue, icon: Icons.download, title: Tr.i18n("The update can be installed"),
            text: Tr.i18nc("%1 says what is renewed", "Already downloaded. %1", summary),
            hintIcon: rebuildWarning ? Icons.triangleAlert : Icons.shieldCheck,
            hint: rebuildWarning || Tr.i18n("A backup is made first."),
            main: { text: Tr.i18n("Install Now"), run: askInstall }, other: changes }
        case "preparing": return {
            tone: blue, icon: Icons.refreshCw, spin: true, title: Tr.i18n("Getting ready…"),
            text: Tr.i18n("You can keep using the computer."), any: true,
            other: d.running ? { text: Tr.i18n("Cancel"), run: () => d.cancel() } : null }
        case "downloading": return {
            tone: blue, icon: Icons.download, title: Tr.i18n("Downloading…"),
            text: Tr.i18n("You can keep using the computer."),
            any: d.total <= 0, progress: d.total > 0 ? d.done / d.total : -1,
            amount: d.total > 0 ? Tr.i18nc("%1 and %2 are sizes", "%1 of %2", Units.size(d.done), Units.size(d.total)) : "",
            hintIcon: Icons.info, hint: Tr.i18n("You can close Settings, the download goes on."),
            other: { text: Tr.i18n("Cancel"), run: () => d.cancel() } }
        case "backup": return {
            tone: blue, icon: Icons.shieldCheck, title: Tr.i18n("Making a backup…"),
            text: Tr.i18n("If you do not like something, you can come back here."), any: true,
            hintIcon: Icons.power, hint: power }
        case "installing": return {
            tone: blue, icon: Icons.loaderCircle, spin: true, title: Tr.i18n("Installing…"),
            text: Tr.i18n("You can use the computer meanwhile, but do not turn it off."),
            any: d.total <= 0, progress: d.total > 0 ? d.done / d.total : -1,
            amount: d.total > 0 ? Tr.i18nc("progress of an installation", "%1 of %2 parts", d.done, d.total) : "",
            hintIcon: Icons.power, hint: Tr.i18n("It cannot be stopped any more. You can close Settings.") }
        case "finishing": return {
            tone: blue, icon: Icons.loaderCircle, spin: true, title: Tr.i18n("Finishing…"),
            text: Tr.i18n("The last touches. Do not turn the computer off yet."), any: true }
        case "restart": return {
            tone: blue, icon: Icons.power, title: Tr.i18n("Restart the computer"),
            text: Tr.i18n("The update is installed. It takes effect after a restart."),
            hintIcon: Icons.info, hint: Tr.i18n("Save your work first. Until the restart a program may behave oddly."),
            main: restart }
        case "done": return {
            tone: green, icon: Icons.check, title: Tr.i18n("Done, the system is up to date"),
            text: Tr.i18np("%1 part was updated. No restart is needed.", "%1 parts were updated. No restart is needed.", d.updated),
            other: { text: Tr.i18n("Check Now"), run: () => d.checkNow() } }
        case "problem": return {
            tone: amber, icon: Icons.triangleAlert, title: Tr.i18n("Done, but one step did not succeed"),
            text: Tr.i18n("The update is installed. Restart the computer, and if something does not work, restore the earlier state."),
            main: restart, other: details(d.problems) }
        case "interrupted": return {
            tone: red, icon: Icons.triangleAlert, title: Tr.i18n("The update was cut in half"),
            text: Tr.i18n("The computer or the update stopped while installing. Your files are safe. Finish it now, because some programs may fail until then."),
            hintIcon: Icons.info, hint: Tr.i18n("If it cannot be finished, restoring helps."),
            main: { text: Tr.i18n("Finish the Update"), run: () => d.start("install") },
            other: { text: Tr.i18n("Go Back to Before the Update"), run: () => askRestore(backupByNumber(d.interrupted)) } }
        case "question":
        case "failed":
        case "checkFailed": {
            const found = view === "question" ? { kind: "question", details: plan.questions }
                : view === "failed" ? d.failure : d.checkFailure
            const e = UpdateTexts.error(found.kind, found.details)
            const retry = view === "failed" ? again : { text: Tr.i18n("Try Again"), run: () => d.checkNow() }
            const question = found.kind === "question"
            const show = { text: Tr.i18n("Details"), run: () => showDetails(found.details, question) }
            return {
                tone: amber, icon: e.icon, title: e.title, text: e.text,
                hintIcon: Icons.check, hint: Tr.i18n("Nothing on your computer has changed."),
                main: question ? show : e.storage ? { text: Tr.i18n("Open Storage"), run: () => page.storageRequested() } : retry,
                other: question || e.storage ? retry : show }
        }
        case "restoring": return {
            tone: blue, icon: Icons.history, title: Tr.i18n("Restoring…"),
            text: Tr.i18n("Do not turn the computer off. Your files are not touched."), any: true }
        case "restoreFailed": return {
            tone: amber, icon: Icons.triangleAlert,
            title: d.changeFailure.kind === "undo" ? Tr.i18n("The restore could not be taken back") : Tr.i18n("The system could not be restored"),
            text: Tr.i18n("Nothing on your computer has changed."),
            main: { text: Tr.i18nc("button: closes a message", "OK"), run: () => d.checkNow() },
            other: details(d.changeFailure.details) }
        case "restored": return {
            tone: blue, icon: Icons.power, title: Tr.i18n("Restart the computer"),
            text: memory.undone ? Tr.i18n("After the restart the state from before the restore comes back.")
                : restoredTo ? Tr.i18nc("%1 is when the backup was made", "After the restart this state comes back: %1.", restoredTo)
                : Tr.i18n("The restored state comes back after the restart."),
            hintIcon: Icons.info, hint: Tr.i18n("Save your work first. Updates have to wait until after the restart."),
            main: restart,
            other: { text: Tr.i18n("Undo the Restore"), run: () => d.change("undo") } }
        case "fromBackup": return {
            tone: amber, icon: Icons.history, title: Tr.i18n("The computer is running from a saved state"),
            text: Tr.i18n("It cannot be updated like this, and changes to the system are lost at the next restart. Your files stay."),
            main: { text: Tr.i18n("Keep This State"), run: () => askRestore(backupByNumber(d.started)) } }
        }
        return { tone: blue, icon: Icons.refreshCw, title: "", text: "" }
    }

    Rectangle {
        id: hero
        function flash() {}
        width: parent.width
        height: body.height + 44
        radius: 18
        color: WindowLook.card
        border.width: 1
        border.color: WindowLook.cardEdge

        Column {
            id: body
            x: 22
            y: 22
            width: parent.width - 44
            spacing: 16

            Item {
                width: parent.width
                height: Math.max(mark.height, words.height)

                Rectangle {
                    id: mark
                    width: 60
                    height: 60
                    radius: 30
                    anchors.verticalCenter: parent.verticalCenter
                    color: Qt.alpha(page.card.tone, .15)
                    Icon {
                        id: symbol
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        color: page.card.tone
                        path: page.card.icon
                    }
                    RotationAnimator {
                        target: symbol
                        running: !!page.card.spin && page.visible
                        from: 0; to: 360; duration: 1600
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) symbol.rotation = 0
                    }
                }
                Column {
                    id: words
                    anchors { left: mark.right; leftMargin: 16; right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: page.card.title
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: 20; weight: Font.Bold }
                    }
                    Text {
                        visible: text !== ""
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: page.card.text
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 13 }
                    }
                }
            }

            // The meter: a known share, or a piece going to and fro.
            Column {
                visible: !!page.card.any || page.card.progress >= 0
                width: parent.width
                spacing: 6
                Rectangle {
                    id: meter
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Theme.line
                    clip: true
                    Rectangle {
                        visible: !page.card.any
                        width: parent.width * Math.max(0, Math.min(1, page.card.progress ?? 0))
                        height: parent.height
                        radius: 4
                        color: Theme.accent
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                    Rectangle {
                        visible: !!page.card.any
                        width: parent.width * .3
                        height: parent.height
                        radius: 4
                        color: Theme.accent
                        SequentialAnimation on x {
                            running: !!page.card.any && page.visible
                            loops: Animation.Infinite
                            NumberAnimation { from: 0; to: meter.width * .7; duration: 1500; easing.type: Easing.InOutSine }
                            NumberAnimation { from: meter.width * .7; to: 0; duration: 1500; easing.type: Easing.InOutSine }
                        }
                    }
                }
                Item {
                    visible: !!page.card.amount
                    width: parent.width
                    height: amount.height
                    Text {
                        id: amount
                        text: page.card.amount ?? ""
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 12; features: { "tnum": 1 } }
                    }
                    Text {
                        anchors.right: parent.right
                        text: Tr.i18nc("percentage", "%1%", Math.floor(100 * (page.card.progress ?? 0)))
                        color: Theme.sub
                        font: amount.font
                    }
                }
            }

            Item {
                visible: !!page.card.hint
                width: parent.width
                height: hint.height
                Icon {
                    id: hintIcon
                    y: 1
                    width: 14
                    height: 14
                    color: Theme.sub
                    path: page.card.hintIcon ?? ""
                }
                Text {
                    id: hint
                    anchors { left: hintIcon.right; leftMargin: 8; right: parent.right }
                    wrapMode: Text.Wrap
                    text: page.card.hint ?? ""
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
            }

            Text {
                visible: page.data.stopped && !page.data.busy
                width: parent.width
                wrapMode: Text.Wrap
                text: Tr.i18n("Stopped. Nothing on your computer has changed.")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }

            Flow {
                visible: !!page.card.main || !!page.card.other
                width: parent.width
                spacing: 8
                ActionButton {
                    visible: !!page.card.main
                    primary: true
                    text: page.card.main?.text ?? ""
                    onClicked: page.card.main.run()
                }
                ActionButton {
                    visible: !!page.card.other
                    text: page.card.other?.text ?? ""
                    onClicked: page.card.other.run()
                }
            }
        }
    }

    Section {
        visible: page.data.previous && !page.data.pending && !page.data.started && !page.data.busy
        width: parent.width
        title: Tr.i18n("After the restore")
        Card {
            width: parent.width
            Item {
                width: parent.width
                height: Math.max(told.height, takeBack.height) + 12
                Text {
                    id: told
                    anchors { left: parent.left; right: takeBack.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.Wrap
                    text: memory.undone ? Tr.i18n("You took the last restore back. If that was not what you wanted, you can redo it.")
                        : page.restoredTo ? Tr.i18nc("%1 is when the backup was made", "You restored the computer to this state: %1. If that was not what you needed, you can go back.", page.restoredTo)
                        : Tr.i18n("You restored the computer to an earlier state. If that was not what you needed, you can go back.")
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 12 }
                }
                ActionButton {
                    id: takeBack
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: memory.undone ? Tr.i18n("Redo") : Tr.i18n("Undo")
                    onClicked: page.data.change("undo")
                }
            }
        }
    }

    Section {
        id: autoSection
        width: parent.width
        title: Tr.i18n("Settings")
        Card {
            width: parent.width
            SettingRow {
                text: Tr.i18n("Download updates automatically")
                detail: Tr.i18n("Only downloads and tells you. Installing is always up to you.")
                Toggle {
                    label: Tr.i18n("Download updates automatically")
                    checked: Config.autoDownload
                    onToggled: on => Config.autoDownload = on
                }
            }
        }
    }

    Section {
        id: backupSection
        width: parent.width
        title: Tr.i18n("If something goes wrong")
        LinkCard {
            width: parent.width
            icon: Icons.history
            chipColor: "#7c5ce0"
            text: Tr.i18n("Go back to an earlier state")
            readonly property var newest: page.data.backups.find(b => b.kind !== "post" && b.usable)
            detail: newest ? Tr.i18nc("%1 is like 'today, 14:05'", "Latest backup: %1", UpdateTexts.when(newest.time)) : ""
            onClicked: page.backupsRequested()
        }
    }
}
