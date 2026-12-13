import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Which application opens what. The choices are the apps whose .desktop entry lists the type;
// read and written with xdg-mime (~/.config/mimeapps.list, shared with the Plasma session).
Page {
    id: page

    targets: ({ defaults: section })

    // types: the first one decides which apps can be chosen and which is shown as the default;
    // the rest are set along with it where the app knows them. any: an app knowing any of them.
    readonly property var kinds: [
        { id: "web", name: Tr.i18n("Web pages"), types: ["x-scheme-handler/http", "x-scheme-handler/https", "text/html"] },
        { id: "mail", name: Tr.i18n("Email"), types: ["x-scheme-handler/mailto"] },
        { id: "images", name: Tr.i18nc("default application for", "Pictures"),
          types: ["image/jpeg", "image/png", "image/gif", "image/webp", "image/bmp", "image/tiff"], any: true },
        { id: "media", name: Tr.i18n("Videos and music"), any: true,
          types: ["video/mp4", "video/x-matroska", "video/webm", "video/x-msvideo", "video/quicktime",
                  "audio/mpeg", "audio/flac", "audio/ogg", "audio/mp4", "audio/x-wav"] },
        { id: "pdf", name: Tr.i18n("PDF files"), types: ["application/pdf"] }
    ]

    property var mimes: ({})       // desktop entry id → its types
    property var defaults: ({})    // kind id → desktop entry id

    function choices(kind) {
        const wanted = kind.any ? kind.types : [kind.types[0]]
        return Apps.list.filter(e => wanted.some(t => mimes[e.id]?.includes(t)))
    }
    function choose(kind, id) {
        writer.command = ["xdg-mime", "default", id + ".desktop"].concat(kind.types.filter(t => mimes[id].includes(t)))
        writer.running = true
    }

    function reload() {
        // Not there yet right after Settings has started; asked again when it arrives.
        if (!Apps.list.length)
            return
        const args = []
        for (const kind of kinds)
            args.push(kind.id, kind.types.join(" "))
        loader.command = ["sh", "-c",
            'dirs="${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"; '
            + 'for id in $1; do IFS=:; for d in $dirs; do f="$d/applications/$id.desktop"; '
            + 'if [ -e "$f" ]; then echo "app $id $(sed -n "s/^MimeType=//p" "$f" | head -n1)"; break; fi; done; unset IFS; done; '
            // The default of a kind: of its first type that has one.
            + 'shift; while [ $# -ge 2 ]; do for t in $2; do d=$(xdg-mime query default "$t"); '
            + '[ -n "$d" ] && { echo "default $1 $d"; break; }; done; shift 2; done',
            "sh", Apps.list.map(e => e.id).join(" ")].concat(args)
        loader.running = true
    }
    onVisibleChanged: if (visible) reload()
    readonly property var apps: Apps.list
    onAppsChanged: if (visible) reload()

    Process { id: writer; onExited: page.reload() }
    Process {
        id: loader
        stdout: StdioCollector {
            onStreamFinished: {
                const mimes = {}, defaults = {}
                for (const line of text.split("\n")) {
                    const [what, id, value] = line.split(" ")
                    if (what === "app")
                        mimes[id] = (value ?? "").split(";").filter(t => t)
                    else if (what === "default")
                        defaults[id] = value.replace(/\.desktop$/, "")
                }
                page.mimes = mimes
                page.defaults = defaults
            }
        }
    }

    Section {
        id: section
        width: parent.width
        note: Tr.i18n("These apply to the Plasma session too.")

        Card {
            width: parent.width

            Repeater {
                model: page.kinds

                PickerRow {
                    required property var modelData
                    readonly property var apps: page.choices(modelData)
                    visible: apps.length > 0
                    text: modelData.name
                    options: apps.map(e => ({ value: e.id, label: Apps.nameOf(e) }))
                    value: page.defaults[modelData.id] ?? ""
                    placeholder: Apps.appName(page.defaults[modelData.id]) || Tr.i18n("Not chosen")
                    onPicked: id => page.choose(modelData, id)
                    onExpanded: item => page.show(item)
                }
            }
        }
    }
}
