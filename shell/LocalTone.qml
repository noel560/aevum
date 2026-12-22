import QtQuick

// The tone (light or dark text) of one button on a bar, by how bright the glass is right behind
// it. The bar's glass is dark or light as a whole (Glass.qml), but a screen wide bar can have a
// white window under one half and a dark wallpaper under the other. Instead of covering the glass
// there, which would make it milky, the button takes the other tone's colors (GlassTone.pick):
//   LocalTone { target: button }
// It sets the target's palette, from which everything on it takes its colors. Without slices from
// the glass effect (an older build, the adaptive tone off) it is the bar's tone.
Item {
    id: root
    required property Item target
    // Where its text is.
    property Item area: target
    property bool active: true
    // The bar's tone, from the palette around the target.
    property bool barDark: (target.parent?.palette.window.hslLightness ?? 0) < .5
    // How much white the target's own box lays over the glass in the two tones.
    property real fillDark: 0
    property real fillLight: 0
    // Off: only decides (dark), the target sets its colors itself.
    property bool paints: true

    property bool dark: barDark
    // How far even the better tone is from readable on the worst spot behind it (Halo.qml).
    property real strain: 0
    Behavior on strain { NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }
    property real darkness: dark ? 1 : 0
    Behavior on darkness { NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }

    // Everything the decision depends on; the place also changes when a parent moves.
    readonly property var inputs: {
        for (let p = area; p; p = p.parent) { p.x; p.y }
        return [GlassTone.entries, Theme.followBackground, active, barDark, fillDark, fillLight,
                area.width, area.height, area.visible, Window.width, Window.height]
    }
    onInputsChanged: decide()
    Component.onCompleted: decide()
    function decide() {
        const on = active && Theme.followBackground && area.visible && area.width > 0
        const p = !on ? { dark: barDark, strain: 0 }
            : GlassTone.pick(Screen.name, Window.width, Window.height,
                             area.mapToItem(null, 0, 0, area.width, area.height),
                             barDark, dark, fillDark, fillLight)
        dark = p.dark
        strain = p.strain
    }

    component Role: Binding {
        required property string role
        target: root.target.palette
        when: root.paints
        value: Theme.tone(role, root.darkness)
    }
    Role { property: "window"; role: "glassBase" }
    Role { property: "windowText"; role: "txt" }
    Role { property: "placeholderText"; role: "sub" }
    Role { property: "light"; role: "fill" }
    Role { property: "midlight"; role: "fill2" }
    Role { property: "mid"; role: "hover" }
    Role { property: "dark"; role: "press" }
    Role { property: "shadow"; role: "line" }
    Role { property: "highlight"; role: "accentSoft" }
    Role { property: "link"; role: "accentInk" }
}
