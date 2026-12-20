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
            return "M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8zM12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5 5l1.5 1.5M17.5 17.5L19 19M19 5l-1.5 1.5M6.5 17.5L5 19"
        if (MediaKeys.kind === "mic")
            return "M12 3a3 3 0 0 0-3 3v5a3 3 0 0 0 6 0V6a3 3 0 0 0-3-3zM5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21"
                + (muted ? "M4 4l16 16" : "")
        return muted ? "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5l5 5M21 9.5l-5 5"
            : "M4 9.5h3.5L12 6v12l-4.5-3.5H4zM16 9.5a4 4 0 0 1 0 5M18.5 7a8 8 0 0 1 0 10"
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
