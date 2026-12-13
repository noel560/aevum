.pragma library

// Keeps a chosen accent color usable: white text has to stay readable on it, and it must not
// vanish on the dark panels. Hue and saturation stay, only the lightness moves.
const darkest = 0.07
const lightest = 0.35

// Relative luminance of sRGB components given as 0–1.
function luminance(r, g, b) {
    const linear = c => c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4)
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
}

// "#rrggbb" or "rrggbb" → [r, g, b] as 0–1; null for anything else.
function parse(text) {
    const found = String(text).trim().match(/^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i)
    return found ? found.slice(1).map(part => parseInt(part, 16) / 255) : null
}

function hex(rgb) {
    return "#" + rgb.map(c => Math.round(c * 255).toString(16).padStart(2, "0")).join("")
}

// The same color, darkened (towards black) or lightened (towards white) into the usable range;
// null if the text is not a color.
function usable(text) {
    const rgb = parse(text)
    if (!rgb)
        return null
    const value = luminance(rgb[0], rgb[1], rgb[2])
    if (value >= darkest && value <= lightest)
        return hex(rgb)
    const towards = value > lightest ? 0 : 1
    const mixed = amount => rgb.map(c => c + (towards - c) * amount)
    let low = 0, high = 1
    for (let i = 0; i < 20; i++) {
        const middle = (low + high) / 2
        const now = luminance(...mixed(middle))
        if (towards === 0 ? now > lightest : now < darkest)
            low = middle
        else
            high = middle
    }
    return hex(mixed(high))
}
