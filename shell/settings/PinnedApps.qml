import QtQuick
import ".."

// The apps pinned to the dock (Config.launchers): order, removing, and adding from the apps of
// the launcher.
Card {
    id: root
    property bool adding: false
    // The list of apps has just opened below.
    signal expanded(var item)

    // Once the layout has grown; scrolling right at the click would use the old height.
    onHeightChanged: if (adding) Qt.callLater(() => root.expanded(root))

    // Launcher URLs ("applications:firefox.desktop") of libtaskmanager.
    readonly property var launchers: Array.from(Config.launchers)
    function idOf(url) { return String(url).replace(/^applications:/, "").replace(/\.desktop$/, "") }

    readonly property var choices: {
        const pinned = launchers.map(idOf)
        return Apps.search(search.text).filter(e => pinned.indexOf(e.id) === -1)
    }

    function move(from, to) {
        const list = launchers.slice()
        list.splice(to, 0, list.splice(from, 1)[0])
        Config.launchers = list
    }
    function remove(at) { Config.launchers = launchers.filter((url, i) => i !== at) }
    function add(id) { Config.launchers = launchers.concat("applications:" + id + ".desktop") }

    Text {
        visible: !root.launchers.length
        width: parent.width
        height: 40
        verticalAlignment: Text.AlignVCenter
        text: Tr.i18n("No pinned applications.")
        color: Theme.sub
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }

    Repeater {
        model: root.launchers

        Item {
            id: row
            required property string modelData
            required property int index
            readonly property string appId: root.idOf(modelData)
            readonly property string name: Apps.appName(appId)

            width: parent.width
            height: 40

            Image {
                id: icon
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 26
                source: Apps.iconSource(row.appId)
                sourceSize: Qt.size(52, 52)
                mipmap: true
            }
            Text {
                anchors { left: icon.right; leftMargin: 10; right: buttons.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: row.name
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }
            Row {
                id: buttons
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 2

                SmallButton {
                    path: "M6 14.5l6-6 6 6"
                    label: Tr.i18n("Move %1 left on the dock", row.name)
                    enabled: row.index > 0
                    onClicked: root.move(row.index, row.index - 1)
                }
                SmallButton {
                    path: "M6 9.5l6 6 6-6"
                    label: Tr.i18n("Move %1 right on the dock", row.name)
                    enabled: row.index < root.launchers.length - 1
                    onClicked: root.move(row.index, row.index + 1)
                }
                SmallButton {
                    path: "M6 6l12 12M18 6L6 18"
                    label: Tr.i18n("Remove %1 from the dock", row.name)
                    onClicked: root.remove(row.index)
                }
            }
        }
    }

    Item {
        width: parent.width
        height: 44

        TextButton {
            anchors.verticalCenter: parent.verticalCenter
            text: root.adding ? Tr.i18nc("button: finished adding applications", "Done") : Tr.i18n("Add application…")
            onClicked: {
                root.adding = !root.adding
                search.text = ""
                if (root.adding)
                    search.focusInput()
            }
        }
    }

    SearchField {
        id: search
        visible: root.adding
        width: parent.width
    }

    ListView {
        id: list
        visible: root.adding
        width: parent.width
        height: 216
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.choices

        delegate: Rectangle {
            id: choice
            required property var modelData
            width: list.width
            height: 36
            radius: 10
            color: mouse.containsMouse ? Theme.hover : "transparent"
            border.width: activeFocus ? 2 : 0
            border.color: Theme.accent
            activeFocusOnTab: true
            Keys.onReturnPressed: root.add(modelData.id)
            Keys.onSpacePressed: root.add(modelData.id)

            Image {
                id: appIcon
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 24
                height: 24
                source: Apps.iconSource(choice.modelData.id)
                sourceSize: Qt.size(48, 48)
                mipmap: true
            }
            Text {
                anchors { left: appIcon.right; leftMargin: 10; right: plus.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: Apps.nameOf(choice.modelData)
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: Theme.fontSize }
            }
            Icon {
                id: plus
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                color: Theme.sub
                path: "M12 5v14M5 12h14"
            }
            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; onClicked: root.add(choice.modelData.id) }
        }

        Text {
            visible: list.count === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            text: Tr.i18n("No such application.")
            color: Theme.sub
            font { family: Theme.font; pixelSize: Theme.fontSize }
        }
    }
}
