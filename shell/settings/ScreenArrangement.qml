import QtQuick
import ".."

// The screens as they stand next to each other; dragging one moves it, a click picks it.
Card {
    id: root
    property var displays
    property string picked
    signal pick(string name)

    Item {
        id: canvas
        width: parent.width
        height: 230
        clip: true

        readonly property var shown: root.displays.outputs.filter(o => !o.mirror)
        readonly property real across: Math.max(1, ...shown.map(o => o.x + root.displays.size(o).width))
        readonly property real down: Math.max(1, ...shown.map(o => o.y + root.displays.size(o).height))
        // Room is left around them to drag into.
        readonly property real k: Math.min(width / across * .7, height / down * .65)
        readonly property real originX: (width - across * k) / 2
        readonly property real originY: (height - down * k) / 2

        Repeater {
            model: canvas.shown

            Item {
                id: screen
                required property var modelData
                readonly property var size: root.displays.size(modelData)
                readonly property real homeX: canvas.originX + modelData.x * canvas.k
                readonly property real homeY: canvas.originY + modelData.y * canvas.k
                readonly property bool primary: modelData.name === root.displays.outputs[0]?.name

                x: homeX
                y: homeY
                z: mouse.pressed ? 1 : 0
                width: size.width * canvas.k
                height: size.height * canvas.k
                Accessible.role: Accessible.Button
                Accessible.name: root.displays.screenName(modelData)

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1.5
                    radius: 8
                    color: root.picked === screen.modelData.name ? Qt.alpha(Theme.accent, .3) : Theme.fill2
                    border.width: root.picked === screen.modelData.name ? 2 : 1
                    border.color: root.picked === screen.modelData.name ? Theme.accent : Theme.line

                    // The primary screen has the bar.
                    Rectangle {
                        visible: screen.primary
                        anchors { top: parent.top; horizontalCenter: parent.horizontalCenter; topMargin: 5 }
                        width: parent.width * .4
                        height: 4
                        radius: 2
                        color: Theme.txt
                    }
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 10
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: root.displays.ordered.findIndex(o => o.name === screen.modelData.name) + 1
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: 22; weight: Font.Bold }
                        }
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: root.displays.screenName(screen.modelData)
                            textFormat: Text.PlainText
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: 11 }
                        }
                    }
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    enabled: !root.displays.pending
                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    drag.target: screen
                    drag.threshold: 6
                    onReleased: {
                        // Placing reads the screens anew and replaces this item.
                        const card = root, name = screen.modelData.name, k = canvas.k
                        const x = Math.round((screen.x - canvas.originX) / k)
                        const y = Math.round((screen.y - canvas.originY) / k)
                        const moved = Math.abs(screen.x - screen.homeX) + Math.abs(screen.y - screen.homeY) > 3
                        screen.x = Qt.binding(() => screen.homeX)
                        screen.y = Qt.binding(() => screen.homeY)
                        card.pick(name)
                        if (moved)
                            card.displays.place(name, x, y, Math.round(14 / k))
                    }
                }
            }
        }
    }
}
