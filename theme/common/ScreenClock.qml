import QtQuick
import org.kde.ki18n

// Date and large clock (.when in the design).
Column {
    id: root
    property real screenWidth
    property date now: new Date()
    // 12-hour clock; the login screen cannot see the user's choice.
    property bool twelve: false
    KI18nContext { id: tr; translationDomain: "aevum" }
    readonly property var locale: Qt.locale()

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    ScreenText {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.locale.toString(root.now, tr.i18nc("date on the lock and login screen, Qt date format", "dddd, MMMM d"))
        font { pixelSize: 18; weight: Font.DemiBold }
    }
    ScreenText {
        readonly property real size: Math.max(72, Math.min(148, root.screenWidth * .14))
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.locale.toString(root.now, root.twelve
            ? tr.i18nc("large 12-hour clock on the lock screen, Qt time format", "h:mm AP")
            : tr.i18nc("large clock on the lock and login screen, Qt time format", "HH:mm"))
        opacity: .93
        font { pixelSize: size; weight: Font.Bold; letterSpacing: -.045 * size }
    }
}
