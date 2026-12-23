# Szövegszerkesztő

## Döntések és leírás
- Szövegszerkesztő (`shell/editor.qml`, `shell/editor/`; a KWrite helyett; a terv `design/editor.html` B változata): ablakonként külön Quickshell-folyamat (`org.aevum.editor`), indítás `aevum-editor window [fájl…]` (`tools/editor`; `AEVUM_EDITOR_FILES` soronként). `AppWindow` oldalsáv nélkül: Új, Megnyitás (legutóbbiak és „Másik fájl…”), középen a név és a mappa, jobbra Mentés / Mentve / Csak olvasható, keresés, ⋯; lapok két szövegtől; alul szó- és karakterszám, kódnál a nyelv és a sor.
  - Fájlok csak a segéden át (`read`, `write`, `watch`). Szabályok, amiken nem lazítunk:
    - a mentés ideiglenes fájlba ír, lemezre írja, és átnevezi; jogok, csoport, xattr megmarad, a link link marad; más tulajdonosnál, hardlinknél, vagy ha a mappába nem lehet írni (kio-fuse átnevezés sem), helyben ír, a régi tartalom memóriában, hibánál visszaírja;
    - a `write` megkapja a beolvasáskori bélyeget: ha a fájl közben megváltozott, nem ír (`changed`); új néven (`new`) meglévőt csak megerősítés után ír felül (`any`);
    - a szöveg a stdin-en jön, a bájtszám argumentum: csonka bemenetből nem ment;
    - kódolás (UTF-8, UTF-16 BOM-mal, egyébként Windows-1250), BOM és sorvég (LF, CRLF, CR) megmarad; vegyes sorvég mentéskor a többségire áll át;
    - NUL bájtos és 4 MB-nál nagyobb fájlt nem nyit meg.
  - A szöveget `Doc.content()` olvassa (kijelölés + `cursorSelection.text`), nem a `TextEdit.text`: az a nem törhető szóközt sima szóközre cseréli. Egy lépésben visszavonható módosítás: `Doc.replaceRange` (`cursorSelection.text =`). Mentetlen: `textDocument.modified`.
  - Ha más program átírja: módosítás nélkül magától betölti (visszavonható), különben sáv („Keep mine” / „Load the new one”). Törölt fájl: sáv, a Mentés újra létrehozza.
  - Kód vagy próza (`editor.js` `isCode`): ha a KSyntaxHighlighting ismeri a fájlnevet (Markdown kivételével), vagy `#!`, vagy `/etc/`: írógépbetű, színezés, sorszámok, sortörés és helyesírás nélkül. Modulok: `org.kde.syntaxhighlighting`, `org.kde.sonnet` (`SyntaxColors.qml`, `Spelling.qml`, `Definitions.qml`, `Qt.createComponent`-tel: hiányzó modulnál csak az a funkció marad ki). Szótár: `hunspell-hu` és `hunspell-en_us`, egy szöveghez egy: a nyelvét a gyakori angol és magyar szavak döntik el (`editor.js` `dictionary`), ennek híján a magyar ékezetek, végül a rendszer nyelve. Kevert nyelvű szövegben a másik nyelv szavai hibásnak látszanak.
  - Beállítások: `~/.config/aevum/editor.json` (betűméret, sortörés, sorszámok, helyesírás, legutóbbiak). Saját mentés- és megnyitóablak (`FileDialog.qml`, a `FileGrid`-del).
  - Ablakbezárás a compositortól (Alt+F4): az `onClosed` `Qt.callLater`-rel, `visible = false` után nyit újra; a jelzés közben a `visible = true` hatástalan.
  - A KWrite helyett, csak az Aevum munkamenetben: `aevum-mimeapps.list` a szövegtípusokra (a `.desktop` `MimeType`-jával együtt bővítendő), `Apps.hidden`, a dokkra rögzített KWrite cseréje (`Config.dolphinToFiles`). A Kate és a KWrite telepítve marad.
  - Próba: `qs ipc --pid <pid> call editor …` (`state`, `open`, `content`, `newText`, `tab`, `save`, `saveAs`, `close`, `quit`, `find`, `replaceWith`, `replaceAll`, `more`, `recent`, `textMenu`, `answer`), `AEVUM_EDITOR_HELPER`, `AEVUM_SHELL_DIR`; egységteszt: `cargo test -p aevum-editor`, `qmltestrunner -input shell/editor/tst_editor.qml`.
