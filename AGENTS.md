# Aevum – útmutató kódoló ügynököknek

Saját, Arch-alapú Linux disztró: KWin + saját shell (Quickshell/QML, a logika Rustban), liquid glass kinézet.

## Először olvasd el
1. `CLAUDE.md`: a döntések, a felépítés, a próbák módja és az ismert buktatók. **Rád is érvényes**, ez az egyetlen részletes leírás. Hosszú: olvasd végig, ne csak az elejét.
2. `TODO.md`: a teendők és a következő lépés.

A két fájl tartalmát ne másold ide; ha változik valami, ott frissítsd.

## Munkamód
- Magyarul válaszolj. Ne adj időbecslést.
- A commit üzenetek és a kódmegjegyzések angolul. Minden commit után pusholj.
- Új vagy módosított felirat: `po/update.sh`, a magyar fordítás ugyanabban a commitban.
- A végén írd le egyszerűen, lépésenként, magyarázva, hogyan lehet kipróbálni, az angol gombnevekkel.
- Mondd meg őszintén, mit próbáltál ki és mit nem.

## Próbáknál
- A próba beágyazott, virtuális KWinben fusson (lásd `CLAUDE.md`, „Ismert buktatók”). Bemeneti esemény csak a próbaablakba mehet, a valódi munkamenetbe soha.
- A valódi beállításokat, lemezeket és jelszavakat ne érintsd. A zárképernyőhöz: `session/lock-proba.sh`.
- Jelszó ne legyen parancssori argumentumban és ne kerüljön naplóba.

## Amit nem szabad
- KDE-s ablak nem jöhet elő az Aevum munkamenetben.
- Apple ikon, betűtípus és háttérkép nem kerülhet a disztróba.
