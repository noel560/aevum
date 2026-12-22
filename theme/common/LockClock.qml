import QtQuick
import org.kde.ki18n
import "look.js" as Look

// Date and clock of the lock and login screens, as set in Aevum Settings. Fills the screen and
// places itself. It never reaches the password in the middle: in a corner its width is limited,
// above the password its height.
Item {
    id: root
    // As returned by look.js.
    property var look: Look.DEFAULTS
    // The wallpaper's color, for look.color "wall".
    property string wallColor
    // 12-hour clock; the login screen cannot see the user's choice.
    property bool twelve: false
    // Where the picture of the account begins, from the top.
    property real reserved: height * .54
    property date now: new Date()
    // The clock is smaller than asked for, because of the room it has.
    readonly property bool limited: factor < .999

    readonly property string position: look.position
    readonly property bool low: position.charAt(0) === "b"
    // -1 left, 0 middle, 1 right.
    readonly property int side: position.charAt(1) === "l" ? -1 : position.charAt(1) === "r" ? 1 : 0
    readonly property var face: Look.FONTS[look.font]
    readonly property color ink: Look.ink(look.color, wallColor)
    readonly property real base: Math.max(72, Math.min(148, width * .14))
    readonly property real wanted: base * (look.size === "s" ? .6 : look.size === "l" ? 1.32 : 1)
    // Two lines of digits are tall: the large one is held back.
    readonly property real size: look.form === "stack" ? Math.min(wanted, base * 1.14) : wanted
    readonly property real dial: wanted * 1.6

    readonly property real maxWidth: width * (side === 0 ? .9 : .31)
    readonly property real maxHeight: (low ? height * .5 : reserved - height * .1)
        - (look.date ? date.implicitHeight : 0)
    readonly property real naturalWidth: look.form === "hands" ? dial : digits.implicitWidth
    readonly property real naturalHeight: look.form === "hands" ? dial : digits.implicitHeight
    readonly property real factor: naturalWidth <= 0 || naturalHeight <= 0 ? 1
        : Math.max(.1, Math.min(1, maxWidth / naturalWidth, maxHeight / naturalHeight))

    KI18nContext { id: tr; translationDomain: "aevum" }
    readonly property var locale: Qt.locale()
    readonly property string hours: twelve ? String(now.getHours() % 12 || 12)
        : String(now.getHours()).padStart(2, "0")
    readonly property string minutes: String(now.getMinutes()).padStart(2, "0")

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Column {
        id: column
        x: root.side < 0 ? root.width * .05 : root.side > 0 ? root.width * .95 - width : (root.width - width) / 2
        y: root.low ? root.height * .94 - height : root.height * .08
        width: Math.max(root.look.date ? date.implicitWidth : 0, box.width)

        function place(item) { return (width - item) * (root.side + 1) / 2 }

        ScreenText {
            id: date
            x: column.place(width)
            visible: root.look.date
            text: root.locale.toString(root.now, tr.i18nc("date on the lock and login screen, Qt date format", "dddd, MMMM d"))
            color: root.ink
            font { pixelSize: 18; weight: Font.DemiBold }
        }
        Item {
            id: box
            x: column.place(width)
            width: root.naturalWidth * root.factor
            height: root.naturalHeight * root.factor

            ScreenText {
                id: digits
                visible: root.look.form !== "hands"
                transformOrigin: Item.TopLeft
                scale: root.factor
                text: root.look.form === "stack" ? root.hours + "\n" + root.minutes
                    : root.locale.toString(root.now, root.twelve
                        ? tr.i18nc("large 12-hour clock on the lock screen, Qt time format", "h:mm AP")
                        : tr.i18nc("large clock on the lock and login screen, Qt time format", "HH:mm"))
                color: root.ink
                opacity: .93
                // Fixed: the fonts' own line spacing differs a lot.
                lineHeightMode: root.look.form === "stack" ? Text.FixedHeight : Text.ProportionalHeight
                lineHeight: root.look.form === "stack" ? Math.round(root.size * .86) : 1
                font {
                    family: root.face.family
                    pixelSize: root.size
                    weight: root.face.weight
                    letterSpacing: root.face.spacing * root.size
                    features: ({ tnum: 1 })
                }
            }
            Canvas {
                id: hands
                visible: root.look.form === "hands"
                anchors.fill: parent
                readonly property string stamp: root.hours + root.minutes + root.ink
                onStampChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d")
                    c.reset()
                    c.scale(width / 100, height / 100)
                    c.translate(50, 50)
                    c.lineCap = "round"
                    c.fillStyle = "rgba(255,255,255,.12)"
                    c.beginPath()
                    c.arc(0, 0, 48, 0, 2 * Math.PI)
                    c.fill()
                    c.strokeStyle = root.ink
                    c.lineWidth = 1.6
                    c.globalAlpha = .7
                    c.stroke()
                    c.globalAlpha = 1
                    // A line from `from` to `to` away from the middle, at `turn` of a full circle.
                    const line = (turn, from, to, thick) => {
                        const x = Math.sin(turn * 2 * Math.PI), y = -Math.cos(turn * 2 * Math.PI)
                        c.lineWidth = thick
                        c.beginPath()
                        c.moveTo(x * from, y * from)
                        c.lineTo(x * to, y * to)
                        c.stroke()
                    }
                    for (let i = 0; i < 12; i++)
                        line(i / 12, i % 3 ? 39 : 35, 42, i % 3 ? 1.6 : 2.6)
                    const minute = root.now.getMinutes()
                    line((root.now.getHours() % 12 + minute / 60) / 12, 0, 24, 4.4)
                    line(minute / 60, 0, 35, 3)
                    c.fillStyle = root.ink
                    c.beginPath()
                    c.arc(0, 0, 2.6, 0, 2 * Math.PI)
                    c.fill()
                }
            }
        }
    }
}
