pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The accounts of the computer. Reading needs no rights. The own picture goes through
// AccountsService, the own password through passwd; the rest through tools/accounts with
// pkexec, which asks for an administrator's password. The wallet of the programs' saved
// passwords (KWallet) follows the login password through tools/wallet (session/kwallet.md).
Singleton {
    id: root

    property string user: Quickshell.env("USER") || ""
    property string name: user          // the full name, the user name without one
    property bool admin: false
    property string picture             // file path, empty without one
    property bool autologin: false
    // The wallet of saved passwords (aevum-wallet status): "none", "empty" (opens without a
    // password), "password" or "unknown"; "" without the tool.
    property string wallet
    property var others: []             // { user, name, admin }
    // The helper is installed (session/install-dev.sh).
    property bool manageable: false
    property bool loaded: false
    // "": nothing to tell.
    property string failed
    property string done
    readonly property bool busy: helper.running || password.running || portrait.running || walletTool.running
    readonly property string walletPath: "/usr/local/lib/aevum/aevum-wallet"

    // Changes with the picture, so it is read again although its path stays.
    property int revision: 0
    readonly property string pictureSource: picture ? "file://" + picture + "?" + revision : ""

    function load() { loader.running = true }

    // path: a small square picture; AccountsService takes at most 1 MB.
    function setPicture(path) {
        begin()
        portrait.command = ["sh", "-c",
            'p=$(busctl --system --json=short call org.freedesktop.Accounts /org/freedesktop/Accounts '
            + 'org.freedesktop.Accounts FindUserById x "$(id -u)" | grep -o "/org/freedesktop/Accounts/User[0-9]*") && '
            + 'busctl --system call org.freedesktop.Accounts "$p" org.freedesktop.Accounts.User SetIconFile s "$1"',
            "sh", path]
        portrait.running = true
    }

    function changePassword(current, fresh) {
        begin()
        password.secrets = [current, fresh]
        password.input = current + "\n" + fresh + "\n" + fresh + "\n"
        password.stdinEnabled = true
        password.running = true
    }

    function create(userName, fullName, secret, isAdmin) {
        manage(["create", userName, isAdmin ? "admin" : "standard"], fullName + "\n" + secret + "\n")
    }
    function remove(userName, withFiles) { manage(["delete", userName, withFiles ? "remove" : "keep"], "") }
    // mode: how the wallet opens after a login: "ask" with the login password (asked once per
    // session after an automatic login), "open" without one; "" leaves the wallet alone.
    // secret: the login password, checked before the administrator is asked.
    function setAutologin(on, mode, secret) {
        begin()
        const switchLogin = () => manage(["autologin", on ? user : "off"], "", ok => {
            if (!ok || !mode)
                return
            runWallet([mode === "open" ? "unprotect" : "protect"], secret + "\n", code => {
                if (code === 3)
                    root.failed = Tr.i18n("The saved passwords of programs are protected with another password, so they were left as they were.")
                else if (code !== 0)
                    root.failed = Tr.i18n("The saved passwords of programs could not be set up.")
                root.load()
            })
        })
        if (!mode)
            return switchLogin()
        runWallet(["check"], secret + "\n", code => {
            if (code === 0)
                switchLogin()
            else
                root.failed = code === 2 ? Tr.i18n("The password is not right.") : Tr.i18n("The change did not go through.")
        })
    }

    function runWallet(args, input, after) {
        walletTool.command = [walletPath].concat(args)
        walletTool.input = input
        walletTool.after = after
        walletTool.stdinEnabled = true
        walletTool.running = true
    }

    function begin() { failed = ""; done = "" }
    // after(succeeded), if given, runs when the helper is done.
    function manage(args, input, after) {
        if (helper.running)
            return
        begin()
        helper.command = ["pkexec", "/usr/local/lib/aevum/aevum-accounts"].concat(args)
        helper.input = input
        helper.after = after ?? null
        helper.stdinEnabled = true
        helper.running = true
    }

    Process {
        id: helper
        property string input
        property var after: null
        onStarted: {
            write(input)
            input = ""
            stdinEnabled = false
        }
        onExited: code => {
            if (code !== 0)
                root.failed = Tr.i18n("The change did not go through.")
            const next = after
            after = null
            root.load()
            next?.(code === 0)
        }
    }
    Process {
        id: walletTool
        property string input
        property var after: null
        onStarted: {
            write(input)
            input = ""
            stdinEnabled = false
        }
        onExited: code => {
            const next = after
            after = null
            next?.(code)
        }
    }
    Process {
        id: password
        property string input
        property var secrets: []        // the current and the new password, for the wallet
        command: ["passwd"]
        onStarted: {
            write(input)
            input = ""
            stdinEnabled = false
        }
        onExited: code => {
            const [current, fresh] = secrets
            secrets = []
            if (code !== 0) {
                root.failed = Tr.i18n("The password was not changed. Check the current one; a very simple new one may be refused.")
                return
            }
            // kwallet-pam opens the wallet with the login password: it must follow.
            if (root.wallet !== "password") {
                root.done = Tr.i18n("The password was changed.")
                return
            }
            root.runWallet(["change"], current + "\n" + fresh + "\n", walletCode => {
                root.done = walletCode === 0 ? Tr.i18n("The password was changed.")
                    : Tr.i18n("The password was changed. The saved passwords of programs still open with the earlier one.")
            })
        }
    }
    Process {
        id: portrait
        onExited: code => {
            if (code !== 0)
                root.failed = Tr.i18n("The picture was not changed.")
            root.revision++
            root.load()
        }
    }

    Process {
        id: loader
        command: ["sh", "-c",
            'me=$(id -un); echo "user $me"; '
            // Name of the field, then the value: the full name may hold spaces.
            + 'getent passwd | awk -F: -v me="$me" \'$3 >= 1000 && $3 < 60000 { split($5, g, ","); '
            + 'print ($1 == me ? "me" : "other") " " $1 " " g[1] }\' | while read -r kind u full; do '
            + 'a=0; id -nG "$u" | tr " " "\\n" | grep -qx wheel && a=1; echo "$kind $u $a $full"; done; '
            + '[ -x /usr/local/lib/aevum/aevum-accounts ] && echo manageable; '
            + 'w=/usr/local/lib/aevum/aevum-wallet; [ -x $w ] && echo "wallet $($w status)"; '
            + 'echo "autologin $(sed -n "s/^User=//p" /etc/sddm.conf.d/50-aevum-autologin.conf 2>/dev/null)"; '
            + 'p=$(busctl --system --json=short call org.freedesktop.Accounts /org/freedesktop/Accounts '
            + 'org.freedesktop.Accounts FindUserById x "$(id -u)" 2>/dev/null | grep -o "/org/freedesktop/Accounts/User[0-9]*"); '
            + 'i=$([ -n "$p" ] && busctl --system --json=short get-property org.freedesktop.Accounts "$p" '
            + 'org.freedesktop.Accounts.User IconFile 2>/dev/null | sed -n \'s/.*"data":"\\(.*\\)".*/\\1/p\'); '
            + '[ -f "$i" ] && echo "picture $i"']
        stdout: StdioCollector {
            onStreamFinished: {
                const others = []
                let manageable = false, autologin = "", picture = "", wallet = ""
                for (const line of text.split("\n")) {
                    const words = line.split(" ")
                    const rest = words.slice(1).join(" ")
                    if (words[0] === "user")
                        root.user = rest
                    else if (words[0] === "me" || words[0] === "other") {
                        const account = { user: words[1], admin: words[2] === "1",
                                          name: words.slice(3).join(" ").trim() || words[1] }
                        if (words[0] === "me") {
                            root.name = account.name
                            root.admin = account.admin
                        } else {
                            others.push(account)
                        }
                    } else if (words[0] === "manageable")
                        manageable = true
                    else if (words[0] === "autologin")
                        autologin = rest
                    else if (words[0] === "picture")
                        picture = rest
                    else if (words[0] === "wallet")
                        wallet = rest
                }
                root.others = others
                root.manageable = manageable
                root.autologin = autologin === root.user
                root.picture = picture
                root.wallet = wallet
                root.loaded = true
            }
        }
    }
}
