# Aevum rendszerhangok

A hangfájlok nincsenek a repóban: a rendszer csomagjaiból jönnek (`install-dev.sh`), módosítás nélkül.
A shell a `shell/Sounds.qml`-ből játssza le őket. Ez az alapkészlet: a Gépházban más telepített vagy hozzáadott
hangtéma is választható, és ami abból hiányzik, innen jön.

## Ocean (`ocean-sound-theme`)

- Szerző: **Guilherme Marçal Silva**, a KDE Plasma hangkészlete
- Licenc: a hangfájlok mellett **CC BY-SA 4.0** (`LICENSE`); a csomag adatai LGPL-2.0-or-later-t írnak
- Használt hangok: `message-new-instant` (értesítés), `dialog-warning` (sürgős értesítés),
  `audio-volume-change` (hangerő)

## freedesktop (`sound-theme-freedesktop`)

Az Oceanben nincs fényképezőgép-hang, ezért a hangtéma-specifikáció tartalékából jön:

- `camera-shutter` (képernyőkép): freesound user **horsthorstensen**,
  <http://www.freesound.org/samplesViewSingle.php?id=72714>, CC BY-SA (a szerző engedélyével
  újralicencelve; `/usr/share/licenses/sound-theme-freedesktop/CREDITS`)

Köszönet a szerzőknek.

## In English

System sounds come unmodified from the distribution packages: the Ocean theme by Guilherme Marçal
Silva (CC BY-SA 4.0) and, for the screenshot shutter, the freedesktop sound theme's camera-shutter
by horsthorstensen (CC BY-SA).
