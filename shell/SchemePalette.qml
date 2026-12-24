import QtQuick

// Puts the color scheme's tone (Theme.qml, "tones") into a window's palette, from which
// everything in it reads its colors unless a glass panel (Glass.qml) sets its own tone:
//   SchemePalette { item: window.contentItem }
// or hands on the tone of a glass panel (from) to an item beside it.
QtObject {
    required property Item item
    property Item from: null

    property list<Binding> roles: [
        Binding { target: item.palette; property: "window"; value: from ? from.palette.window : Theme.glassBase },
        Binding { target: item.palette; property: "windowText"; value: from ? from.palette.windowText : Theme.txt },
        Binding { target: item.palette; property: "placeholderText"; value: from ? from.palette.placeholderText : Theme.sub },
        Binding { target: item.palette; property: "light"; value: from ? from.palette.light : Theme.fill },
        Binding { target: item.palette; property: "midlight"; value: from ? from.palette.midlight : Theme.fill2 },
        Binding { target: item.palette; property: "mid"; value: from ? from.palette.mid : Theme.hover },
        Binding { target: item.palette; property: "dark"; value: from ? from.palette.dark : Theme.press },
        Binding { target: item.palette; property: "shadow"; value: from ? from.palette.shadow : Theme.line },
        Binding { target: item.palette; property: "highlight"; value: from ? from.palette.highlight : Theme.accentSoft },
        Binding { target: item.palette; property: "link"; value: from ? from.palette.link : Theme.accentInk }
    ]
}
