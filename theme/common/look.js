.pragma library
// What can be set about the lock and login screens (Aevum Settings, "Lock screen"). Shared by
// the two screens, the preview and the shell: lock.conf is read through here, so an unknown or
// broken value falls back to the default instead of breaking a screen.

const DEFAULTS = { position: "tc", form: "line", font: "modern", size: "m", color: "white",
                   date: true, blur: false, login: true }
const CHOICES = { position: ["tl", "tc", "tr", "bl", "br"], form: ["line", "stack", "hands"],
                  font: ["modern", "thin", "round", "serif", "mono"], size: ["s", "m", "l"],
                  color: ["white", "wall", "sand", "mint", "rose"] }
// spacing: letter spacing of the large digits, as a fraction of their size.
const FONTS = { modern: { family: "Inter", weight: 700, spacing: -.045 },
                thin: { family: "Inter", weight: 300, spacing: -.05 },
                round: { family: "Nunito", weight: 800, spacing: -.03 },
                serif: { family: "Source Serif 4", weight: 600, spacing: -.03 },
                mono: { family: "JetBrains Mono", weight: 700, spacing: -.07 } }
const COLORS = { white: "#ffffff", sand: "#ffe3b3", mint: "#c4f3dc", rose: "#ffd3de" }

// values: an object with any of the keys, the values as strings or already typed.
function sanitize(values) {
    const result = {}
    for (const key in DEFAULTS) {
        const value = values[key]
        if (typeof DEFAULTS[key] === "boolean")
            result[key] = String(value) === "true" ? true : String(value) === "false" ? false : DEFAULTS[key]
        // The login screen gets the color taken from the wallpaper as #rrggbb.
        else if (CHOICES[key].indexOf(String(value)) !== -1
                 || (key === "color" && /^#[0-9a-f]{6}$/i.test(String(value))))
            result[key] = String(value)
        else
            result[key] = DEFAULTS[key]
    }
    return result
}

function parse(text) {
    const values = {}
    for (const line of String(text).split("\n")) {
        const found = line.match(/^(\w+)=(.*)$/)
        if (found)
            values[found[1]] = found[2].trim()
    }
    return sanitize(values)
}

function text(look) {
    return Object.keys(DEFAULTS).map(key => key + "=" + look[key] + "\n").join("")
}

// The color of the clock. wall: the wallpaper's color (#rrggbb), lightened so it stays readable.
function ink(color, wall) {
    if (COLORS[color])
        return COLORS[color]
    if (color !== "wall")
        return /^#[0-9a-f]{6}$/i.test(color) ? color : "#ffffff"
    const found = String(wall).match(/^#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i)
    if (!found)
        return "#ffffff"
    return "#" + found.slice(1).map(part => {
        const mixed = Math.round(parseInt(part, 16) * .28 + 255 * .72)
        return mixed.toString(16).padStart(2, "0")
    }).join("")
}
