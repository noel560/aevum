import QtQuick
import ".."

// Language and keyboard. The logic is in LocaleSettings.qml.
Page {
    id: page
    targets: ({ language: languageSection, layouts: layoutSection })

    readonly property bool languageAvailable: locale.canWriteSystem && locale.languages.length > 1
    property bool adding: false
    property bool confirmRestart: false

    LocaleSettings { id: locale }

    // Brings the list of layouts into view, once the column has grown.
    onAddingChanged: if (adding) scroll.restart()
    Timer { id: scroll; interval: 50; onTriggered: page.show(picker) }

    function move(index, by) {
        const list = locale.layouts.slice()
        list.splice(index + by, 0, list.splice(index, 1)[0])
        locale.setLayouts(list)
    }

    readonly property var matches: {
        if (!adding)
            return []
        const q = Apps.fold(filter.text).trim()
        return locale.available.filter(l => locale.layouts.indexOf(l.id) < 0
            && (!q || Apps.fold(Tr.xkb(l.name) + " " + l.name + " " + l.code).includes(q)))
    }

    Section {
        id: languageSection
        visible: page.languageAvailable
        width: parent.width
        title: Tr.i18nc("setting: language of the system", "Language")
        note: Tr.i18n("The language of the whole system, for every user and on the login screen.")
            + (locale.admin ? "" : "\n" + Tr.i18n("An administrator password is required."))

        Column {
            width: parent.width
            spacing: 10

            Segmented {
                options: locale.languages.map(l => ({ value: l.id, label: l.label }))
                value: locale.language
                enabled: !locale.busy
                onPicked: id => { page.confirmRestart = false; locale.setLanguage(id) }
            }

            Text {
                visible: locale.failed === "language"
                width: parent.width
                wrapMode: Text.WordWrap
                text: Tr.i18n("The language was not changed.")
                color: "#d9363e"
                font { family: Theme.font; pixelSize: 12 }
            }

            Card {
                visible: locale.restartNeeded
                width: parent.width

                Item {
                    width: parent.width
                    height: Math.max(42, restartText.implicitHeight + 12)

                    Text {
                        id: restartText
                        anchors { left: parent.left; right: restartButtons.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        wrapMode: Text.WordWrap
                        text: page.confirmRestart ? Tr.i18n("Open applications will be closed.")
                                                  : Tr.i18n("Restart the computer to use the new language.")
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                    }
                    Row {
                        id: restartButtons
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        spacing: 8

                        TextButton {
                            visible: page.confirmRestart
                            text: Tr.i18n("Cancel")
                            onClicked: page.confirmRestart = false
                        }
                        TextButton {
                            primary: true
                            text: page.confirmRestart ? Tr.i18n("Restart now") : SessionActions.reboot.label
                            onClicked: page.confirmRestart ? SessionActions.reboot.action()
                                                           : page.confirmRestart = true
                        }
                    }
                }
            }
        }
    }

    Section {
        id: layoutSection
        width: parent.width
        title: Tr.i18n("Keyboard layouts")
        note: Tr.i18n("The first one is the default. The lock screen uses these too.")
            + (locale.layouts.length > 1 ? "\n" + Tr.i18n("Switch between them with %1 or on the top bar.", "Meta+Alt+K") : "")

        Column {
            width: parent.width
            spacing: 10

            Card {
                width: parent.width

                Repeater {
                    model: locale.layouts

                    Item {
                        id: row
                        required property string modelData
                        required property int index
                        width: parent.width
                        height: 40

                        Text {
                            anchors { left: parent.left; right: buttons.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            elide: Text.ElideRight
                            text: locale.nameOf(row.modelData)
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: Theme.fontSize; weight: row.index === 0 ? Font.DemiBold : Font.Normal }
                        }
                        Row {
                            id: buttons
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 2

                            SmallButton {
                                enabled: row.index > 0
                                label: Tr.i18n("Move up")
                                path: "M6 14.5l6-6 6 6"
                                onClicked: page.move(row.index, -1)
                            }
                            SmallButton {
                                enabled: row.index < locale.layouts.length - 1
                                label: Tr.i18n("Move down")
                                path: "M6 9.5l6 6 6-6"
                                onClicked: page.move(row.index, 1)
                            }
                            SmallButton {
                                enabled: locale.layouts.length > 1
                                label: Tr.i18n("Remove")
                                path: "M6 6l12 12M18 6L6 18"
                                onClicked: locale.setLayouts(locale.layouts.filter(l => l !== row.modelData))
                            }
                        }
                    }
                }
            }

            TextButton {
                visible: !page.adding && locale.layouts.length < 4
                text: Tr.i18n("Add a layout…")
                onClicked: {
                    page.adding = true
                    filter.focusInput()
                }
            }
            Text {
                visible: locale.layouts.length >= 4
                text: Tr.i18n("No more than four layouts can be used.")
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }

            Column {
                id: picker
                visible: page.adding && locale.layouts.length < 4
                width: parent.width
                spacing: 8

                Row {
                    width: parent.width
                    spacing: 8

                    SearchField {
                        id: filter
                        width: parent.width - cancel.width - parent.spacing
                    }
                    TextButton {
                        id: cancel
                        anchors.verticalCenter: parent.verticalCenter
                        text: Tr.i18n("Cancel")
                        onClicked: { page.adding = false; filter.text = "" }
                    }
                }
                Card {
                    width: parent.width

                    ListView {
                        id: choices
                        width: parent.width
                        height: 216
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: page.matches

                        delegate: Rectangle {
                            id: entry
                            required property var modelData
                            function choose() {
                                locale.setLayouts(locale.layouts.concat([modelData.id]))
                                page.adding = false
                                filter.text = ""
                            }
                            width: choices.width
                            height: 36
                            radius: 10
                            color: mouse.containsMouse || activeFocus ? Theme.hover : "transparent"
                            activeFocusOnTab: true
                            Keys.onReturnPressed: choose()
                            Keys.onSpacePressed: choose()

                            Text {
                                anchors { left: parent.left; leftMargin: 6; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                elide: Text.ElideRight
                                text: Tr.xkb(entry.modelData.name)
                                color: Theme.txt
                                font { family: Theme.font; pixelSize: Theme.fontSize }
                            }
                            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: entry.choose() }
                        }
                    }
                }
            }

            // The login screen has the layouts of the system.
            Card {
                visible: locale.canWriteSystem && locale.systemDiffers && !locale.busy
                width: parent.width

                Item {
                    width: parent.width
                    height: Math.max(42, loginText.implicitHeight + 12)

                    Text {
                        id: loginText
                        anchors { left: parent.left; right: copy.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        wrapMode: Text.WordWrap
                        text: locale.admin ? Tr.i18n("The login screen uses different layouts.")
                            : Tr.i18n("The login screen uses different layouts. Changing them needs an administrator password.")
                        color: Theme.txt
                        font { family: Theme.font; pixelSize: Theme.fontSize }
                    }
                    TextButton {
                        id: copy
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        primary: true
                        text: Tr.i18n("Use these there too")
                        onClicked: locale.copyToLogin()
                    }
                }
            }
        }
    }
}
