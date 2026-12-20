import QtQuick
import Quickshell
import Quickshell.Wayland

// Indicator for the volume and brightness keys: a glass capsule at the bottom center, above the dock.
// Clicks pass through it. KWin animates its appearance (namespace: utility, see the
// control center).
PanelWindow {
    id: root
    SchemePalette { item: root.contentItem }

    // Whether it should show on this screen.
    property bool active: false

    readonly property var audio: MediaKeys.kind === "mic" ? Audio.source : Audio.sink
    readonly property bool muted: MediaKeys.kind !== "brightness" && !!audio?.muted
    readonly property real value: MediaKeys.kind === "brightness" ? Backlight.level
        : muted ? 0 : audio?.volume ?? 0
    // This much room around the panel for the shadow.
    readonly property int spill: 40

    readonly property string icon: {
        if (MediaKeys.kind === "brightness")
            return Icons.sun
        if (MediaKeys.kind === "mic")
            return muted ? Icons.micOff : Icons.mic
        return muted ? Icons.volumeX
            : Icons.volume2
    }

    visible: active
    anchors.bottom: true
    margins.bottom: Theme.dockBottom + Theme.dockHeight + 14 - spill
    implicitWidth: panel.width + spill * 2
    implicitHeight: panel.height + spill * 2
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "utility"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Region {
        x: panel.x
        y: panel.y
        width: panel.width
        height: panel.height
        radius: panel.radius
    }

    Glass {
        id: panel
        level: "panel"
        textShadow: true
        x: root.spill
        y: root.spill
        width: 260
        height: 46
        radius: height / 2

        Icon {
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            path: root.icon
        }
        Rectangle {
            x: 48
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 62
            height: 7
            radius: 3.5
            color: palette.shadow

            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.value))
                height: parent.height
                radius: parent.radius
                color: Theme.accent
            }
        }
        Text {
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            text: Math.round(root.value * 100) + "%"
            color: palette.placeholderText
            font { family: Theme.font; pixelSize: Theme.fontSize }
        }
    }
}
