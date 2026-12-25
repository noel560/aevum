pragma Singleton
import QtCore
import QtQuick
import org.kde.ki18n

// What the lock screen knows, once for all screens. kscreenlocker shows LockScreen.qml on every
// screen, all in one engine and with one authenticator. A screen that comes back (a monitor waking up)
// gets a new one, which is told nothing of what happened before: when each kept its own state, the new one
// waited for a prompt PAM had long made, and the password typed there never went out.
Item {
    id: root

    property string text             // in the password field; typing works on every screen
    property string message
    // Password submitted while PAM was not asking for one (failure delay, worker restarting).
    // It goes out at the next prompt. Never wait on inPasswordDelayChanged: kscreenlocker's
    // Authenticators object declares it but never emits it (checked in 6.8), and a password
    // kept for it stayed forever, leaving the field read-only.
    property string pending
    property bool asked: false       // PAM is waiting for an answer
    property int waited: 0           // seconds the pending password has waited
    property int failures: 0
    property bool noPassword: false  // can be unlocked without a password
    signal refused()

    // ── Which screen has the controls ───────────────────────────────────────────────────
    // The LockScreen of every screen.
    property var views: []
    // The order of the screens for every set of them, the primary one first; written by the shell
    // (shell/Screens.qml), which goes on running behind the lock screen.
    property var orders: []
    // Always one that is there, whatever the file says: without a field nobody gets in.
    readonly property string mainScreen: {
        const names = views.map(v => v.screenName)
        const order = orders.find(o => o.length === names.length && o.every(n => names.includes(n))) ?? orders[0] ?? []
        return order.find(n => names.includes(n)) ?? names[0] ?? ""
    }
    function add(view) { views = views.concat([view]) }
    function remove(view) { views = views.filter(v => v !== view) }

    Settings {
        id: screenStore
        location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/aevum/screens.conf"
    }
    function readOrders() {
        screenStore.sync()
        const found = String(screenStore.value("order", "")).split(";").filter(o => o).map(o => o.split(" "))
        if (JSON.stringify(found) !== JSON.stringify(orders))
            orders = found
    }

    // ── The password ────────────────────────────────────────────────────────────────────
    function submit() {
        if (noPassword) {
            Qt.quit()
        } else if (!text) {
            message = tr.i18n("Enter your password.")
            refused()
        } else if (!pending) {
            message = ""
            pending = text
            waited = 0
            send()
        }
    }

    // Answers PAM if it is asking; otherwise makes sure an attempt is running, so it will ask.
    function send() {
        if (!pending)
            return
        if (!asked) {
            authenticator.startAuthenticating()
            return
        }
        const answer = pending
        asked = false
        pending = ""
        // Emptied once sent: what is typed during the check is a new attempt, not an addition.
        text = ""
        authenticator.respond(answer)
    }

    // A prompt with an empty text is not counted: the authenticator also announces its
    // (empty) prompts when it is set up, before PAM has asked anything. The answer waits for
    // the event loop: the prompt is announced before kscreenlocker stores the question, and
    // an answer given right away is dropped ("no pending prompt was found").
    function prompted(question) {
        if (!question)
            return
        asked = true
        Qt.callLater(send)
    }

    // Emptying the field (Esc) cancels a password still waiting to go out.
    onTextChanged: if (!text) pending = ""
    Component.onCompleted: {
        readOrders()
        authenticator.startAuthenticating()
    }

    KI18nContext { id: tr; translationDomain: "aevum" }

    Connections {
        target: authenticator
        function onSucceeded() {
            root.pending = ""
            root.asked = false
            authenticator.stopAuthenticating()
            if (authenticator.hadPrompt)
                Qt.quit()
            else
                root.noPassword = true
        }
        function onFailed(kind) {
            if (kind !== 0)  // fingerprint, card: not the typed password
                return
            root.asked = false
            root.failures++
            // Arch's default (pam_faillock): 10 minutes after 3 failures.
            root.message = root.failures < 3 ? tr.i18n("Wrong password.")
                : tr.i18n("Wrong password. After many failed attempts even the right one is refused for 10 minutes.")
            root.refused()
            // The field was emptied when the password went out: anything in it now (even a
            // waiting password) was typed during the check and is the next attempt.
            authenticator.startAuthenticating()
        }
        function onPromptForSecretChanged() { root.prompted(authenticator.promptForSecret) }
        function onPromptChanged() { root.prompted(authenticator.prompt) }
        function onErrorMessageChanged() {
            if (authenticator.errorMessage)
                root.message = authenticator.errorMessage
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.readOrders()
            if (authenticator.unlocked)
                return
            authenticator.startAuthenticating()
            if (!root.pending)
                return
            root.send()
            // Safety net: if PAM does not ask within a while (after the failure delay),
            // give the field back rather than keep it read-only.
            if (!authenticator.inPasswordDelay && ++root.waited >= 15) {
                root.pending = ""
                root.message = tr.i18n("The password could not be checked. Try again.")
            }
        }
    }
}
