import QtQuick

// .pill.glass: lekerekített üvegkapszula.
Glass {
    default property alias items: row.data

    implicitWidth: row.implicitWidth + Theme.pillPad * 2
    implicitHeight: Theme.pillHeight
    radius: height / 2

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2
    }
}
