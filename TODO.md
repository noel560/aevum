# Teendők

## Következő lépés
1. KWallet (5. pont).

## KDE-leltár (javasolt javítási sorrend)

A telepített csomagokból, futó szolgáltatásokból és beállításokból állt össze (2026-12-13).
Az 1–4. pont (Ctrl+Alt+Del, ablakmenü, kded-értesítések, áttekintő nézetek), a 6. (fájlválasztó)
és a 7. („Mivel nyissam meg?”) elkészült; a 7.-ből a KDE-programok saját útvonala maradt.
Az ablakok nem voltak egyenként kiváltva; a „valószínű” pontokat próbával kell megerősíteni.

### Gyakran előjön
5. **KWallet:** jelszótároló ablakok. Automatikus bejelentkezésnél a tároló nem nyílik ki
   magától, így jelszót kérhet (valószínű; a Fiókok oldal kapcsolója miatt fontos).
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

## Ötletek
- A zárképernyő legyen testreszabható a Gépházból: az óra helye, megjelenése, betűtípusa.
