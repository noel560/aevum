import QtQuick
import Quickshell
import ".."

// The own account (picture, password, automatic login) and the other accounts.
Page {
    id: page

    targets: ({ picture: ownSection, password: ownSection, autologin: ownSection, users: othersSection })

    property bool choosing: false     // a picture
    property bool changing: false     // the password
    property bool adding: false       // an account
    // Automatic login with the choice for the saved passwords: "on", "off" or "".
    property string autoForm
    property string walletMode: "ask" // "ask" once per startup, or "open" without a password
    property string problem           // what is wrong in the open form
    // The user name follows the full name until it is edited.
    property bool ownName: false

    onVisibleChanged: {
        choosing = changing = adding = false
        autoForm = ""
        clear()
        if (visible) {
            Account.begin()
            Account.load()
        }
    }
    Component.onCompleted: Account.load()

    function clear() {
        problem = ""
        ownName = false
        for (const field of [current, fresh, again, fullName, userName, secret, secretAgain, autoSecret])
            field.text = ""
    }

    function userNameOf(full) { return Apps.fold(full).replace(/[^a-z0-9]/g, "").replace(/^[0-9]+/, "").slice(0, 32) }

    function savePassword() {
        problem = !current.text || !fresh.text ? Tr.i18n("Fill in every field.")
            : fresh.text !== again.text ? Tr.i18n("The two new passwords differ.") : ""
        if (problem)
            return
        Account.changePassword(current.text, fresh.text)
        changing = false
        clear()
    }

    function addAccount() {
        const name = userName.text.trim()
        problem = !fullName.text.trim() || !name || !secret.text ? Tr.i18n("Fill in every field.")
            : !/^[a-z_][a-z0-9_-]{0,31}$/.test(name) ? Tr.i18n("The user name may hold small letters without accents, digits, - and _.")
            : name === "root" || name === Account.user || Account.others.some(o => o.user === name) ? Tr.i18n("This user name is taken.")
            : /[:,]/.test(fullName.text) ? Tr.i18n("The name cannot hold a colon or a comma.")
            : secret.text !== secretAgain.text ? Tr.i18n("The two new passwords differ.") : ""
        if (problem)
            return
        const full = fullName.text.trim(), password = secret.text, admin = kind.value === "admin"
        Confirm.ask({ title: Tr.i18n("Add the account of %1?", full),
            text: admin ? Tr.i18n("An administrator can change everything on this computer, including the other accounts.")
                        : Tr.i18n("You will be asked for an administrator password."),
            button: Tr.i18nc("button: add an account", "Add"),
            accept: () => {
                Account.create(name, full, password, admin)
                page.adding = false
                page.clear()
            } })
    }

    function askRemove(account) {
        const user = account.user
        Confirm.ask({ title: Tr.i18n("Remove the account of %1?", account.name),
            text: Tr.i18n("This person will not be able to sign in any more. You will be asked for an administrator password."),
            option: Tr.i18n("Delete their files too (cannot be undone)"),
            button: Tr.i18nc("button: remove an account", "Remove"), danger: true,
            accept: withFiles => Account.remove(user, withFiles) })
    }

    // With the wallet tool, turning automatic login on asks how the saved passwords should open
    // (session/kwallet.md); turning it off asks for the password to protect them again if they
    // were left open.
    function askAutologin(on) {
        clear()
        const known = ["none", "empty", "password"].includes(Account.wallet)
        if (on && known) {
            walletMode = Account.wallet === "empty" ? "open" : "ask"
            autoForm = "on"
        } else if (!on && Account.wallet === "empty") {
            autoForm = "off"
        } else {
            autoForm = ""
            confirmAutologin(on, "", "")
            return
        }
        autoSecret.focusInput()
    }

    function saveAutologin() {
        problem = autoSecret.text ? "" : Tr.i18n("Fill in every field.")
        if (problem)
            return
        confirmAutologin(autoForm === "on", autoForm === "on" ? walletMode : "ask", autoSecret.text)
    }

    function confirmAutologin(on, mode, secret) {
        Confirm.ask({ title: on ? Tr.i18n("Sign in automatically?") : Tr.i18n("Ask for the password at startup?"),
            text: on ? Tr.i18n("Whoever turns on the computer gets to your files without a password.")
                     : Tr.i18n("You will be asked for an administrator password."),
            button: Tr.i18nc("button of a confirmation", "Change"), danger: on,
            accept: () => {
                Account.setAutologin(on, mode, secret)
                page.autoForm = ""
                page.clear()
            } })
    }

    // Square copy of the chosen picture, small enough for AccountsService. Drawn off the page,
    // without taking room in it.
    property alias chosen: copy.source
    Item {
        width: 1
        height: 0
        Image {
            id: copy
            x: -600
            width: 256
            height: 256
            sourceSize.height: 512
            fillMode: Image.PreserveAspectCrop
            autoTransform: true
            asynchronous: true
            clip: true
            onStatusChanged: if (status === Image.Ready) Qt.callLater(save)
            function save() {
                const path = (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/aevum-face.png"
                copy.grabToImage(result => {
                    if (result.saveToFile(path))
                        Account.setPicture(path)
                    copy.source = ""
                }, Qt.size(256, 256))
            }
        }
    }

    Section {
        id: ownSection
        width: parent.width
        note: page.changing || page.autoForm ? page.problem : Account.failed || Account.done

        Column {
            width: parent.width
            spacing: 10

            Row {
                spacing: 14
                Face { size: 52 }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        text: Account.name
                        textFormat: Text.PlainText
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: 19; weight: Font.Bold }
                    }
                    Text {
                        text: Account.admin ? Tr.i18n("Administrator") : Tr.i18nc("kind of account", "Standard account")
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 12 }
                    }
                }
            }

            Card {
                width: parent.width

                SettingRow {
                    text: Tr.i18n("Profile picture")
                    TextButton {
                        outlined: true
                        enabled: !Account.busy
                        text: page.choosing ? Tr.i18nc("button of a confirmation", "Cancel") : Tr.i18nc("button: choose another", "Change…")
                        onClicked: page.choosing = !page.choosing
                    }
                }
                Loader {
                    active: page.choosing
                    visible: active
                    width: parent.width
                    sourceComponent: FileBrowser {
                        color: "transparent"
                        border.width: 0
                        onPicked: path => {
                            copy.source = urlOf(path)
                            page.choosing = false
                        }
                    }
                }

                SettingRow {
                    text: Tr.i18n("Password")
                    TextButton {
                        outlined: true
                        enabled: !Account.busy
                        text: page.changing ? Tr.i18nc("button of a confirmation", "Cancel") : Tr.i18nc("button: choose another", "Change…")
                        onClicked: {
                            page.changing = !page.changing
                            page.clear()
                            if (page.changing)
                                current.focusInput()
                        }
                    }
                }
                Column {
                    visible: page.changing
                    width: parent.width
                    spacing: 6
                    bottomPadding: 8

                    Field { id: current; width: parent.width; secret: true; placeholder: Tr.i18n("Current password"); onAccepted: page.savePassword() }
                    Field { id: fresh; width: parent.width; secret: true; placeholder: Tr.i18n("New password"); onAccepted: page.savePassword() }
                    Field { id: again; width: parent.width; secret: true; placeholder: Tr.i18n("New password again"); onAccepted: page.savePassword() }
                    TextButton { primary: true; text: Tr.i18nc("button", "Save"); onClicked: page.savePassword() }
                }

                SettingRow {
                    visible: Account.manageable
                    text: Tr.i18n("Automatic login")
                    detail: !Account.autologin ? Tr.i18n("No password at startup.")
                        : Account.wallet === "empty" ? Tr.i18n("Saved passwords open without a password.")
                        : Account.wallet === "password" ? Tr.i18n("Saved passwords ask for your password once.")
                        : Tr.i18n("No password at startup.")
                    Toggle {
                        label: Tr.i18n("Automatic login")
                        enabled: !Account.busy
                        checked: page.autoForm ? page.autoForm === "on" : Account.autologin
                        onToggled: on => page.autoForm ? (page.autoForm = "", page.clear()) : page.askAutologin(on)
                    }
                }
                Column {
                    visible: page.autoForm !== ""
                    width: parent.width
                    spacing: 8
                    bottomPadding: 8

                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: page.autoForm === "on"
                            ? Tr.i18n("Saved passwords: what some programs, for example Chrome or VS Code, remember for you. How should they open after an automatic login?")
                            : Tr.i18n("Your saved passwords open without a password now. With your password they will be protected again.")
                        color: Theme.sub
                        font { family: Theme.font; pixelSize: 12 }
                    }
                    Segmented {
                        visible: page.autoForm === "on"
                        options: [{ value: "ask", label: Tr.i18n("Ask once at startup") },
                                  { value: "open", label: Tr.i18n("Without a password") }]
                        value: page.walletMode
                        onPicked: picked => page.walletMode = picked
                    }
                    Text {
                        visible: page.autoForm === "on"
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: page.walletMode === "ask"
                            ? Tr.i18n("Recommended. After each startup, the first program that needs a saved password asks for your password once.")
                            : Tr.i18n("Not recommended. Your saved passwords will be stored on this computer without protection: anyone who gets to the computer or its disk, for example after a theft, can read them.")
                        color: page.walletMode === "ask" ? Theme.sub : "#d93a40"
                        font { family: Theme.font; pixelSize: 12; weight: page.walletMode === "ask" ? Font.Normal : Font.DemiBold }
                    }
                    Field {
                        id: autoSecret
                        width: parent.width
                        secret: true
                        placeholder: Tr.i18n("Current password")
                        onAccepted: page.saveAutologin()
                    }
                    TextButton {
                        primary: true
                        text: page.autoForm === "on" ? Tr.i18nc("button: switch something on", "Turn on")
                                                     : Tr.i18nc("button: switch something off", "Turn off")
                        onClicked: page.saveAutologin()
                    }
                }
            }
        }
    }

    Section {
        id: othersSection
        visible: Account.manageable
        width: parent.width
        title: Tr.i18n("Other users")
        note: page.adding ? page.problem : ""

        Card {
            width: parent.width

            Repeater {
                model: Account.others

                SettingRow {
                    id: other
                    required property var modelData
                    text: modelData.name
                    detail: modelData.admin ? Tr.i18n("Administrator") : Tr.i18nc("kind of account", "Standard account")
                    TextButton {
                        outlined: true
                        enabled: !Account.busy
                        text: Tr.i18nc("button: remove an account", "Remove")
                        onClicked: page.askRemove(other.modelData)
                    }
                }
            }

            SettingRow {
                text: Tr.i18n("New user")
                detail: Tr.i18n("For example for a family member.")
                TextButton {
                    outlined: true
                    enabled: !Account.busy
                    text: page.adding ? Tr.i18nc("button of a confirmation", "Cancel") : Tr.i18nc("button: add an account", "Add")
                    onClicked: {
                        page.adding = !page.adding
                        page.clear()
                        if (page.adding)
                            fullName.focusInput()
                    }
                }
            }
            Column {
                visible: page.adding
                width: parent.width
                spacing: 6
                bottomPadding: 8
                onVisibleChanged: if (visible) Qt.callLater(() => page.show(this))

                Field {
                    id: fullName
                    width: parent.width
                    placeholder: Tr.i18n("Name")
                    onTextChanged: if (!page.ownName) userName.text = page.userNameOf(text)
                }
                Field {
                    id: userName
                    width: parent.width
                    placeholder: Tr.i18n("User name")
                    onTextChanged: page.ownName = text !== "" && text !== page.userNameOf(fullName.text)
                }
                Field { id: secret; width: parent.width; secret: true; placeholder: Tr.i18n("Password") }
                Field { id: secretAgain; width: parent.width; secret: true; placeholder: Tr.i18n("Password again"); onAccepted: page.addAccount() }
                Segmented {
                    id: kind
                    options: [{ value: "standard", label: Tr.i18nc("kind of account", "Standard account") },
                              { value: "admin", label: Tr.i18n("Administrator") }]
                    value: "standard"
                    onPicked: picked => value = picked
                }
                TextButton { primary: true; text: Tr.i18nc("button: add an account", "Add"); onClicked: page.addAccount() }
            }
        }
    }
}
