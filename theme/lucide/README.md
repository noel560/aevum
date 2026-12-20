# A shell ikonjai: Lucide

A shell, a Gépház, a Fájlok, a Terminál, a fájlválasztó, a zárképernyő és a bejelentkező saját jelei
(gombok, menük, oldalsávok, csempék) a **Lucide** ikonkészletből vannak.

- Szerzők: **Lucide Icons and Contributors**, egyes jelek a **Feather** projektből (Cole Bemis)
- Forrás: <https://lucide.dev>, <https://github.com/lucide-icons/lucide>
- Csomag: `lucide-static` 1.94.0 (npm, sha512 a `fetch.sh`-ban)
- Licenc: **ISC**, a Featherből származó jelekre **MIT** (`LICENSE`)

Köszönet a szerzőknek a munkájukért.

## Hogyan kerül a shellbe

- `icons.txt`: a használt jelek neve. Új jelnél ide kell felvenni, majd `./fetch.sh` (letölti a
  rögzített csomagot, ellenőrzi, a jeleket a `svg/` mappába másolja, és megírja a `shell/Icons.qml`-t).
- `generate.py`: az SVG-elemekből (path, circle, rect, line, polyline, ellipse) egy útvonalat
  készít a 24×24-es nézetben; a `shell/Icons.qml` generált, kézzel ne módosítsd.
- Rajzolás: `shell/Icon.qml`, egy vonalvastagsággal (`Theme.iconStroke`, 1,75; a Lucide alapja
  2), kitöltés nélkül. Az appok ikonjai (Colloid) nem ebből jönnek.
- A zárképernyő és a bejelentkező nem látja a shellt: a `theme/` alatti `Glyph`-ek útvonala a
  `shell/Icons.qml` másolata.

Miért nem Phosphor: a „regular” SVG-i kitöltött körvonalak (a vonal már alakzattá van alakítva),
így a vastagság nem állítható egy konstansból, és nem igazítható egész eszközpixelre.

Apple-eredetű jel (`command` ⌘, `apple`) nem használható; a Billentyűparancsok oldal jele ezért
`keyboard`.
