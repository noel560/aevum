# Run by saturation-proba.sh inside its own D-Bus session and temporary folders.
import os
import subprocess
import sys
import tempfile
import time

repo, work = sys.argv[1], sys.argv[2]
WIDTH, HEIGHT = 1280, 800
failures = []
processes = []


def start(name, *command):
    log = open(f"{work}/{name}.log", "w")
    process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
    processes.append(process)
    return process


def busctl(*args, fds=()):
    return subprocess.run(["busctl", "--user", *args], capture_output=True, text=True, pass_fds=fds)


def ipc(path, *args):
    subprocess.run(["qs", "-p", path, "ipc", "call", *args], capture_output=True, check=True)


def screenshot(x=0, y=0, w=WIDTH, h=HEIGHT):
    """RGB pixel getter of an area of the screen."""
    with tempfile.TemporaryFile() as out:
        reply = busctl("call", "org.kde.KWin", "/org/kde/KWin/ScreenShot2", "org.kde.KWin.ScreenShot2",
                       "CaptureArea", "iiuua{sv}h", str(x), str(y), str(w), str(h),
                       "1", "native-resolution", "b", "true", str(out.fileno()), fds=(out.fileno(),))
        if reply.returncode:
            raise SystemExit(f"screenshot: {reply.stderr}")
        words = reply.stdout.split()
        value = lambda key: int(words[words.index(f'"{key}"') + 2])
        stride, fmt = value("stride"), value("format")
        deadline = time.time() + 5
        while os.fstat(out.fileno()).st_size < stride * h and time.time() < deadline:
            time.sleep(.01)
        out.seek(0)
        data = out.read()
    # QImage: 4-6 are (A)RGB32, stored as BGRA; the others used by KWin are RGBA.
    order = (2, 1, 0) if fmt in (4, 5, 6) else (0, 1, 2)
    return lambda px, py: tuple(data[py * stride + px * 4 + i] for i in order)


def mean(shot, x, y, size=16):
    """Average around a point, evening out the noise of the glass."""
    pixels = [shot(i, j) for i in range(x - size // 2, x + size // 2) for j in range(y - size // 2, y + size // 2)]
    return tuple(round(sum(p[c] for p in pixels) / len(pixels)) for c in range(3))


def saturated(rgb, s):
    luma = .2126 * rgb[0] + .7152 * rgb[1] + .0722 * rgb[2]
    return tuple(max(0, min(255, round(luma + (c - luma) * s))) for c in rgb)


def check(name, measured, expected, tolerance=3):
    ok = all(abs(a - b) <= tolerance for a, b in zip(measured, expected))
    print(f"{'ok  ' if ok else 'HIBA'} {name}: mért {measured}, várt {expected}")
    if not ok:
        failures.append(name)


def confirm(name, ok, detail=""):
    print(f"{'ok  ' if ok else 'HIBA'} {name} {detail}")
    if not ok:
        failures.append(name)


def saturation(value=None):
    args = ["org.aevum.Saturation", "/Saturation", "org.aevum.Saturation"]
    if value is None:
        reply = busctl("call", *args, "saturation")
        return float(reply.stdout.split()[1]) if reply.returncode == 0 else None
    reply = busctl("call", *args, "setSaturation", "d", str(value))
    time.sleep(.4)
    return reply.returncode == 0


def effects(prop):
    return busctl("get-property", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", prop).stdout


# Known colors on a layer below the windows; a panel with the popups' namespace and blur.
SCENE = """
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
ShellRoot {
    id: root
    property color back: "#3c78b4"
    property bool panel: false
    IpcHandler {
        target: "scene"
        function back(value: string): void { root.back = value }
        function panel(on: bool): void { root.panel = on }
    }
    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "desktop"
        color: root.back
        Rectangle { x: 100; y: 100; width: 100; height: 100; color: "#c86432" }
        Rectangle { x: 250; y: 100; width: 100; height: 100; color: "#50a05a" }
        Rectangle { x: 400; y: 100; width: 100; height: 100; color: "#80c82828" }
    }
    PanelWindow {
        id: popup
        visible: root.panel
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "utility"
        color: "transparent"
        mask: Region {}
        BackgroundEffect.blurRegion: Region { item: glass }
        Item {
            id: glass
            x: 600; y: 300; width: 320; height: 220
            // Empty glass on the left, an opaque colored box on the right.
            Rectangle { x: 220; y: 60; width: 80; height: 100; color: "#b45a3c" }
        }
    }
}
"""

FULLSCREEN = """
import QtQuick
import QtQuick.Window
Window { visible: true; visibility: Window.FullScreen; color: "#8c5aa0" }
"""

WINDOW = """
import QtQuick
import QtQuick.Window
Window { visible: true; width: 640; height: 400; title: "%s"; color: "%s" }
"""

for name, content in (("scene", SCENE), ("fullscreen", FULLSCREEN),
                      ("red", WINDOW % ("red", "#b4503c")), ("teal", WINDOW % ("teal", "#3c8c82"))):
    with open(f"{work}/{name}.qml", "w") as f:
        f.write(content)
scene = f"{work}/scene.qml"


def kwin():
    socket = f"aevum-sat-{os.getpid()}"
    process = start("kwin", "kwin_wayland", "--virtual", "--no-lockscreen", "--socket", socket,
                    "--width", str(WIDTH), "--height", str(HEIGHT))
    for _ in range(50):
        if os.path.exists(f"{os.environ['XDG_RUNTIME_DIR']}/{socket}"):
            break
        time.sleep(.1)
    os.environ.update(WAYLAND_DISPLAY=socket, QT_QPA_PLATFORM="wayland")
    time.sleep(2)
    return process


BACK, ORANGE, GREEN, OVER = (60, 120, 180), (200, 100, 50), (80, 160, 90), None
compositor = kwin()
quickshell = start("scene", "quickshell", "-p", scene)
time.sleep(2)

confirm("az effekt betöltött", "aevumsaturation" in effects("loadedEffects"))
confirm("a glass betöltött", '"glass"' in effects("loadedEffects"))
log = open(f"{work}/kwin.log").read()
confirm("a shader lefordult", "failed to compile" not in log and "Error" not in log.replace("kf.", ""))

print("\n100%")
shot = screenshot()
base = {n: mean(shot, x, 150) for n, x in (("narancs", 150), ("zöld", 300), ("áttetsző", 450))}
base["háttér"] = mean(shot, 150, 600)
check("narancs", base["narancs"], ORANGE, 1)
check("háttér", base["háttér"], BACK, 1)
confirm("100%-on az effekt nem aktív", "aevumsaturation" not in effects("activeEffects"))

for value in (1.5, 0.5, 2.0):
    print(f"\n{round(value * 100)}%")
    saturation(value)
    shot = screenshot()
    check("narancs", mean(shot, 150, 150), saturated(ORANGE, value))
    check("zöld", mean(shot, 300, 150), saturated(GREEN, value))
    check("háttér", mean(shot, 150, 600), saturated(BACK, value))
    # Half-transparent over the background: saturated once, the same as saturating the mix.
    check("áttetsző négyzet", mean(shot, 450, 150), saturated(base["áttetsző"], value), 5)
    confirm("az effekt aktív", "aevumsaturation" in effects("activeEffects"))

print("\nglass (egyszeres telítés az elmosott háttéren)")
ipc(scene, "scene", "panel", "true")
time.sleep(.8)
for value in (1.5, 0.6):
    # Reference: at 100% with a background that is already saturated.
    saturation(1.0)
    ipc(scene, "scene", "back", "#%02x%02x%02x" % saturated(BACK, value))
    time.sleep(.5)
    reference = screenshot()
    glass_ref, box_ref = mean(reference, 700, 420), mean(reference, 860, 410)
    ipc(scene, "scene", "back", "#3c78b4")
    saturation(value)
    time.sleep(.3)
    shot = screenshot()
    check(f"üveg {round(value * 100)}%", mean(shot, 700, 420), glass_ref, 4)
    check(f"panel tartalma {round(value * 100)}%", mean(shot, 860, 410), saturated(box_ref, value))
    print(f"     (kétszeres telítés itt {saturated(glass_ref, value)} lenne)")

def frames(x, y):
    values = []
    end = time.time() + .5
    while time.time() < end:
        values.append(mean(screenshot(x - 4, y - 4, 8, 8), 4, 4, 8))
    return values


def animation(label, show):
    ipc(scene, "scene", "panel", "false" if show == "true" else "true")
    time.sleep(.6)
    before = mean(screenshot(), 860, 410)
    toggle = subprocess.Popen(["qs", "-p", scene, "ipc", "call", "scene", "panel", show], stdout=subprocess.DEVNULL)
    values = frames(860, 410)
    toggle.wait()
    time.sleep(.4)
    after = mean(screenshot(), 860, 410)
    # Red (the box) and blue (the background) have to move one way only. Green overshoots a
    # little at any saturation: the glass saturates the backdrop on its own.
    steady = all((y - x) * (after[c] - before[c]) >= -4 * abs(after[c] - before[c])
                 for c in (0, 2) for x, y in zip([v[c] for v in values], [v[c] for v in values][1:]))
    red = [v[0] for v in values]
    between = len({r for r in red if abs(r - before[0]) > 6 and abs(r - after[0]) > 6})
    print("     ", [v for i, v in enumerate(values) if i == 0 or v != values[i - 1]])
    confirm(f"{label}: nincs villanás, áttűnik", steady and between > 0,
            f"({before} → {after}, köztes árnyalat: {between}, képkocka: {len(values)})")


for level in (1.0, 1.5):
    print(f"\nanimáció (aevumpopups), {round(level * 100)}%")
    saturation(level)
    animation("nyitás", "true")
    animation("zárás", "false")

print("\nteljes képernyős ablak")
full = start("fullscreen", "/usr/lib/qt6/bin/qml", f"{work}/fullscreen.qml")
time.sleep(1.5)
check("teljes képernyő 150%", mean(screenshot(), 640, 400), saturated((140, 90, 160), 1.5))
full.terminate()
full.wait()

print("\ntartalom változása telítés alatt")
ipc(scene, "scene", "back", "#646e3c")
time.sleep(.5)
check("új háttérszín", mean(screenshot(), 150, 600), saturated((100, 110, 60), 1.5))
ipc(scene, "scene", "back", "#3c78b4")

print("\nablakváltó (Alt+Tab, valódi billentyűkkel)")
windows = [start(n, "/usr/lib/qt6/bin/qml", f"{work}/{n}.qml") for n in ("red", "teal")]
time.sleep(2)


def switcher_colors(value):
    saturation(value)
    keys = subprocess.Popen([f"{work}/eis-keys", "+56", "+15", "-15", "2500ms", "-56"])
    time.sleep(1.5)
    shot = screenshot()
    keys.wait()
    time.sleep(.6)
    # For looking at it: AEVUM_SAT_SHOTS=folder saves the switcher as a PPM.
    if folder := os.environ.get("AEVUM_SAT_SHOTS"):
        with open(f"{folder}/switcher-{round(value * 100)}.ppm", "wb") as f:
            f.write(b"P6 %d %d 255\n" % (WIDTH, HEIGHT))
            f.write(bytes(c for y in range(HEIGHT) for x in range(WIDTH) for c in shot(x, y)))
    # Pixels close to each window's color, anywhere (the thumbnails and the windows).
    found = {}
    for name, color in (("red", (180, 80, 60)), ("teal", (60, 140, 130))):
        expected, twice = saturated(color, value), saturated(saturated(color, value), value)
        count = lambda c: sum(all(abs(a - b) <= 4 for a, b in zip(shot(x, y), c))
                              for x in range(0, WIDTH, 4) for y in range(0, HEIGHT, 4))
        found[name] = (count(expected), count(twice), count(color))
    return shot, found


_, normal = switcher_colors(1.0)
_, strong = switcher_colors(1.5)
for name in normal:
    once, twice, plain = strong[name]
    confirm(f"{name}: az előnézet és az ablak egyszer telített",
            abs(once - normal[name][0]) <= max(40, normal[name][0] // 10) and twice == 0 and plain == 0,
            f"(100%-on {normal[name][0]} képpont; 150%-on egyszeres {once}, kétszeres {twice}, telítetlen {plain})")
for w in windows:
    w.terminate()
    w.wait()

print("\nérvénytelen értékek")
saturation(1.3)
for bad in (0.0, 0.49, 2.01, 5.0, -1.0, "nan", "inf"):
    confirm(f"{bad} elutasítva", not saturation(bad) and saturation() == 1.3)

print("\nmentés")
time.sleep(.8)
saved = open(f"{work}/cfg/aevum/saturation.conf").read()
confirm("a fájlba került", "saturation=1.3" in saved)
with open(f"{work}/cfg/aevum/saturation.conf", "w") as f:
    f.write("[General]\nsaturation=1.7\n")
busctl("call", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", "reconfigureEffect", "s", "aevumsaturation")
time.sleep(1.5)
confirm("reconfigure újraolvassa", saturation() == 1.7, f"({saturation()})")
saturation(1.4)

quickshell.terminate()
quickshell.wait()
compositor.terminate()
compositor.wait()
with open(f"{work}/cfg/aevum/saturation.conf") as f:
    confirm("leállításkor is mentett", "saturation=1.4" in f.read())
compositor = kwin()
start("scene2", "quickshell", "-p", scene)
time.sleep(.3)
# No D-Bus call before the screenshot: the effect has to read the value itself.
time.sleep(1.5)
check("új KWin, az első képtől 140%", mean(screenshot(), 150, 150), saturated(ORANGE, 1.4))

for p in processes:
    p.terminate()
print(f"\n{len(failures)} hiba" + (": " + ", ".join(failures) if failures else ""))
sys.exit(1 if failures else 0)
