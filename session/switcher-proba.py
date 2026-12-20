# Run by switcher-proba.sh inside its own D-Bus session and temporary folders.
import os
import subprocess
import sys
import threading
import time

repo, work, out = sys.argv[1], sys.argv[2], sys.argv[3]
WIDTH, HEIGHT = 1280, 800
# Card of the switcher (two windows): about 520 x 240 in the middle. The probes are far from
# it, on the plain background, at different distances from the center: a layer growing from
# the center reaches the inner ones first.
PROBES = [(40, 40), (1240, 40), (40, 760), (1240, 760),          # corners
          (240, 400), (1040, 400), (640, 120), (640, 690),       # middle distance
          (300, 250), (980, 560)]                                # near the card
failures = []
processes = []


def start(name, *command):
    log = open(f"{work}/{name}.log", "w")
    process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
    processes.append(process)
    return process


def busctl(*args, fds=()):
    return subprocess.run(["busctl", "--user", *args], capture_output=True, text=True, pass_fds=fds)


def confirm(name, ok, detail=""):
    print(f"{'ok  ' if ok else 'HIBA'} {name} {detail}")
    if not ok:
        failures.append(name)


def screenshot():
    """Raw frame of the whole screen: (bytes, stride, channel order)."""
    r, w = os.pipe()
    reply = subprocess.Popen(["busctl", "--user", "call", "org.kde.KWin", "/org/kde/KWin/ScreenShot2",
                              "org.kde.KWin.ScreenShot2", "CaptureArea", "iiuua{sv}h", "0", "0",
                              str(WIDTH), str(HEIGHT), "1", "native-resolution", "b", "true", str(w)],
                             stdout=subprocess.PIPE, text=True, pass_fds=(w,))
    os.close(w)
    data = b""
    with os.fdopen(r, "rb") as f:
        while chunk := f.read(1 << 20):
            data += chunk
    words = reply.communicate()[0].split()
    value = lambda key: int(words[words.index(f'"{key}"') + 2])
    stride, fmt = value("stride"), value("format")
    # QImage: 4-6 are (A)RGB32, stored as BGRA; the others used by KWin are RGBA.
    return data, stride, (2, 1, 0) if fmt in (4, 5, 6) else (0, 1, 2)


def luma(frame, x, y, size=8):
    data, stride, order = frame
    total = 0
    for j in range(y - size // 2, y + size // 2):
        for i in range(x - size // 2, x + size // 2):
            p = j * stride + i * 4
            total += .2126 * data[p + order[0]] + .7152 * data[p + order[1]] + .0722 * data[p + order[2]]
    return total / size / size


def save(frame, path):
    data, stride, order = frame
    rgb = bytearray(WIDTH * HEIGHT * 3)
    for y in range(HEIGHT):
        row = data[y * stride:y * stride + WIDTH * 4]
        for c in range(3):
            rgb[y * WIDTH * 3 + c:(y + 1) * WIDTH * 3:3] = row[order[c]::4]
    with open(path, "wb") as f:
        f.write(b"P6 %d %d 255\n" % (WIDTH, HEIGHT) + bytes(rgb))


def active_effects():
    reply = busctl("get-property", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", "activeEffects")
    return set(word.strip('"') for word in reply.stdout.split()[2:])


# Plain blue-gray background (the probes measure on it) with a few sharp stripes, so that
# blur and scaling are visible on the frames.
SCENE = """
import QtQuick
import Quickshell
import Quickshell.Wayland
ShellRoot {
    PanelWindow {
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "desktop"
        color: "#6c8cb0"
        Repeater {
            model: 16
            Rectangle { required property int index; x: 0; y: 140 + index * 34; width: 1280; height: 6
                color: index % 2 ? "#f0f0f0" : "#202830" }
        }
    }
}
"""
WINDOW = """
import QtQuick
import QtQuick.Window
Window { visible: true; width: 300; height: 200; title: "%s"; color: "%s"
    Rectangle { anchors.centerIn: parent; width: 120; height: 80; color: "white" } }
"""
for name, content in (("scene", SCENE), ("red", WINDOW % ("red", "#b4503c")), ("teal", WINDOW % ("teal", "#3c8c82"))):
    with open(f"{work}/{name}.qml", "w") as f:
        f.write(content)

socket = f"aevum-sw-{os.getpid()}"
start("kwin", "kwin_wayland", "--virtual", "--no-lockscreen", "--socket", socket,
      "--width", str(WIDTH), "--height", str(HEIGHT))
for _ in range(50):
    if os.path.exists(f"{os.environ['XDG_RUNTIME_DIR']}/{socket}"):
        break
    time.sleep(.1)
os.environ.update(WAYLAND_DISPLAY=socket, QT_QPA_PLATFORM="wayland")
time.sleep(2)
start("scene", "quickshell", "-p", f"{work}/scene.qml")
time.sleep(1)
# The windows go to the screen corners (KWin places them by itself, which could put one on a probe).
for name in ("red", "teal"):
    start(name, "/usr/lib/qt6/bin/qml", f"{work}/{name}.qml")
    time.sleep(1.5)
loaded = busctl("get-property", "org.kde.KWin", "/Effects", "org.kde.kwin.Effects", "loadedEffects").stdout
print("betöltött effektek:", loaded.split(" ", 2)[-1].strip())
confirm("a glass betöltött", '"glass"' in loaded)


def run(mode):
    subprocess.run(["plasma-apply-colorscheme", "BreezeDark" if mode == "dark" else "BreezeLight"],
                   capture_output=True)
    time.sleep(1.5)
    folder = f"{out}/{mode}"
    os.makedirs(folder, exist_ok=True)
    base = screenshot()
    seen, stop = {}, threading.Event()

    def poll():
        while not stop.is_set():
            now = time.time()
            for e in active_effects():
                seen.setdefault(e, now)
            time.sleep(.01)

    poller = threading.Thread(target=poll)
    poller.start()
    t0 = time.time()
    # Alt down, Tab tap, hold for 1.2 s, Alt up: the switcher opens, then closes.
    keys = subprocess.Popen([f"{work}/eis-keys", "+56", "+15", "-15", "1200ms", "-56"])
    frames = []
    while time.time() - t0 < 2.4:
        frames.append((time.time() - t0, screenshot()))
    keys.wait()
    stop.set()
    poller.join()
    time.sleep(.5)
    end = screenshot()

    worst, uneven = 0, []
    for i, (t, frame) in enumerate(frames):
        save(frame, f"{folder}/{i:03d}.ppm")
        # Change against the frame before the switcher, per probe.
        ratios = [luma(frame, x, y) / max(1, luma(base, x, y)) for x, y in PROBES]
        spread = max(ratios) - min(ratios)
        worst = max(worst, spread)
        if spread > .04:
            uneven.append(f"{i}@{t:.2f}s")
        print(f"  {mode} {i:03d} {t:5.2f}s  " + " ".join(f"{r:.2f}" for r in ratios) + f"   eltérés {spread:.3f}")
    # Back to the start after closing (the active window changes, the background must not).
    after = [luma(end, x, y) / max(1, luma(base, x, y)) for x, y in PROBES]
    builtin = sorted(e for e in seen if e in ("scale", "fade", "glide", "fadingpopups", "squash", "maximize",
                                                "dialogparent", "dimscreen", "windowaperture"))
    print(f"  {mode} aktív effektek közben: {sorted(seen)}")
    confirm(f"{mode}: a háttér egyenletesen változik (nincs növekvő vagy villanó réteg)", not uneven,
            f"(legnagyobb eltérés a mérőpontok között {worst:.3f}; egyenetlen kockák: {' '.join(uneven) or '-'})")
    confirm(f"{mode}: beépített ablakanimáció nem fut", not builtin, f"({' '.join(builtin) or '-'})")
    confirm(f"{mode}: zárás után a háttér a régi", all(abs(r - 1) < .03 for r in after),
            "(" + " ".join(f"{r:.2f}" for r in after) + ")")
    # Contact sheet for looking at it.
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-framerate", "1", "-pattern_type", "glob",
                    "-i", f"{folder}/*.ppm", "-vf",
                    "scale=iw/4:ih/4,drawtext=text='%{frame_num}':x=4:y=4:fontsize=14:fontcolor=yellow:box=1:boxcolor=black,"
                    f"tile=8x{(len(frames) + 7) // 8}", "-frames:v", "1", f"{out}/{mode}.png"])
    for i in range(len(frames)):
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", f"{folder}/{i:03d}.ppm", f"{folder}/{i:03d}.png"])
        os.remove(f"{folder}/{i:03d}.ppm")


for mode in ("dark", "light"):
    print(f"\n{mode}")
    run(mode)

for p in processes:
    p.terminate()
subprocess.run(["cp", f"{work}/kwin.log", f"{out}/kwin.log"])
print(f"\nKépek: {out} (dark.png, light.png, a kockák a dark/ és light/ mappában, kwin.log)")
print("Rendben." if not failures else f"Hibák: {len(failures)}")
sys.exit(1 if failures else 0)
