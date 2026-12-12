import QtQuick
import ".."

// Egy beállítás az oldalon: cím, tartalom, alatta opcionális magyarázat. A keresőből
// megnyitva rövid ideig kiemelve látszik.
Item {
    id: root
    property string title
    property string note
    default property alias content: body.data

    function flash() { highlight.restart() }

    implicitHeight: col.height + 20

    Rectangle {
        id: back
        anchors.fill: parent
        radius: 18
        color: Theme.accent
        opacity: 0
        SequentialAnimation {
            id: highlight
            NumberAnimation { target: back; property: "opacity"; to: .18; duration: 150 }
            PauseAnimation { duration: 900 }
            NumberAnimation { target: back; property: "opacity"; to: 0; duration: 500 }
        }
    }

    Column {
        id: col
        x: 14
        y: 10
        width: parent.width - 28
        spacing: 8

        Text {
            text: root.title
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12; weight: Font.DemiBold }
        }
        Column {
            id: body
            width: parent.width
        }
        Text {
            visible: root.note !== ""
            width: parent.width
            wrapMode: Text.WordWrap
            text: root.note
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
}
