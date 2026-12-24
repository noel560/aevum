import QtQuick
import ".."
import "../settings"
import "files.js" as Files
import "../settings/dialogkeys.js" as DialogKeys

// The question when a name is taken (design: "Névütközés"): the two side by side, the newer
// one marked, and three explained choices. Folders are merged instead of replaced; a file and a
// folder of the same name can only be kept both or skipped. Nothing is focused when it opens
// (dialogkeys.js): Enter only acts after an arrow or Tab.
Rectangle {
    id: root
    // On the desktop the window asks for the blur under it (Wallpaper.qml).
    readonly property alias box: sheet

    required property var win
    readonly property var ops: win.actions.ops
    readonly property var info: ops.question?.info ?? null
    property bool forAll: false

    visible: info !== null
    color: sheet.dimming
    radius: win.corner
    onInfoChanged: {
        forAll = false
        if (info)
            Qt.callLater(() => root.forceActiveFocus())
    }
    onVisibleChanged: if (!visible) win.focusView()
    Keys.onPressed: event => DialogKeys.handle(event, [first, both, skip, forAllSwitch, cancelButton], Window.activeFocusItem)

    function choose(choice) {
        root.ops.answer(choice, forAll)
    }
    function cancelAll() {
        const job = root.ops.question?.job
        if (job)
            root.ops.cancel(job)
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }
    Shortcut { sequences: ["Escape"]; enabled: root.visible; onActivated: root.cancelAll() }

    DialogSheet {
        id: sheet
        anchors.centerIn: parent
        width: Math.min(520, parent.width - 40)
        height: Math.min(column.height + 36, parent.height - 40)
        clip: true

        MouseArea { anchors.fill: parent }

        Column {
            id: column
            x: 20
            y: 18
            width: parent.width - 40
            spacing: 10

            Rectangle {
                width: 44
                height: 44
                radius: 14
                color: palette.highlight
                Icon {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    path: root.win.actions.copyIcon
                    color: palette.link
                }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: palette.windowText
                font { family: Theme.font; pixelSize: 15; weight: Font.Bold }
                text: {
                    if (!root.info)
                        return ""
                    const name = Files.nameOf(root.info.ask)
                    const place = root.win.folderLabel(Files.parentOf(root.info.ask))
                    return root.info.kind === "folders" ? Tr.i18n("There is already a folder named “%1” in “%2”", name, place)
                        : root.info.kind === "files" ? Tr.i18n("There is already a file named “%1” in “%2”", name, place)
                        : Tr.i18n("There is already an item named “%1” in “%2”", name, place)
                }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 12 }
                text: root.info?.kind === "folders" ? Tr.i18n("What should happen to them?") : Tr.i18n("Which one do you want to keep?")
            }

            Row {
                width: parent.width
                spacing: 10
                Version {
                    entry: root.info?.dst ?? null
                    path: root.info?.ask ?? ""
                    label: Tr.i18nc("the entry already in the folder, in a name conflict", "Already there")
                    newer: !!root.info && root.info.dst.m > root.info.src.m
                }
                Version {
                    entry: root.info?.src ?? null
                    path: root.info?.from ?? ""
                    label: Tr.i18nc("the entry being copied or moved, in a name conflict", "What you bring")
                    newer: !!root.info && root.info.src.m > root.info.dst.m
                }
            }

            Option {
                id: first
                visible: root.info?.kind !== "mixed"
                icon: Icons.rotateCcw
                title: root.info?.kind === "folders" ? Tr.i18nc("answer to a name conflict of folders", "Merge") : Tr.i18nc("answer to a name conflict", "Replace")
                text: root.info?.kind === "folders"
                    ? Tr.i18n("The contents go into the folder already there. For files of the same name you are asked again.")
                    : Tr.i18n("The new one takes its place; the one already there goes to the Trash.")
                onChosen: root.choose(root.info.kind === "folders" ? "merge" : "replace")
            }
            Option {
                id: both
                icon: root.win.actions.copyIcon
                title: Tr.i18nc("answer to a name conflict", "Keep both")
                text: Tr.i18n("The new one is named “%1”.", root.info?.both ?? "")
                onChosen: root.choose("both")
            }
            Option {
                id: skip
                icon: Icons.arrowRight
                title: Tr.i18nc("answer to a name conflict", "Skip")
                text: root.info?.src?.d ? Tr.i18n("This folder is not brought over.") : Tr.i18n("This file is not brought over.")
                onChosen: root.choose("skip")
            }

            Item {
                visible: (root.info?.left ?? 0) > 0
                width: parent.width
                height: 30
                Text {
                    anchors { left: parent.left; right: forAllSwitch.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.Wrap
                    text: Tr.i18np("Do the same for the other conflict", "Do the same for the other %1 conflicts", root.info?.left ?? 0)
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: 12 }
                }
                Toggle {
                    id: forAllSwitch
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    label: Tr.i18n("Do the same for the other conflicts")
                    checked: root.forAll
                    onToggled: on => root.forAll = on
                }
            }

            Row {
                anchors.right: parent.right
                topPadding: 4
                TextButton {
                    id: cancelButton
                    outlined: true
                    text: Tr.i18n("Cancel everything")
                    activeFocusOnTab: true
                    border { width: activeFocus ? 2 : 1; color: activeFocus ? Theme.accent : palette.shadow }
                    Keys.onReturnPressed: root.cancelAll()
                    Keys.onEnterPressed: root.cancelAll()
                    Keys.onSpacePressed: root.cancelAll()
                    onClicked: root.cancelAll()
                }
            }
        }
    }

    component Version: Rectangle {
        id: version
        property var entry
        property string path
        property string label
        property bool newer
        width: (column.width - 10) / 2
        height: 84
        radius: 14
        color: palette.light
        border.width: 1
        border.color: palette.shadow

        FileIcon {
            id: picture
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            size: 52
            entry: version.entry ? Object.assign({ p: version.path }, version.entry) : { d: false, i: "", g: "", t: "", s: 0, p: "" }
        }
        Column {
            anchors { left: picture.right; leftMargin: 12; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            spacing: 3
            Row {
                spacing: 6
                Text {
                    text: version.label
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
                }
                Rectangle {
                    visible: version.newer
                    anchors.verticalCenter: parent.verticalCenter
                    width: newerText.implicitWidth + 12
                    height: 18
                    radius: 9
                    color: Qt.alpha("#22a06b", .18)
                    Text {
                        id: newerText
                        anchors.centerIn: parent
                        text: Tr.i18nc("tag of the newer one in a name conflict", "Newer")
                        color: "#22a06b"
                        font { family: Theme.font; pixelSize: 10; weight: Font.Bold }
                    }
                }
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
                text: !version.entry ? "" : version.entry.d
                    ? (version.entry.c >= 0 ? Tr.i18np("%1 item", "%1 items", version.entry.c) : Tr.i18n("Folder"))
                    : root.win.sizeText(version.entry.s)
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 11 }
                text: version.entry ? root.win.whenText(version.entry) : ""
            }
        }
    }

    component Option: Rectangle {
        id: option
        property string icon
        property string title
        property string text
        signal chosen()
        width: column.width
        height: visible ? optionText.implicitHeight + 22 : 0
        radius: 14
        color: palette.light
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? Theme.accent : palette.shadow
        activeFocusOnTab: true
        Keys.onReturnPressed: chosen()
        Keys.onEnterPressed: chosen()
        Keys.onSpacePressed: chosen()
        Accessible.role: Accessible.Button
        Accessible.name: title
        Accessible.description: text

        Rectangle {
            anchors.fill: parent
            radius: option.radius
            color: optionMouse.pressed ? palette.dark : optionMouse.containsMouse || option.activeFocus ? palette.mid : "transparent"
        }
        Icon {
            id: optionIcon
            x: 14
            y: 13
            width: 18
            height: 18
            path: option.icon
            color: palette.link
        }
        Column {
            id: optionText
            anchors { left: optionIcon.right; leftMargin: 12; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 2
            Text {
                text: option.title
                color: palette.windowText
                font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                text: option.text
                textFormat: Text.PlainText
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 11 }
            }
        }
        MouseArea {
            id: optionMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: option.chosen()
        }
    }
}
