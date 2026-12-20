pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Dark or light glass of the shell's panels, as the glass effect picked it from what is behind
// them (session/glass/liquid-material.patch, BlurEffect::aevumTone): dark glass with light text
// over a dark background, light glass with dark text over a light one, whatever the color
// scheme. The effect writes one line a place into $XDG_RUNTIME_DIR/aevum-glass-tone-<socket>:
//   <screen> <window width> <window height> <x> <y> <width> <height> <1 dark | 0 light>
// with the blurred region's bounding rect in the window (logical pixels). A panel (Glass.qml)
// takes the line of its window whose rect overlaps it most; without one, the color scheme.
Singleton {
    id: root

    property var entries: []

    function darkAt(screen, windowWidth, windowHeight, rect, fallback) {
        let best = null
        let bestScore = 0
        for (const e of entries) {
            if (e.screen !== screen || Math.abs(e.ww - windowWidth) > 1 || Math.abs(e.wh - windowHeight) > 1)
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
        return best ? best.dark : fallback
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
                if (f.length !== 8)
                    continue
                list.push({ screen: f[0], ww: +f[1], wh: +f[2], x: +f[3], y: +f[4], w: +f[5], h: +f[6], dark: f[7] === "1" })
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
