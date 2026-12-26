import QtQuick
import Quickshell

// The rows of the mixer (Mixer.qml): the applications, and always the system sounds at the bottom.
// Narrow in the control center, `wide` on the Sound page of Settings.
Column {
    id: root
    required property Mixer mixer
    property bool wide: false

    component Line: Rectangle {
        width: root.width
        height: 1
        color: palette.shadow
    }

    component Strip: Item {
        id: row
        property string title
        property string detail
        property string iconSource
        property string fallback: Icons.appWindow
        property real value
        property bool muted
        signal moved(real value)
        signal released()
        signal muteToggled()

        width: root.width
        height: 50

        readonly property int iconSize: root.wide ? 32 : 28

        Item {
            id: picture
            anchors.verticalCenter: parent.verticalCenter
            width: row.iconSize
            height: width
            opacity: row.muted ? .55 : 1

            Image {
                id: image
                anchors.fill: parent
                source: row.iconSource
                sourceSize: Qt.size(width * 2, height * 2)
                visible: status === Image.Ready
            }
            // A program without an icon.
            Rectangle {
                anchors.fill: parent
                radius: 8
                visible: !image.visible
                color: palette.midlight
                Icon {
                    anchors.centerIn: parent
                    path: row.fallback
                }
            }
        }

        // The name: above the slider, or in a column of its own when wide.
        Column {
            id: name
            x: row.iconSize + 9
            width: root.wide ? Math.min(230, Math.round(row.width * .38)) : row.width - x - 37
            y: root.wide ? Math.round((row.height - height) / 2) : 5

            Item {
                width: parent.width
                height: title.height
                Text {
                    id: title
                    width: Math.min(implicitWidth, parent.width - (beside.visible ? beside.implicitWidth + 6 : 0))
                    elide: Text.ElideRight
                    text: row.title
                    textFormat: Text.PlainText
                    color: palette.windowText
                    font { family: Theme.font; pixelSize: Theme.fontSize; weight: root.wide ? Font.DemiBold : Font.Medium }
                    HoverHandler { id: titleHover }
                }
                Text {
                    id: beside
                    visible: !root.wide && text !== ""
                    anchors { left: title.right; leftMargin: 6; baseline: title.baseline }
                    text: row.detail
                    textFormat: Text.PlainText
                    color: palette.placeholderText
                    font { family: Theme.font; pixelSize: 11 }
                }
            }
            Text {
                visible: root.wide && text !== ""
                width: parent.width
                elide: Text.ElideRight
                text: row.detail
                textFormat: Text.PlainText
                color: palette.placeholderText
                font { family: Theme.font; pixelSize: 12 }
            }
        }

        LevelSlider {
            id: slider
            x: root.wide ? name.x + name.width + 12 : name.x
            y: root.wide ? Math.round((row.height - height) / 2) : 23
            width: (root.wide ? percent.x - 10 : row.width - 37) - x
            value: row.value
            opacity: row.muted ? .4 : 1
            onMoved: v => row.moved(v)
            onReleased: row.released()
        }

        Text {
            id: percent
            visible: root.wide
            x: textMute.x - width - 12
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            horizontalAlignment: Text.AlignRight
            text: Math.round(row.value * 100) + "%"
            color: palette.windowText
            font { family: Theme.font; pixelSize: 12; features: { "tnum": 1 } }
        }
        TextButton {
            id: textMute
            visible: root.wide
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 84
            primary: row.muted
            text: row.muted ? Tr.i18nc("button: the device is muted", "Muted") : Tr.i18nc("button: mute the device", "Mute")
            onClicked: row.muteToggled()
        }
        Rectangle {
            visible: !root.wide
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 28
            height: 28
            radius: 14
            color: row.muted ? palette.mid : muteMouse.containsMouse ? palette.midlight : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: row.muted ? Tr.i18n("Unmute %1", row.title) : Tr.i18n("Mute %1", row.title)
            Accessible.onPressAction: row.muteToggled()
            Icon {
                anchors.centerIn: parent
                path: row.muted ? Icons.volumeX : Icons.volume2
                color: row.muted ? palette.placeholderText : palette.windowText
            }
            MouseArea { id: muteMouse; anchors.fill: parent; hoverEnabled: true; onClicked: row.muteToggled() }
        }

        // The whole name, when it does not fit.
        Rectangle {
            visible: titleHover.hovered && title.truncated
            z: 1
            x: name.x - 6
            y: name.y - 3
            width: Math.min(full.implicitWidth + 12, row.width - x)
            height: full.height + 6
            radius: 8
            color: palette.window
            border.width: 1
            border.color: palette.shadow
            Text {
                id: full
                x: 6
                y: 3
                width: parent.width - 12
                wrapMode: Text.Wrap
                text: row.title
                textFormat: Text.PlainText
                color: palette.windowText
                font: title.font
            }
        }
    }

    Text {
        visible: root.mixer.keys.length === 0
        width: parent.width
        topPadding: 12
        bottomPadding: 10
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        text: Tr.i18n("No application is playing sound.")
        color: palette.placeholderText
        font { family: Theme.font; pixelSize: 12 }
    }

    Repeater {
        // A model that keeps the rows of those that stay, so a drag is not cut off when another
        // application starts or stops.
        model: ScriptModel { values: root.mixer.keys }

        Item {
            id: entry
            required property string modelData
            readonly property var app: root.mixer.apps[modelData] ?? null
            width: root.width
            height: line.height + (under.visible ? 1 : 0)

            Strip {
                id: line
                title: entry.app?.name ?? ""
                detail: (entry.app?.streams.length ?? 0) > 1
                    ? Tr.i18np("%1 sound", "%1 sounds", entry.app.streams.length) : ""
                iconSource: {
                    const p = entry.app?.icons
                    if (!p)
                        return ""
                    const given = p["application.icon-name"]
                    const found = given ? Quickshell.iconPath(given, true) : ""
                    if (found)
                        return found
                    for (const id of [p["application.id"], p["application.process.binary"], p["application.name"]]) {
                        const icon = id ? Apps.entry(id)?.icon : ""
                        if (icon)
                            return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, true)
                    }
                    return ""
                }
                value: entry.app ? root.mixer.volumeOf(entry.app) : 0
                muted: entry.app ? root.mixer.mutedOf(entry.app) : false
                onMoved: v => { if (entry.app) root.mixer.setVolume(entry.app, v) }
                onMuteToggled: if (entry.app) root.mixer.setMuted(entry.app, !muted)
            }
            Line {
                id: under
                visible: root.wide
                y: line.height
            }
        }
    }

    Line { visible: !root.wide }

    Strip {
        title: Tr.i18n("System sounds")
        detail: root.wide ? Tr.i18n("Notifications, volume, screenshots") : ""
        fallback: Icons.bell
        value: root.mixer.systemVolume
        muted: root.mixer.systemMuted
        onMoved: v => root.mixer.setSystem(v, false)
        onReleased: if (value > 0) Sounds.play("volume")
        onMuteToggled: root.mixer.setSystem(value, !muted)
    }
}
