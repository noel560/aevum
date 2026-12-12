import QtQuick

// Vonalas ikon, 24×24 nézet (a terv ikonjai).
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
