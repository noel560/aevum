# Aevum ikontéma

Az Aevum munkamenet ikonjai a **Colloid icon theme** módosított változata.

- Szerző: **Vince Liuice (vinceliuice)**
- Forrás: <https://github.com/vinceliuice/Colloid-icon-theme>
- Licenc: **GNU GPL v3** (`LICENSE`)

Köszönet a szerzőnek a munkájáért.

## Módosítások

A téma neve **Aevum-Icons** (`-Light`, `-Dark`), hogy a `/usr/share/icons`-ban ne ütközzön egy Colloid-csomaggal.

A téma nincs a repóban: a `session/build-icons.sh` egy rögzített commitból építi (`-p`), a
módosítások ebben a szkriptben olvashatók.

- Kikerültek az Apple-logót, az App Store jelét és az Apple ikonjait, eszközeit másoló rajzok
  (a `-p` csak a „start-here” ikont cseréli). Helyettük másik Colloid-, illetve Breeze-ikon
  látszik.
- A billentyűzetet ⌘ jellel jelölő ikonokon saját billentyűzetrajz (`keyboard.path`) van; a
  billentyűzet-akkumulátor ikonjai helyett a Breeze-éi látszanak.
- A beállítások fogaskereke helyett saját rajz (`gear.path`) van.
- A macOS-ét másoló nagy kuka helyett saját: üresen a dokkon is látható rajz
  (`shell/icons/trash.svg`), teli állapotban `trash-full.svg`.
- A szövegszerkesztő ikonján (a TextEdit mása) saját lap (`text-editor.path`) van.
- A fix szürke jelképes ikonok a színsémát követik, hogy sötét módban is látszódjanak.

## Commit frissítésekor

Az új rajzokat végig kell nézni (nagyban is: a monitorokon apró logók vannak), mert a törlési
lista nevek szerint megy. A szkript hibával áll le, ha egy listázott fájl eltűnt.

## In English

Modified version of the Colloid icon theme by Vince Liuice, GNU GPL v3, renamed to Aevum-Icons. Removed the Apple logo,
the App Store sign, copies of Apple's icons and the command key sign; replaced the
settings gear, the trash can and the text editor's sheet with a pen; made the fixed gray symbolic icons follow the
color scheme.
