"""Backgrounds for readability.sh, as PNGs through ffmpeg: backgrounds.py <folder> <width> <height>"""
import math
import subprocess
import sys

out, W, H = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
STRIPES = [(255, 255, 255), (12, 14, 20), (30, 90, 230), (250, 250, 245), (230, 120, 20), (10, 60, 40)]


def ridge(x, base, *waves):
    return base + sum(a * math.sin(x / p + s) for a, p, s in waves)


def dark(x, y):
    t = y / H
    return (14 + int(14 * t), 18 + int(18 * t), 34 + int(30 * t))


def light(x, y):
    t = y / H
    return (238 - int(14 * t), 242 - int(10 * t), 250 - int(4 * t))


def stripes(x, y):   # as wide as a word
    return STRIPES[x // 40 % 6]


def wide(x, y):      # as wide as a button group, slanted
    return STRIPES[(x + y // 3) // 170 % 6]


def color(x, y):     # saturated fields of middling brightness
    return (int(128 + 127 * math.sin(x / 70)), int(128 + 100 * math.sin(x / 93 + y / 60 + 2)), int(128 + 127 * math.sin(y / 50 - x / 121 + 4)))


def peaks(x, y):     # bright sky and snow with dark rock running through the bar
    v = H - 34 + 26 * math.sin(x / 60) + 14 * math.sin(x / 23 + 1)
    if y < v:
        return (196, 216, 240)
    return (28, 32, 38) if (x // 9 + y // 7) % 5 else (232, 238, 246)


def patch(x, y):     # dark, with a white patch behind the clock
    return (250, 250, 250) if x > W - 190 else dark(x, y)


for f in (dark, light, stripes, wide, color, peaks, patch):
    data = bytearray()
    for y in range(H):
        for x in range(W):
            data += bytes(f(x, y))
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                    "-i", "-", f"{out}/bg-{f.__name__}.png"], input=bytes(data), check=True)
