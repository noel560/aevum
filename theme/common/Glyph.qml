import QtQuick

// Line icon, 24×24 view. The path data are Lucide's, copied from shell/Icons.qml (the lock screen
// and the login screen cannot import the shell); the stroke is Theme.iconStroke's 1.75.
Canvas {
    property string path
    width: 17
    height: 17
    onPathChanged: requestPaint()
    onPaint: {
        const c = getContext("2d")
        c.reset()
        c.scale(width / 24, height / 24)
        c.strokeStyle = "white"
        c.lineWidth = 1.75
        c.lineCap = "round"
        c.lineJoin = "round"
        c.path = path
        c.stroke()
    }
}
