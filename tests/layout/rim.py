"""Brightness (0-255 luma) across the edges of the taskbar, the title bar and the Alt+Tab card.
Columns: 2 px outside the edge, then 6 px inwards. "Δ" is the rim: each of the first 3 px inside
less the surface at the 6th. Called by rim.sh: rim.py desktop.png switcher.png x y w h"""
import subprocess
import sys

W, H = 1280, 800


def load(path):
    return subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                          capture_output=True, check=True).stdout


def luma(data, x, y):
    p = (y * W + x) * 3
    return .2126 * data[p] + .7152 * data[p + 1] + .0722 * data[p + 2]


def show(name, data, x, y, dx, dy):
    """(x, y): the first pixel inside the edge; (dx, dy): inwards."""
    v = [luma(data, x + i * dx, y + i * dy) for i in range(-2, 6)]
    print(f"  {name:26}" + " ".join(f"{a:4.0f}" for a in v) + "   Δ " + " ".join(f"{a - v[-1]:+4.0f}" for a in v[2:5]))


desktop, switcher = load(sys.argv[1]), load(sys.argv[2])
x, y, w, h = map(int, sys.argv[3:])
print(sys.argv[1].rsplit("/", 1)[-1])
bar = (10, H - 8 - 48, W - 20, 48)
for name, data, (bx, by, bw, bh), low in (("taskbar", desktop, bar, 24), ("title bar", desktop, (x, y, w, h), 21)):
    for at in (.1, .3, .75):
        show(f"{name} top {at:.0%}", data, bx + int(bw * at), by, 0, 1)
    show(f"{name} left", data, bx, by + low, 1, 0)
    show(f"{name} right", data, bx + bw - 1, by + low, -1, 0)
show("taskbar bottom", desktop, bar[0] + bar[2] // 10, bar[1] + bar[3] - 1, 0, -1)
show("window left (content)", desktop, x, y + h // 2, 1, 0)
show("window bottom (content)", desktop, x + w // 4, y + h - 1, 0, -1)
# One window: a 240 px preview with its caption in the card, centred (theme/switcher).
cw, ch = 284, 234
cx, cy = (W - cw) // 2, (H - ch) // 2
for at in (.2, .75):
    show(f"card top {at:.0%}", switcher, cx + int(cw * at), cy, 0, 1)
show("card left", switcher, cx, cy + ch // 2, 1, 0)
show("card right", switcher, cx + cw - 1, cy + ch // 2, -1, 0)
show("card bottom", switcher, cx + cw // 5, cy + ch - 1, 0, -1)
