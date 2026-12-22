#!/usr/bin/env python3
"""A dialogs/background.svg előállítása. Futtatás a módosítás után: theme/plasma/generate.py

A Plasma-téma egyetlen eleme az üvegpanel háttere: kilenc szeletből álló lekerekített
téglalap (a „mask-” szeletek adják az elmosott területet), az üvegpanelek pereme (1 px-es él és
3 px-es fény) és lágy árnyék („shadow-” szeletek). A szín a KDE színsémát követi (ViewBackground).
"""
from math import cos, hypot, pi, sin
from pathlib import Path

R = 30          # corner radius
MID = 40        # length of the stretchable slices
MARGIN = 12     # inner margin of the panel
SHADOW = 44     # width of the shadow
STEP = 100      # distance of the slices in the file

FILL = 'class="ColorScheme-ViewBackground" fill="currentColor" fill-opacity="0.62"'
# The rim of the glass panels (session/glass/liquid-material.patch; change them together): a faint
# 1 px edge in the text color of the scheme (white in dark, dark in light mode; matHairline, half
# of its strength at the middle of the pixel) and over it the light of edgeSpec, 3 px deep and
# strongest towards the top left. The corner light, which follows Glass outline, is drawn by the
# window switcher itself (theme/switcher): an SVG cannot read the setting.
HAIRLINE = 'class="ColorScheme-Text" fill="currentColor" fill-opacity="0.043"'
LIGHT = "#fffaf0"
NAMES = [["topleft", "top", "topright"],
         ["left", "center", "right"],
         ["bottomleft", "bottom", "bottomright"]]


def size(i):
    return MID if i == 1 else R


def corner(col, row, r):
    """Quarter disc in the R×R slice."""
    x = 0 if col == 0 else r
    y = 0 if row == 0 else r
    sweep = 1 if (col == 0) == (row == 0) else 0
    cx, cy = r - x, r - y
    return f"M{cx} {cy}L{x} {cy}A{r} {r} 0 0 {sweep} {cx} {y}Z"


def lip(depth, nx, ny):
    """edgeSpec at this depth, with the outward normal (y up)."""
    t = depth / 3
    facing = .35 + .65 * ((nx * -.45 + ny * .9) / hypot(.45, .9) * .5 + .5)
    return round((1 - t * t * (3 - 2 * t)) * facing * .25, 4)


def corner_light(col, row, depth):
    """Gradient of the light along the corner arc, from the horizontal side to the vertical one."""
    sx, sy = (-1 if col == 0 else 1), (1 if row == 0 else -1)
    cx, cy = (R if col == 0 else 0), (R if row == 0 else 0)
    gid = f"l{col}{row}{depth}"
    stops = []
    for i in range(9):
        a = i / 8 * pi / 2
        # Where this point of the arc falls on the chord between the two ends.
        at = (1 + sin(a) - cos(a)) / 2
        stops.append(f'<stop offset="{at:.4f}" stop-color="{LIGHT}" '
                     f'stop-opacity="{lip(depth + .5, sx * sin(a), sy * cos(a))}"/>')
    return gid, (f'<linearGradient id="{gid}" gradientUnits="userSpaceOnUse" x1="{cx}" y1="{cy - sy * R}" '
                 f'x2="{cx + sx * R}" y2="{cy}">{"".join(stops)}</linearGradient>')


def rim_corner(col, row):
    out = [f'<path d="{arc(col, row, R)}" {HAIRLINE}/>']
    for depth in range(3):
        gid, gradient = corner_light(col, row, depth)
        out.append(f'{gradient}<path d="{arc(col, row, R, depth)}" fill="url(#{gid})"/>')
    return out


def rim_side(col, row):
    def band(depth, attrs):
        if row != 1:
            return f'<rect y="{depth if row == 0 else size(row) - 1 - depth}" width="{size(col)}" height="1" {attrs}/>'
        return f'<rect x="{depth if col == 0 else size(col) - 1 - depth}" width="1" height="{size(row)}" {attrs}/>'
    return [band(0, HAIRLINE)] + [
        band(depth, f'fill="{LIGHT}" fill-opacity="{lip(depth + .5, col - 1, 1 - row)}"') for depth in range(3)]


def arc(col, row, r, depth=0):
    """1 px ring along the corner arc, this many pixels in from the edge."""
    cx, cy = (r if col == 0 else 0), (r if row == 0 else 0)
    r -= depth
    ox, oy = (cx + r if cx == 0 else cx - r), (cy + r if cy == 0 else cy - r)
    ix = cx + (1 if ox > cx else -1) * (r - 1)
    iy = cy + (1 if oy > cy else -1) * (r - 1)
    sweep = 1 if (col == 0) == (row == 0) else 0
    return (f"M{ox} {cy}A{r} {r} 0 0 {sweep} {cx} {oy}"
            f"L{cx} {iy}A{r - 1} {r - 1} 0 0 {1 - sweep} {ix} {cy}Z")


def piece(col, row, prefix, x0, y0, attrs, rim):
    w, h = size(col), size(row)
    out = [f'<g id="{prefix}{NAMES[row][col]}" transform="translate({x0 + col * STEP} {y0 + row * STEP})">',
           f'<rect width="{w}" height="{h}" fill="#000" fill-opacity="0"/>']
    if col != 1 and row != 1:
        out.append(f'<path d="{corner(col, row, R)}" {attrs}/>')
        if rim:
            out += rim_corner(col, row)
    else:
        out.append(f'<rect width="{w}" height="{h}" {attrs}/>')
        if rim and (col, row) != (1, 1):
            out += rim_side(col, row)
    out.append("</g>")
    return "".join(out)


def shadow(col, row, y0):
    """Árnyékszelet. A sarokszelet R-rel benyúlik a panel alá, és az ívet követi, hogy a
    lekerekítés mellett ne maradjon árnyék nélküli ék."""
    is_corner = col != 1 and row != 1
    big = SHADOW + R
    w = big if is_corner else (MID if col == 1 else SHADOW)
    h = big if is_corner else (MID if row == 1 else SHADOW)
    fade = [(0, .2), (.4, .08), (.75, .02), (1, 0)]
    gid = f"s{col}{row}"
    if is_corner:
        grad = (f'<radialGradient id="{gid}" gradientUnits="userSpaceOnUse" r="{big}" '
                f'cx="{big if col == 0 else 0}" cy="{big if row == 0 else 0}">')
        end = "</radialGradient>"
        # Transparent inside the arc so it does not darken the glass.
        inner = (R - .5) / big
        stops = [(0, 0), (round(inner, 4), 0)]
        stops += [(round((R + o * SHADOW) / big, 4), a) for o, a in fade]
    else:
        x1 = x2 = y1 = y2 = 0
        if row == 1:
            x1, x2 = (SHADOW, 0) if col == 0 else (0, SHADOW)
        else:
            y1, y2 = (SHADOW, 0) if row == 0 else (0, SHADOW)
        grad = (f'<linearGradient id="{gid}" gradientUnits="userSpaceOnUse" '
                f'x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">')
        end = "</linearGradient>"
        stops = fade
    stops = "".join(f'<stop offset="{o}" stop-color="#0a1440" stop-opacity="{a}"/>' for o, a in stops)
    # Gradient coordinates are meant in the group's own space.
    return (f'{grad}{stops}{end}<g id="shadow-{NAMES[row][col]}" '
            f'transform="translate({col * STEP} {y0 + row * STEP})">'
            f'<rect width="{w}" height="{h}" fill="url(#{gid})"/></g>')


def build():
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="300" height="1200">',
             '<style type="text/css" id="current-color-scheme">'
             '.ColorScheme-ViewBackground{color:#ffffff}.ColorScheme-Text{color:#121a2b}</style>']
    for row in range(3):
        for col in range(3):
            parts.append(piece(col, row, "", 0, 0, FILL, True))
            parts.append(piece(col, row, "mask-", 0, 300, 'fill="#000000"', False))
            if (col, row) != (1, 1):
                parts.append(shadow(col, row, 600))
    for i, side in enumerate(("top", "bottom", "left", "right")):
        for prefix, value, y in (("", MARGIN, 900), ("shadow-", SHADOW, 1000)):
            w, h = (value, 2) if side in ("left", "right") else (2, value)
            parts.append(f'<rect id="{prefix}hint-{side}-margin" x="{i * 60}" y="{y}" '
                         f'width="{w}" height="{h}" fill="#ff00ff"/>')
    parts.append("</svg>")
    return "\n".join(parts) + "\n"


Path(__file__).with_name("dialogs").joinpath("background.svg").write_text(build())
