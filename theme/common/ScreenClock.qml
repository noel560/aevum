import QtQuick

// Date and large clock (.when in the design).
Column {
    id: root
    property real screenWidth
    property date now: new Date()
    readonly property var locale: Qt.locale("hu_HU")

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    ScreenText {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.locale.toString(root.now, "MMMM d., dddd")
        font { pixelSize: 18; weight: Font.DemiBold }
    }
    ScreenText {
        readonly property real size: Math.max(72, Math.min(148, root.screenWidth * .14))
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.locale.toString(root.now, "HH:mm")
        opacity: .93
        font { pixelSize: size; weight: Font.Bold; letterSpacing: -.045 * size }
    }
}
