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

    // item: a MediaArt. Only once it draws url: asked while the old picture or the fallback
    // tile still shows, the helper would see gray and the cover would keep no color.
    function request(item, url) {
        if (!url || known[url] !== undefined || item.shown !== url || !item.Window.window)
            return
        if (analyse.url !== "") {
            if (analyse.url !== url)
                waiting = { item: item, url: url }
            return
        }
        analyse.url = url
        const changes = item.changes
        // 96 px like the wallpaper's copy: enough for hues and the mean color.
        const asked = item.grabToImage(result => {
            // Drawn something else meanwhile: not this cover's color.
            if (item.shown === url && item.changes === changes && result.saveToFile(root.file)) {
                analyse.start(url)
            } else {
                root.next()
                // Still this cover, drawn anew: once more.
                Qt.callLater(() => root.request(item, url))
            }
        }, Qt.size(96, 96))
        if (!asked)
            analyse.url = ""
    }
    function next() {
        analyse.url = ""
        const queued = root.waiting
        root.waiting = null
        if (queued)
            Qt.callLater(() => root.request(queued.item, queued.url))
    }

    Process {
        id: analyse
        // Being looked at (also while grabbing); read: the one whose answer comes.
        property string url
        property string read
        function start(url) {
            read = url
            command = ["sh", "-c", '"$1" --cover "$2"; status=$?; rm -f "$2"; exit $status', "sh", root.helper, root.file]
            running = true
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "")
                    return
                try {
                    const next = Object.assign({}, root.known)
                    next[analyse.read] = JSON.parse(text)
                    root.known = next
                } catch (e) {
                    console.warn("aevum-accent --cover:", e)
                }
            }
        }
        onExited: root.next()
    }
}
