import QtQuick

// Puts the color scheme's tone (Theme.qml, "tones") into a window's palette, from which
// everything in it reads its colors unless a glass panel (Glass.qml) sets its own tone:
//   SchemePalette { item: window.contentItem }
QtObject {
    required property Item item

    property list<Binding> roles: [
        Binding { target: item.palette; property: "window"; value: Theme.glassBase },
        Binding { target: item.palette; property: "windowText"; value: Theme.txt },
        Binding { target: item.palette; property: "placeholderText"; value: Theme.sub },
        Binding { target: item.palette; property: "light"; value: Theme.fill },
        Binding { target: item.palette; property: "midlight"; value: Theme.fill2 },
        Binding { target: item.palette; property: "mid"; value: Theme.hover },
        Binding { target: item.palette; property: "dark"; value: Theme.press },
        Binding { target: item.palette; property: "shadow"; value: Theme.line },
        Binding { target: item.palette; property: "highlight"; value: Theme.accentSoft },
        Binding { target: item.palette; property: "link"; value: Theme.accentInk }
    ]
}
