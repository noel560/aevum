import QtQuick

// Line-art battery filled in proportion to the charge, with a bolt while charging.
Item {
    id: root
    readonly property color ink: Battery.low ? "#ff453a" : palette.windowText
    width: 22
    height: 18

    Rectangle {
        y: 3.5
        width: 19
        height: 10
        radius: 3
        color: "transparent"
        border.width: 1.3
        border.color: root.ink
    }
    Rectangle { x: 20; y: 6.5; width: 1.6; height: 4; radius: .8; color: root.ink }
    Rectangle {
        x: 2.5
        y: 6
        width: Math.max(1, 14 * Battery.percent / 100)
        height: 5
        radius: 1
        color: root.ink
        opacity: Battery.charging ? .45 : 1
    }
    Icon {
        visible: Battery.charging
        x: 3
        y: 2
        width: 13
        height: 13
        color: root.ink
        path: "M13 3L6 13.5h5L10 21l8-11h-5.500z"
    }
}
