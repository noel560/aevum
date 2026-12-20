import QtQuick
import Quickshell

// One notification (.note in the design): icon, title, text, actions and close. Shown both in
// the toast and the calendar panel; the background is provided by the user of this.
Item {
    id: root
    required property var notification
    property int bodyLines: 4
    readonly property bool hovered: hover.hovered
    // Click on the card, after the default action (if any) has run.
    signal activated()

    readonly property var defaultAction: notification?.actions.find(a => a.identifier === "default") ?? null
    readonly property var buttons: notification?.actions.filter(a => a.identifier !== "default" && a.text) ?? []
    // Progress of something going on (copying), 0–100.
    readonly property var progress: notification?.hints?.value

    // The notification's image (e.g. profile picture), otherwise the app's icon.
    readonly property string iconSource: {
        const n = notification
        if (!n)
            return ""
        if (n.image)
            return n.image
        const icon = n.appIcon || DesktopEntries.heuristicLookup(n.desktopEntry || n.appName)?.icon || ""
        if (icon.startsWith("/"))
            return "file://" + icon
        if (icon.startsWith("file:"))
            return icon
        return icon ? Quickshell.iconPath(icon, true) : ""
    }

    implicitHeight: Math.max(34, texts.implicitHeight) + 20

    HoverHandler { id: hover }
    MouseArea {
        anchors.fill: parent
        onClicked: {
            const action = root.defaultAction
            root.activated()
            action?.invoke()
        }
    }

    Item {
        x: 10
        y: (root.height - height) / 2
        width: 34
        height: 34

        Image {
            id: image
            anchors.fill: parent
            source: root.iconSource
            sourceSize: Qt.size(68, 68)
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }
        // Without an icon, a circle in the accent color with a bell.
        Rectangle {
            visible: image.status !== Image.Ready
            anchors.fill: parent
            radius: 17
            color: Theme.accent
            Icon {
                anchors.centerIn: parent
                color: "white"
                path: "M6 16v-5a6 6 0 0 1 12 0v5l1.5 2h-15zM10 21h4"
            }
        }
    }

    Column {
        id: texts
        x: 55
        y: (root.height - height) / 2
        width: root.width - x - 12
        spacing: 1

        Text {
            // Room for the close button.
            width: parent.width - 20
            elide: Text.ElideRight
            text: root.notification?.summary || root.notification?.appName || ""
            textFormat: Text.PlainText
            color: palette.windowText
            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
        }
        Text {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: root.bodyLines
            elide: Text.ElideRight
            text: root.notification?.body ?? ""
            textFormat: Text.PlainText
            color: palette.placeholderText
            font { family: Theme.font; pixelSize: 12 }
        }
        Item {
            visible: root.progress !== undefined
            width: parent.width
            height: visible ? 13 : 0
            Rectangle {
                y: 6
                width: parent.width
                height: 6
                radius: 3
                color: palette.shadow
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(100, Number(root.progress) || 0)) / 100
                    height: parent.height
                    radius: 3
                    color: Theme.accent
                    Behavior on width { NumberAnimation { duration: 300 } }
                }
            }
        }
        Flow {
            visible: root.buttons.length > 0
            width: parent.width
            topPadding: 6
            spacing: 6

            Repeater {
                model: root.buttons
                TextButton {
                    required property var modelData
                    text: modelData.text
                    onClicked: modelData.invoke()
                }
            }
        }
    }

    Rectangle {
        anchors { top: parent.top; right: parent.right; margins: 6 }
        width: 22
        height: 22
        radius: 11
        visible: root.hovered && !Notifications.running(root.notification)
        color: close.containsMouse ? palette.midlight : palette.light
        Icon {
            anchors.centerIn: parent
            width: 12
            height: 12
            path: "M6 6l12 12M18 6L6 18"
        }
        MouseArea {
            id: close
            anchors.fill: parent
            hoverEnabled: true
            onClicked: root.notification.dismiss()
        }
    }
}
