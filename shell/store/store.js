.pragma library

// An app's brand color as a background for white text: darkened until the text reads (4.5:1).
function backdrop(color) {
    const found = /^#(?:[0-9a-f]{2})?([0-9a-f]{6})$/i.exec(color)
    let parts = found ? [0, 2, 4].map(i => parseInt(found[1].slice(i, i + 2), 16) / 255) : [.17, .2, .3]
    const linear = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)
    const light = p => .2126 * linear(p[0]) + .7152 * linear(p[1]) + .0722 * linear(p[2])
    // Somewhat below the limit: the small text is a little see-through.
    for (let i = 0; i < 40 && light(parts) > .14; i++)
        parts = parts.map(v => v * .94)
    return "#" + parts.map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("")
}
