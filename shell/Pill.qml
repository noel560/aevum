import QtQuick

// .pill.glass: lekerekített üvegkapszula. Az elmosás a 2. szakaszban jön (KWin glass effekt).
Rectangle {
    id: root
    default property alias content: row.data

    implicitWidth: row.implicitWidth + Theme.pillPad * 2
    implicitHeight: Theme.pillHeight
    radius: height / 2
    color: Theme.glass
    border.width: 1
    border.color: Qt.alpha(Theme.rim, Theme.dark ? .35 : .7)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2
    }
}
