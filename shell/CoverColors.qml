pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The color a media card takes from the cover (MediaPanel, Config.mediaTint). Like the accent
// from the wallpaper (WallpaperPipeline.accentFrom): a small copy of the drawn cover goes to
// tools/accent, here with --cover, which gives one color for dark glass and one for light glass,
// each readable with that glass's text (not the accent rule, which is for white text on the
// color). Kept per cover URL: { dark, light }, or {} for a gray cover.
Singleton {
    id: root
    readonly property string helper: Quickshell.env("AEVUM_ACCENT_HELPER") || "/usr/local/lib/aevum/aevum-accent"
    readonly property string file: Quickshell.env("XDG_RUNTIME_DIR") + "/aevum-cover.ppm"

    // URL → { dark, light } (empty object: no color). Replaced as a whole, so bindings follow.
    property var known: ({})
    // Waiting while another is looked at: { item, url }.
    property var waiting: null

    function of(url) { return known[url] ?? null }

    // item: the drawn cover (MediaArt) of url, loaded.
    function request(item, url) {
        if (!url || known[url] !== undefined)
            return
        if (analyse.running) {
            waiting = { item: item, url: url }
            return
        }
        // Small is enough: the helper counts hues, not details.
        item.grabToImage(result => {
            if (result.saveToFile(root.file))
                analyse.start(url)
        }, Qt.size(48, 48))
    }

    Process {
        id: analyse
        property string url
        function start(url) {
            analyse.url = url
            command = ["sh", "-c", '"$1" --cover "$2"; status=$?; rm -f "$2"; exit $status', "sh", root.helper, root.file]
            running = true
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "")
                    return
                try {
                    const next = Object.assign({}, root.known)
                    next[analyse.url] = JSON.parse(text)
                    root.known = next
                } catch (e) {
                    console.warn("aevum-accent --cover:", e)
                }
            }
        }
        onExited: {
            const next = root.waiting
            root.waiting = null
            if (next)
                Qt.callLater(() => root.request(next.item, next.url))
        }
    }
}
