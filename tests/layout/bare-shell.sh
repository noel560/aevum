#!/bin/bash
# Copies shell/ into a folder and adds what readability.sh needs to it: an IPC target "bare" that
# hides the text and icons of the taskbar (so the glass right behind them can be read from a
# screenshot) and lists where they are. The shell in the repo has no such switch.
#   bare-shell.sh <folder>
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
to="$1"
[ ! -e "$to" ] || { echo "$to already exists" >&2; exit 1; }
# -L: shell/wallpapers is a link out of the folder.
cp -rL "$repo/shell" "$to"

cat >"$to/Bare.qml" <<'QML'
pragma Singleton
import QtQuick
import Quickshell
Singleton { property bool on: false }
QML
# Where a Halo holds the text, only the text is left out of the picture: the halo counts as background.
sed -i -e 's/layer.enabled: strain > .02/layer.enabled: Bare.on || strain > .02/' \
    -e 's/readonly property real strength:/readonly property real ink: Bare.on ? 0 : 1\n        &/' "$to/Halo.qml"
sed -i -e 's/^    float strength;.*/&\n    float ink;/' \
    -e 's/fragColor = (content + \(.*\) \* (1.0 - content.a))/fragColor = (content * ink + \1 * (1.0 - content.a * ink))/' "$to/shaders/halo.frag"
grep -q 'content \* ink' "$to/shaders/halo.frag"
/usr/lib/qt6/bin/qsb --qt6 -o "$to/shaders/halo.frag.qsb" "$to/shaders/halo.frag"
sed -i -e 's/opacity: root.dimmed ? .6 : 1/opacity: Bare.on ? 0 : root.dimmed ? .6 : 1/' \
    -e 's/color: root.active ? Theme.accent : palette.placeholderText/color: Bare.on ? "transparent" : root.active ? Theme.accent : palette.placeholderText/' "$to/TaskButton.qml"
python3 - "$to/Taskbar.qml" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace("import Quickshell.Wayland\n", "import Quickshell.Wayland\nimport Quickshell.Io\n", 1)
mark = "                Glass {\n                    id: bar\n"
assert mark in s
s = s.replace(mark, """                IpcHandler {
                    target: "bare"
                    function on(value: bool): void { Bare.on = value }
                    // One line each: kind, x, y, width, height (on the screen), dark glass, color, label.
                    function boxes(): string {
                        const out = []
                        const walk = (it, dark) => {
                            if (!it.visible || it.width <= 0) return
                            const type = String(it).split("(")[0].split("_")[0]
                            const p = it.mapToItem(null, 0, 0)
                            const x = p.x + (root.edge === "right" ? root.screen.width - root.width : 0)
                            const y = p.y + (root.edge === "bottom" ? root.screen.height - root.height : 0)
                            const kind = type === "QQuickText" ? "text" : type === "Icon" ? "icon" : type === "QQuickImage" ? "image" : ""
                            if (kind)
                                out.push([kind, x, y, it.width, it.height, dark ? 1 : 0, it.color ?? "-", it.text || it.source || "-"].join("\\t"))
                            for (const c of it.children) walk(c, dark)
                        }
                        walk(bar, bar.dark)
                        return out.join("\\n")
                    }
                }

""" + mark, 1)
open(p, "w").write(s)
PY
