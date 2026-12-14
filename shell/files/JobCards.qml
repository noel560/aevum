import QtQuick
import ".."

// .job in the design: copying and moving that take a while, at the bottom right, with what
// is done of it and a button to stop it. Stopping removes only the half-copied entry; what
// is already over stays.
Column {
    id: root

    required property var win
    readonly property var jobs: win.actions.ops.jobs.filter(j => j.shown && ["copy", "move", "delete", "restore", "trash", "zip", "unpack"].indexOf(j.kind) !== -1)

    anchors { right: parent.right; bottom: parent.bottom; rightMargin: 12; bottomMargin: 60 }
    width: 300
    spacing: 8

    Repeater {
        model: root.jobs

        Rectangle {
            id: card
            required property var modelData
            readonly property var job: modelData
            readonly property real part: job.total > 0 ? Math.min(1, job.bytes / job.total) : 0

            width: root.width
            height: body.implicitHeight + 24
            radius: 20
            color: root.win.floatColor
            border.width: 1
            border.color: Theme.line

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            Column {
                id: body
                x: 14
                y: 12
                width: parent.width - 28
                spacing: 6

                Item {
                    width: parent.width
                    height: 34
                    Column {
                        anchors { left: parent.left; right: stop.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: ({
                                copy: Tr.i18np("Copying %1 item", "Copying %1 items", card.job.items),
                                move: Tr.i18np("Moving %1 item", "Moving %1 items", card.job.items),
                                trash: Tr.i18n("Moving to the Trash"),
                                zip: Tr.i18np("Compressing %1 item", "Compressing %1 items", card.job.items),
                                unpack: Tr.i18n("Unpacking “%1”", card.job.subject),
                                restore: Tr.i18n("Restoring"),
                                delete: Tr.i18n("Deleting")
                            })[card.job.kind] ?? ""
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: 13; weight: Font.DemiBold }
                        }
                        Text {
                            visible: card.job.dest !== ""
                            width: parent.width
                            elide: Text.ElideMiddle
                            text: Tr.i18nc("where files are copied or moved", "to “%1”", root.win.folderLabel(card.job.dest))
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: 11 }
                        }
                    }
                    Rectangle {
                        id: stop
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        width: 28
                        height: 28
                        radius: 14
                        color: stopMouse.containsMouse ? Theme.hover : Theme.fill
                        visible: ["copy", "move", "zip", "unpack"].indexOf(card.job.kind) !== -1
                        Icon {
                            anchors.centerIn: parent
                            width: 13
                            height: 13
                            path: "M6 6l12 12M18 6L6 18"
                            color: Theme.txt
                        }
                        MouseArea {
                            id: stopMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            Accessible.role: Accessible.Button
                            Accessible.name: Tr.i18n("Stop")
                            onClicked: root.win.actions.ops.cancel(card.job)
                        }
                    }
                }
                Rectangle {
                    visible: card.job.total > 0
                    width: parent.width
                    height: 6
                    radius: 3
                    color: Theme.line
                    Rectangle {
                        width: parent.width * card.part
                        height: parent.height
                        radius: 3
                        color: Theme.accent
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                }
                Text {
                    visible: card.job.total > 0
                    width: parent.width
                    text: Tr.i18nc("progress of copying: done of all", "%1 of %2", root.win.sizeText(card.job.bytes), root.win.sizeText(card.job.total))
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
                }
                Text {
                    visible: card.job.current !== ""
                    width: parent.width
                    elide: Text.ElideMiddle
                    text: card.job.current
                    textFormat: Text.PlainText
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 11 }
                }
            }
        }
    }
}
