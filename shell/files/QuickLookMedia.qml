import QtQuick
import QtMultimedia
import ".."
import "files.js" as Files

// Videos and sound in quick look (QuickLook.qml): plays at once, over and over; a click pauses,
// the bar below shows where it is and moves there.
Item {
    id: root

    property var entry: null
    readonly property bool video: player.hasVideo
    readonly property bool failed: player.error !== MediaPlayer.NoError

    MediaPlayer {
        id: player
        source: root.entry ? Files.toUri(root.entry.p) : ""
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput {}
        videoOutput: output
        onSourceChanged: if (source.toString()) play()
    }

    VideoOutput {
        id: output
        anchors { fill: parent; margins: 8; bottomMargin: 48 }
        visible: root.video
        fillMode: VideoOutput.PreserveAspectFit
    }
    // Sound, or what cannot be played: the icon of its type.
    Column {
        visible: !root.video
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -20
        spacing: 12
        FileIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            size: 128
            thumbnail: false
            entry: root.entry ?? { d: false, i: "", g: "", t: "", s: 0, p: "" }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.failed
            text: Tr.i18n("This cannot be played here.")
            color: Theme.sub
            font { family: Theme.font; pixelSize: 12 }
        }
    }
    MouseArea {
        anchors { fill: parent; bottomMargin: 48 }
        onClicked: player.playing ? player.pause() : player.play()
    }

    function clock(ms) {
        const s = Math.max(0, Math.floor(ms / 1000))
        const pad = n => (n < 10 ? "0" : "") + n
        return s >= 3600 ? Math.floor(s / 3600) + ":" + pad(Math.floor(s / 60) % 60) + ":" + pad(s % 60)
            : Math.floor(s / 60) + ":" + pad(s % 60)
    }

    // Play or pause, the time and the place in it.
    Item {
        visible: !root.failed
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
        height: 32

        Rectangle {
            id: toggle
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: toggleMouse.containsMouse ? Theme.hover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: player.playing ? Tr.i18n("Pause") : Tr.i18n("Play")
            Icon {
                anchors.centerIn: parent
                path: player.playing ? "M9 6v12M15 6v12" : "M8 5l11 7-11 7z"
            }
            MouseArea {
                id: toggleMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: player.playing ? player.pause() : player.play()
            }
        }
        Text {
            id: time
            anchors { left: toggle.right; leftMargin: 8; verticalCenter: parent.verticalCenter }
            text: root.clock(player.position) + " / " + root.clock(player.duration)
            color: Theme.sub
            font { family: Theme.font; pixelSize: 11; features: { "tnum": 1 } }
        }
        Rectangle {
            id: track
            anchors { left: time.right; leftMargin: 12; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            height: 4
            radius: 2
            color: Theme.line
            Rectangle {
                width: player.duration > 0 ? parent.width * player.position / player.duration : 0
                height: parent.height
                radius: 2
                color: Theme.accent
            }
            MouseArea {
                anchors { fill: parent; topMargin: -10; bottomMargin: -10 }
                enabled: player.seekable
                onPressed: event => player.position = player.duration * Math.max(0, Math.min(1, event.x / width))
                onPositionChanged: event => player.position = player.duration * Math.max(0, Math.min(1, event.x / width))
            }
        }
    }
}
