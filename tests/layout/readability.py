"""WCAG contrast of the taskbar's text and icons from readability.sh's pictures:
readability.py <picture without .png> <width> <height>; also reads <picture>-bare.png and .tsv.
A glyph's pixels are where the two pictures differ; the background is the bare picture there and one
pixel around. The color is the one the shell set (full strength, without antialiasing).
Printed per element: the mean contrast, the worst 2% and the share of the background under 3 and
4.5. For app icons (many colors): the contrast reached by the best quarter of the icon's pixels."""
import subprocess
import sys

name, W, H = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])


def load(path):
    return subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                          capture_output=True, check=True).stdout


LIN = [c / 255 / 12.92 if c / 255 <= .04045 else ((c / 255 + .055) / 1.055) ** 2.4 for c in range(256)]


def lum(r, g, b):
    return .2126 * LIN[r] + .7152 * LIN[g] + .0722 * LIN[b]


def ratio(a, b):
    return (max(a, b) + .05) / (min(a, b) + .05)


full, bare = load(name + ".png"), load(name + "-bare.png")
px = lambda d, x, y: d[(y * W + x) * 3:(y * W + x) * 3 + 3]
worst = {}
print("==", name.rsplit("/", 1)[-1])
for line in open(name + ".tsv"):
    kind, x, y, w, h, dark, color, label = line.rstrip("\n").split("\t")
    x0, y0, x1, y1 = int(float(x)), int(float(y)), int(float(x) + float(w)) + 1, int(float(y) + float(h)) + 1
    x0, y0, x1, y1 = max(x0, 1), max(y0, 1), min(x1, W - 1), min(y1, H - 1)
    # A row of icon drawing often draws a little past its box; the box itself is enough.
    glyph = {(i, j) for j in range(y0, y1) for i in range(x0, x1)
             if max(abs(a - b) for a, b in zip(px(full, i, j), px(bare, i, j))) > 24}
    if len(glyph) < 6:
        print(f"  {kind:5} {label[-28:]:28} (nothing drawn)")
        continue
    if kind == "image":
        r = sorted((ratio(lum(*px(full, i, j)), lum(*px(bare, i, j))) for i, j in glyph), reverse=True)
        print(f"  image {label[-28:]:28} best quarter {r[len(r) // 4]:5.2f}")
        worst.setdefault("image", []).append(r[len(r) // 4])
        continue
    around = {(i + a, j + b) for i, j in glyph for a in (-1, 0, 1) for b in (-1, 0, 1)}
    c = color.lstrip("#")
    text = lum(int(c[-6:-4], 16), int(c[-4:-2], 16), int(c[-2:], 16))
    r = sorted(ratio(text, lum(*px(bare, i, j))) for i, j in around if 0 <= i < W and 0 <= j < H)
    low, mean = r[len(r) // 50], sum(r) / len(r)
    n3, n45 = sum(v < 3 for v in r) / len(r), sum(v < 4.5 for v in r) / len(r)
    print(f"  {kind:5} {label[-28:]:28} {'dark ' if dark == '1' else 'light'} mean {mean:5.2f}  worst 2% {low:5.2f}  <3 {n3:4.0%}  <4.5 {n45:4.0%}")
    worst.setdefault(kind, []).append(low)
    worst.setdefault(kind + " mean", []).append(mean)
print("  -> " + "  ".join(f"{k} {min(v):.2f}" for k, v in worst.items()))
