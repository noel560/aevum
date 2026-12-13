# Teendők

## Következő lépés
1. **Saját fájlkezelő** (9. pont): a látványterv a javaslataival együtt jóváhagyva
   (`design/files.html`, döntések a `CLAUDE.md`-ben). Első szakasz folyamatban:
   - Kész: `tools/files` segéd (`aevum-files list|watch|search|trash|places|window`, MIME-típus,
     ikonnév, magyar típusnév, egységtesztek); `shell/files/files.js` (rendezés, meghajtók az
     `lsblk`-ból; teszt: `qmltestrunner -input shell/files/tst_files.qml`); `shell/files/Folder.qml`
     (listázás, keresés, Kuka, figyelés; még nincs kipróbálva); `AppWindow.tools` a fejléc saját elemeinek.
   - Hátra van az első szakaszból: `shell/fajlok.qml` és `FilesWindow.qml` (állapot, előzmény,
     `~/.config/aevum/files.json`: rögzítettek, mappánkénti nézet, rendezés, rejtett fájlok, nagyítás),
     oldalsáv (Helyek, Kuka elemszámmal, Rögzítve, Meghajtók foglaltsággal, csatolás `udisksctl`-lel,
     kiadás; a rendszermeghajtó a Gépház Tárhely oldalát nyitja, a `Windows.qml` nélkül), útvonalsáv
     (Ctrl+L), kereső, nézetváltó, rács és lista (rendezhető oszlopok, Kuka: Eredeti hely, Törölve),
     kijelölés (kattintás, Ctrl, Shift, billentyűk, gépelésre ugrás), megnyitás `xdg-open`-nel,
     „Megnyitás ezzel” az `aevum-portal open`-nel, jobb kattintásos menük, állapotsor, üres állapotok,
     görgetősáv; `session/org.aevum.files.desktop` (`Exec=/usr/local/lib/aevum/aevum-files window %U`,
     amíg a Dolphint nem váltja ki, `NoDisplay`), `install-dev.sh` (a segéd telepítése), `po/update.sh`,
     próba beágyazott KWinben, `CLAUDE.md`.

## KDE-leltár (javasolt javítási sorrend)

A telepített csomagokból, futó szolgáltatásokból és beállításokból állt össze (2026-12-13).
Az 1–4. pont (Ctrl+Alt+Del, ablakmenü, kded-értesítések, áttekintő nézetek), az 5. (KWallet), a 6. (fájlválasztó)
és a 7. („Mivel nyissam meg?”) elkészült; a 7.-ből a KDE-programok saját útvonala maradt.
Az ablakok nem voltak egyenként kiváltva; a „valószínű” pontokat próbával kell megerősíteni.

### Gyakran előjön
5. **KWallet:** kész a `kwallet-pam`-mal és a `tools/wallet` segéddel (`session/kwallet.md`). A tároló
   a belépési jelszóval nyílik, automatikus belépésnél a Fiókok oldal választása szerint. Maradt:
   a jelszót kérő ablak a KDE-é (automatikus belépés „egyszer kéri” módjában, és ha a jelszót
   terminálban változtatták), lásd Tervezett.
7. **„Mivel nyissam meg?” KDE-programokból** (Dolphin, próbával megerősítve): ismeretlen fájlra és
   a „Megnyitás ezzel → Egyéb” pontra a KDE ablaka jön. A KDE a `desktop.kde` portált hívja
   névre szólóan, ezért a saját fájlkezelővel tűnik el.
8. **Másolás, áthelyezés folyamatjelzője:** nincs `JobViewServer`, ezért külön KDE-ablak
   (valószínű).

### Alapappok (saját eszköz váltja ki, lásd Döntések)
9. **Fájlkezelő (Dolphin):** az ablak, tulajdonságok, névütközés, törlés megerősítése, hálózati
   jelszó, tanúsítvány-figyelmeztetés. Ide vezet a dokk Kukája, a Tárhely „Átnézés” gombja és
   más programok „Mutasd a mappában” parancsa (`org.freedesktop.FileManager1`).
10. **Képernyőkép (Spectacle):** Print billentyű, vezérlőközpont gombja.
11. **Terminál (Konsole):** dokk, rendszermenü.
12. **Szövegszerkesztő (KWrite):** az ablaka és a párbeszédei.
13. **KDE-beállítóablakok az appok menüiből** (`kcmshell6`): értesítések, billentyűparancsok,
    fájltípusok. A `systemsettings` telepítve van, az indítópultból csak el van rejtve.

### Ritka
14. **Többi portálablak:** képernyőmegosztás, engedélykérés, nyomtatás.
15. **Titkosított külső meghajtó jelszava** (`soliduiserver`, valószínű).
16. **Lefagyott program bezárása:** a KWin kérdező ablaka (`kwin_killer_helper`).
17. **Tartalék felületek,** ha a sajátunk elromlik: KDE jelszókérő, zárképernyő, Breeze címsor.
    Ezek maradjanak, legfeljebb témázva.

### Ne kerüljön az ISO-ba
`drkonqi`, `discover`, `print-manager`, `kwalletmanager`, `filelight` (most sincsenek telepítve).
Ára: egy összeomló program most szó nélkül tűnik el.

## Döntések
- **Saját fájlkezelő, terminál és képernyőkép-eszköz** lesz, nem témázott KDE-app.

## Tervezett
- **Saját jelszókérő ablak a mentett jelszavakhoz** (később): a KWallet jelszóablaka helyett a
  mi stílusunkban. Ki kell deríteni, hogy a `ksecretd` ablakai leválaszthatók-e, vagy a démont kell
  cserélni (pl. egy másik Secret Service-megvalósítás PAM-mal).
- **Telepítő (Calamares):** ha telepítéskor automatikus belépést választanak, a mentett jelszavak
  tárolóját is létre kell hozni (`aevum-wallet protect`), különben az első kérésnél a KDE GPG-s
  varázslója jön elő.
- **Indítópult:** a névre és a profilképre kattintva kis menü nyíljon (a tartalma még
  eldöntendő).

## Fájlkezelő (a jóváhagyott terv részei)
- **Alapok:** ablak, oldalsáv, útvonal, rács és lista, rendezés, kijelölés, műveletsáv, menük,
  átnevezés, új mappa és fájl, rejtett fájlok, gépelésre ugrás.
- **Műveletek:** vágólap, húzás, Kuka (visszaállítás, ürítés, végleges törlés), névütközés,
  visszavonás, tömörítés ZIP-be, másolás folyamatjelzője.
- **Fülek, gyorsnézet, részletek panel, gyorsbillentyűk** (lista: Ctrl+?, F1).
- **Keresés** az aktuális mappában és almappáiban, ékezet nélkül is.
- **Meghajtók:** csatolás, biztonságos eltávolítás, titkosított meghajtó saját jelszókérővel.
- **Folyamatjelző bezárt ablaknál:** a shell mutatja értesítésként; a shell `JobViewServer` is
  lehet, így más programok folyamatjelzője is a miénk (KDE-leltár 8.).
- **Gépház:** kapcsoló a 30 napnál régebbi Kuka-elemek automatikus törlésére.
- **Később:** keresés a fájlok tartalmában, csak ha a gépet nem lassítja.
- A dokk Kukája, a Tárhely „Átnézés” gombja, a `org.freedesktop.FileManager1` és az
  alapértelmezett mappakezelő a saját appra álljon át.

## Ötletek
- A zárképernyő legyen testreszabható a Gépházból: az óra helye, megjelenése, betűtípusa.
