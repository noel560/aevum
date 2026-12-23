# Aevum – útmutató kódoló ügynököknek

Saját, Arch-alapú Linux disztró: KWin + saját shell (Quickshell/QML, a logika Rustban), liquid glass kinézet.

## Először olvasd el
1. `CLAUDE.md`: a munkamód, az általános döntések, az általános buktatók és a „Témafájlok” táblázat. **Rád is érvényes**, olvasd végig.
2. `docs/`: a részletes leírások témánként (Fájlok, Terminál, Gépház, glass, Áruház stb.), a próbák módjával és a témához kötött buktatókkal. Ezek nem töltődnek be maguktól: a `CLAUDE.md` táblázata mondja meg, melyik kell a feladatodhoz. Azt nyisd meg és olvasd végig, mielőtt a kódhoz nyúlsz.
3. `TODO.md`: a teendők és a következő lépés.

Ezek tartalmát ne másold ide; ha változik valami, ott frissítsd. Új részlet a témafájlba (`docs/`) kerüljön, ne a `CLAUDE.md`-be.

## Munkamód
- Magyarul válaszolj. Ne adj időbecslést.
- A commit üzenetek és a kódmegjegyzések angolul. Minden commit után pusholj.
- Új vagy módosított felirat: `po/update.sh`, a magyar fordítás ugyanabban a commitban.
- A végén írd le egyszerűen, lépésenként, magyarázva, hogyan lehet kipróbálni, az angol gombnevekkel.
- Mondd meg őszintén, mit próbáltál ki és mit nem.

## Próbáknál
- A próba beágyazott, virtuális KWinben fusson (lásd `CLAUDE.md`, „Ismert buktatók”, és a próbapad leírása: `docs/elrendezes.md`, „Próba”). Bemeneti esemény csak a próbaablakba mehet, a valódi munkamenetbe soha.
- A valódi beállításokat, lemezeket és jelszavakat ne érintsd. A zárképernyőhöz: `session/lock-proba.sh`.
- Jelszó ne legyen parancssori argumentumban és ne kerüljön naplóba.

## Amit nem szabad
- KDE-s ablak nem jöhet elő az Aevum munkamenetben.
- Apple ikon, betűtípus és háttérkép nem kerülhet a disztróba.
