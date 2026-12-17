#!/usr/bin/env python3
"""A dialogs/background.svg előállítása. Futtatás a módosítás után: theme/plasma/generate.py

A Plasma-téma egyetlen eleme az üvegpanel háttere: kilenc szeletből álló lekerekített
téglalap (a „mask-” szeletek adják az elmosott területet), egyenletes hajszálperem és lágy árnyék
(„shadow-” szeletek). A szín a KDE színsémát követi (ViewBackground).
"""
from pathlib import Path

R = 30          # corner radius
MID = 40        # length of the stretchable slices
MARGIN = 12     # inner margin of the panel
SHADOW = 44     # width of the shadow
STEP = 100      # distance of the slices in the file

FILL = 'class="ColorScheme-ViewBackground" fill="currentColor" fill-opacity="0.62"'
# Even hairline in the text color of the scheme (white in dark, dark in light mode).
RIM = 'class="ColorScheme-Text" fill="currentColor" fill-opacity="0.12"'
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


def arc(col, row, r):
    """1 px ring along the corner arc."""
    cx, cy = (r if col == 0 else 0), (r if row == 0 else 0)
    ox, oy = r - cx, r - cy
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
            out.append(f'<path d="{arc(col, row, R)}" {RIM}/>')
    else:
        out.append(f'<rect width="{w}" height="{h}" {attrs}/>')
        if rim and (col, row) != (1, 1):
            if row != 1:
                out.append(f'<rect y="{0 if row == 0 else h - 1}" width="{w}" height="1" {RIM}/>')
            else:
                out.append(f'<rect x="{0 if col == 0 else w - 1}" width="1" height="{h}" {RIM}/>')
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
