import QtQuick
import ".."

// A thin scroll bar for a list or grid: shows where the view is, and can be dragged.
Item {
    id: root
    required property Flickable view
    readonly property real ratio: view.height / Math.max(1, view.contentHeight + view.topMargin + view.bottomMargin)

    visible: ratio < 1
    width: 10
    anchors { right: view.right; top: view.top; bottom: view.bottom; topMargin: 4; bottomMargin: 4 }

    Rectangle {
        id: handle
        x: 2
        width: drag.containsMouse || drag.pressed ? 7 : 5
        radius: width / 2
        height: Math.max(28, root.height * root.ratio)
        y: {
            const range = root.view.contentHeight + root.view.topMargin + root.view.bottomMargin - root.view.height
            const at = (root.view.contentY - root.view.originY + root.view.topMargin) / Math.max(1, range)
            return Math.max(0, Math.min(1, at)) * (root.height - height)
        }
        color: Theme.sub
        opacity: drag.containsMouse || drag.pressed || root.view.moving ? .6 : .3
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }
    MouseArea {
        id: drag
        anchors.fill: parent
        hoverEnabled: true
        property real grab: 0
        function scrollTo(y) {
            const range = root.view.contentHeight + root.view.topMargin + root.view.bottomMargin - root.view.height
            const at = Math.max(0, Math.min(1, (y - grab) / Math.max(1, root.height - handle.height)))
            root.view.contentY = root.view.originY - root.view.topMargin + at * range
        }
        onPressed: event => {
            grab = event.y >= handle.y && event.y <= handle.y + handle.height ? event.y - handle.y : handle.height / 2
            scrollTo(event.y)
        }
        onPositionChanged: event => { if (pressed) scrollTo(event.y) }
    }
}
