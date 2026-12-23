import QtQuick
import ".."

// A name with the verified mark after it; a long name is cut short, the mark stays.
Item {
    id: root
    property var card
    property int align: Text.AlignLeft
    readonly property real markWidth: card?.verified ? 18 : 0

    implicitWidth: label.implicitWidth + markWidth
    implicitHeight: label.implicitHeight

    Text {
        id: label
        x: root.align === Text.AlignHCenter ? Math.max(0, (root.width - width - root.markWidth) / 2) : 0
        width: Math.min(implicitWidth, Math.max(0, root.width - root.markWidth))
        elide: Text.ElideRight
        text: root.card?.name ?? ""
        textFormat: Text.PlainText
        color: Theme.txt
        font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
    }
    VerifiedMark {
        visible: !!root.card?.verified
        x: label.x + label.width + 4
        anchors.verticalCenter: label.verticalCenter
    }
}
