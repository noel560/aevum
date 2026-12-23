import QtQuick
import ".."
import "../settings"

// A screenshot over the whole window; arrows to the others, Escape or a click closes.
Rectangle {
    id: root
    property var shots: []
    property int index: 0
    property real corner: 0
    readonly property bool open: shots.length > 0
    readonly property var shot: shots[index] ?? null

    // Where the keyboard was, and goes back to.
    property Item before
    function show(list, at) {
        before = Window.activeFocusItem
        index = at
        shots = list
        forceActiveFocus()
    }
    function close() {
        if (!open)
            return
        shots = []
        before?.forceActiveFocus()
    }
    function step(direction) { index = Math.max(0, Math.min(shots.length - 1, index + direction)) }

    visible: open
    color: Qt.rgba(0, 0, .04, .86)
    radius: corner
    Keys.onEscapePressed: close()
    // Tab must not wander about behind the picture, where Enter would press what cannot be seen.
    Keys.onTabPressed: {}
    Keys.onBacktabPressed: {}
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.close()
        onWheel: wheel => wheel.accepted = true
    }
    Image {
        id: image
        anchors { fill: parent; margins: 48 }
        source: root.shot?.large.url ?? ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
    }
    Text {
        anchors.centerIn: parent
        visible: root.open && image.status !== Image.Ready
        text: image.status === Image.Error ? Tr.i18n("The picture did not load") : Tr.i18n("Loading…")
        color: "white"
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }
    Text {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16 }
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.shot?.caption ?? ""
        textFormat: Text.PlainText
        color: "white"
        font { family: Theme.font; pixelSize: 12 }
    }
    Repeater {
        model: [{ id: -1, icon: Icons.chevronLeft }, { id: 1, icon: Icons.chevronRight }, { id: 0, icon: Icons.x }]
        Rectangle {
            id: control
            required property var modelData
            visible: root.open && (modelData.id === 0 || (modelData.id < 0 ? root.index > 0 : root.index < root.shots.length - 1))
            x: modelData.id < 0 ? 10 : root.width - width - 10
            y: modelData.id === 0 ? 10 : (root.height - height) / 2
            width: 32
            height: 32
            radius: 16
            color: Qt.rgba(1, 1, 1, area.containsMouse ? .28 : .16)
            Icon { anchors.centerIn: parent; path: control.modelData.icon; color: "white" }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                onClicked: control.modelData.id ? root.step(control.modelData.id) : root.close()
            }
        }
    }
}
