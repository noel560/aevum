pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Dark or light glass of the shell's panels, as the glass effect picked it from what is behind
// them (session/glass/liquid-material.patch, BlurEffect::aevumTone): dark glass with light text
// over a dark background, light glass with dark text over a light one, whatever the color
// scheme. The effect writes one line a place into $XDG_RUNTIME_DIR/aevum-glass-tone-<socket>:
//   <screen> <window width> <window height> <x> <y> <width> <height> <1 dark | 0 light> [slices]
// with the blurred region's bounding rect in the window (logical pixels). A panel (Glass.qml)
// takes the line of its window whose rect overlaps it most; without one, the color scheme.
// The slices (bars only, local-tone.patch) are how bright the finished glass is along the bar,
// two hex digits each, luminance^(1/2.2): with them a button on the bar can take the other tone's
// colors where the bar's own would be hard to read (pick, LocalTone.qml).
Singleton {
    id: root

    property var entries: []

    // Contrast wanted for text (WCAG AA).
    readonly property real wanted: 4.5
    function luminance(c) {
        const lin = v => v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4)
        return .2126 * lin(c.r) + .7152 * lin(c.g) + .0722 * lin(c.b)
    }
    readonly property real lightInk: luminance(Theme.tones.dark.txt)
    readonly property real darkInk: luminance(Theme.tones.light.txt)

    // The tone for something at rect on a bar: { dark, strain }. dark: the dark tone's colors (light
    // text). It keeps the bar's (barDark) while they reach the wanted contrast at every slice
    // behind it, otherwise it takes the ones readable on more of it. current: its tone now, so that
    // it does not flicker at the limit. fillDark, fillLight: how much white its own box lays over
    // the glass. strain: 0 when readable everywhere, up to 1 when the worst slice behind it is far
    // from it (Halo.qml).
    function pick(screen, windowWidth, windowHeight, rect, barDark, current, fillDark, fillLight) {
        const e = entryAt(screen, windowWidth, windowHeight, rect, true)
        if (!e)
            return { dark: barDark, strain: 0 }
        const wide = e.w >= e.h
        const from = wide ? rect.x - e.x : rect.y - e.y
        const step = (wide ? e.w : e.h) / e.cells.length
        const last = Math.max(0, Math.min(e.cells.length - 1, Math.floor((from + (wide ? rect.width : rect.height) - 1) / step)))
        const first = Math.max(0, Math.min(last, Math.floor(from / step)))
        const measure = dark => {
            const fill = dark ? fillDark : fillLight
            let least = 21, sum = 0
            for (let i = first; i <= last; i++) {
                const behind = Math.pow(e.cells[i] * (1 - fill) + fill, 2.2) + .05
                const contrast = dark ? (lightInk + .05) / behind : behind / (darkInk + .05)
                least = Math.min(least, contrast)
                sum += Math.min(contrast, wanted)
            }
            return { least: least, mean: sum / (last - first + 1) }
        }
        const own = measure(barDark)
        const other = measure(!barDark)
        const keep = current === barDark ? own.least >= wanted || other.mean <= own.mean * 1.06
                                         : own.least >= wanted * 1.1 || own.mean > other.mean * 1.06
        return { dark: keep ? barDark : !barDark,
                 strain: Math.max(0, Math.min(1, (wanted + .5 - (keep ? own : other).least) / 2.5)) }
    }

    function darkAt(screen, windowWidth, windowHeight, rect, fallback) {
        return entryAt(screen, windowWidth, windowHeight, rect, false)?.dark ?? fallback
    }

    function entryAt(screen, windowWidth, windowHeight, rect, withCells) {
        let best = null
        let bestScore = 0
        for (const e of entries) {
            if (e.screen !== screen || Math.abs(e.ww - windowWidth) > 1 || Math.abs(e.wh - windowHeight) > 1
                    || (withCells && !e.cells.length))
                continue
            const w = Math.min(e.x + e.w, rect.x + rect.width) - Math.max(e.x, rect.x)
            const h = Math.min(e.y + e.h, rect.y + rect.height) - Math.max(e.y, rect.y)
            if (w <= 0 || h <= 0)
                continue
            // Overlap over union: the panel's own region wins over a larger one around it.
            const overlap = w * h
            const score = overlap / (e.w * e.h + rect.width * rect.height - overlap)
            if (score > bestScore) {
                bestScore = score
                best = e
            }
        }
        return best
    }

    FileView {
        id: file
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/aevum-glass-tone-"
              + (Quickshell.env("WAYLAND_DISPLAY") || "wayland-0")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const list = []
            for (const line of text().split("\n")) {
                const f = line.trim().split(/\s+/)
                if (f.length !== 8 && f.length !== 9)
                    continue
                const cells = []
                for (let i = 0; i + 1 < (f[8]?.length ?? 0); i += 2)
                    cells.push(parseInt(f[8].substr(i, 2), 16) / 255)
                list.push({ screen: f[0], ww: +f[1], wh: +f[2], x: +f[3], y: +f[4], w: +f[5], h: +f[6],
                            dark: f[7] === "1", cells: cells })
            }
            root.entries = list
        }
    }
    // The effect writes the file only once it has toned a panel: until then, look now and then.
    Timer {
        interval: 1000
        repeat: true
        running: !file.loaded
        onTriggered: file.reload()
    }
}
