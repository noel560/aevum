import QtQuick
import Quickshell
import Quickshell.Wayland

// Dokk (.dock a tervben): minden nyitott ablaknak egy ikon. Kattintásra előtérbe hozza,
// az aktívat lekicsinyíti. Rögzített appok és nagyítás a 3. szakaszban.
PanelWindow {
    id: root

    anchors { left: true; right: true; bottom: true }
    // Teljes szélességű és magasabb a dokknál, hogy a buborékfelirat is elférjen.
    implicitHeight: Theme.dockBottom + Theme.dockHeight + 46
    exclusiveZone: Theme.dockBottom + Theme.dockHeight + 4
    visible: icons.count > 0
    color: "transparent"
    WlrLayershell.namespace: "aevum-dock"
    WlrLayershell.layer: WlrLayer.Top

    // Csak maga a dokk fogja a kattintást.
    mask: Region { item: dock }

    Rectangle {
        id: dock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.dockBottom
        width: row.width + Theme.dockPad * 2
        height: Theme.dockHeight
        radius: 26
        color: Theme.glass
        border.width: 1
        border.color: Qt.alpha(Theme.rim, Theme.dark ? .35 : .7)

        Row {
            id: row
            x: Theme.dockPad
            y: Theme.dockPad
            spacing: 8

            Repeater {
                id: icons
                model: Windows.model

                Item {
                    id: task
                    required property int index
                    required property var model
                    readonly property bool active: model.IsActive === true

                    width: Theme.dockIcon
                    height: Theme.dockIcon

                    Image {
                        anchors.fill: parent
                        source: Windows.iconSource(task.model.AppId)
                        sourceSize: Qt.size(width * 2, height * 2)
                        smooth: true
                        mipmap: true
                        opacity: task.model.IsMinimized === true ? .6 : 1
                        scale: mouse.pressed ? .92 : 1
                        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutBack } }
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }

                    // Jelzőpont, az aktív ablaknál megnyúlik.
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 3
                        width: task.active ? 14 : 4
                        height: 4
                        radius: 2
                        color: Theme.txt
                        opacity: task.active ? 1 : .55
                        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }

                    // Buborékfelirat az ablak címével.
                    Rectangle {
                        visible: mouse.containsMouse
                        // A képernyő szélén belül marad.
                        x: (parent.width - width) / 2
                        y: -height - 14
                        width: tip.width + 22
                        height: tip.height + 10
                        radius: height / 2
                        color: Qt.alpha(Theme.glass, .92)
                        border.width: 1
                        border.color: Theme.line

                        Text {
                            id: tip
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 320)
                            elide: Text.ElideRight
                            text: task.model.display ?? ""
                            textFormat: Text.PlainText
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: 12; weight: Font.Medium }
                        }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Windows.toggle(task.index)
                    }
                }
            }
        }
    }
}
