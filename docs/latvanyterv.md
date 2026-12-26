# Látványterv és eltérések a tervtől

A saját fájlkezelő terve külön oldal: `design/files.html` (az állapotok a felső sávról válthatók, mindegyikhez jegyzet). A terv a jegyzetek javaslataival együtt jóváhagyva (lásd Fájlkezelő).

A Terminál terve: `design/terminal.html` (oldalsáv a lapokkal; a `files.css`-re épül), jóváhagyva és megvalósítva (lásd Terminál).

A szövegszerkesztő terve: `design/editor.html` (a `files.css`-re épül), a B (egy lap) változat jóváhagyva és megvalósítva (lásd Szövegszerkesztő).

A zár- és bejelentkezőképernyő-szerkesztő terve: `design/lockeditor.html` (a `files.css`-re épül), a C változat jóváhagyva és megvalósítva, kész stílusok nélkül (lásd Zár- és bejelentkezőképernyő kinézete).

Az első indítás varázsló terve: `design/welcome.html` (a `files.css`-re épül), a B (az asztal mellett) változat jóváhagyva és megvalósítva (lásd Első indítás varázsló).

A Gépház Frissítés oldalának terve: `design/update.html` (a `files.css`-re épül), három változat: A (egy kártya, ezt javasoljuk), B (négy lépés), C (idővonal). **Választásra vár**, még nincs megvalósítva. A hibák szövege az `aevum-update` hibafajtáihoz igazodik.

A hangkeverő (appok hangereje külön) terve: `design/mixer.html` (a `files.css`-re épül), három változat: A (lenyíló a csúszka alatt, ezt javasoljuk), B (külön lap), C (kimenetválasztással). Az **A változat** jóváhagyva és megvalósítva, appnál kimenetválasztás nélkül; leírás: `docs/hang-zene.md`, „Hangkeverő”. Eltérés a tervtől: a Gépház rendszerhang-sorának alcíme rövidebb, és a kimenetek és az appok listája közül a vezérlőközpontban egyszerre csak egy van nyitva.

A bejelentkező és a zárképernyő üvege: `design/loginglass.html` (A: külön üvegek, **ez a választott**, mindkettőn kész; B: üveglap), az indítómenü (GRUB): `design/bootmenu.html` (A: elmosott háttér, **ez a választott**, kész; B: sötét, logóval), leírás: `docs/inditomenu.md`. Terv: `docs/terv-bejelentkezo-grub.md`.

A telepítő: `design/installer.html` (A: csak a telepítő, **ez a választott**; B: kipróbálható asztal). Még nincs megvalósítva. Terv: `docs/terv-telepito.md`.

Eltérések a tervtől (a shellben ez érvényes):
- A dokk alapból nem foglal helyet, a maximalizált ablak a képernyő aljáig ér. Ha ablak maximalizált vagy a dokk területére lóg, a dokk lecsúszik, és az egér a képernyő aljához érve hozza elő. A gépházban „mindig látszik” (ekkor helyet foglal) és „mindig elrejtve” is választható. Teljes képernyős ablaknál nem jelenik meg.
- Az ablak sarka 19px (a tervben 26px): a tartalom a keret széléig ér, a nagyobb kerekítés belevágna.
- A zárképernyőn a tervből egyelőre csak az Alvás gomb van (újraindítás/leállítás a greeterből nem megy, Wi-Fi és értesítések a 3. szakaszban).
- A dokk ikonjai húzással nem rendezhetők, a sorrend a gépházban állítható.
- A gépházban az üveg sűrűsége három fokozat (Glass style), mellette a törés is állítható; a „Betű és elemek mérete” nincs (a Méretezés van helyette). A kereső a terv oldalai helyett egyes beállításokat ad. Az Asztal és elrendezés oldalon rögzített appok is vannak.
- A bejelentkezőn a tervhez képest: munkamenet-választó és billentyűzetkiosztás a jobb felső sarokban, több fióknál nyilak a monogram mellett, Wi-Fi gomb még nincs. Alvás, Újraindítás, Leállítás megerősítés nélkül (nincs nyitott program).
- A tervben a kiemelőszín csak öt kész szín; nálunk egyéni is választható, és alapból a háttérképből jön.
- Háttérkép: a terv három háttere mellett saját képek (Üvegspirál, az alap; Üveggyűrűk) és két saját színátmenet (Alkonyat, Grafit); az oldalon nagy előnézet, és több saját kép és mappa (a tervben egy „Saját kép…” gomb). Belépés után betöltőképernyő (a tervben nincs).
- Fájlok: az „Ez a gép” a gyökérmappát nyitja (a tervben a Gépház Tárhely oldalát, az a menüjében van). A „Csere” a régit a Kukába teszi; mappák ütközésénél Egyesítés van. Új fájlból csak üres szövegfájl van (sablonok nélkül), a folyamatkártyán nincs szünet gomb.
- A tervben nincs Billentyűparancsok oldal.
- Első indítás varázsló: a háttérképek kis képei és az elrendezés rajzai a Gépházéi (az elrendezés rajza nem a választott háttéren van); a billentyűsoron csak az amerikaitól eltérő jel kiemelt (a tervben az utolsó kettő mindig).
- Zárképernyő oldal: a tervhez képest a sötétítés nem állandó .56-os fátyol, hanem shader, és csak a saját kép világos részeire hat; Az „Alaphelyzet” gomb „Defaults” néven mindig látszik (alapértéknél halvány).
- Szövegszerkesztő: a betűméret a ⋯ menüben két pont és „Normal text size” (a tervben léptető); a sorköz a Qt alapértéke (a tervben 1,65); a hibás szó piros pontozott vonalat kap (a tervben hullámos).
- Az Energia oldalon a tervhez képest: a zárolás ideje is állítható (alapból 5 perc), és akkumulátoros gépen külön érték adható töltőre és akkumulátorra.
- A tervben nincs több kijelző beállítása, sem Super+P váltó.
- Képernyőkép: a tervben csak a vezérlőközpont gombja van („a Képek mappába kerül”); a választó sávja, a billentyűk és az értesítés saját.
- A tervben nincs billentyűzetkiosztás-jelző, sem Hang, Nyelv és billentyűzet, Névjegy oldal.
- A tervben nincs tálca és akkumulátorjelző: a tálcaikonok a jobb oldali kapszulában a nagyító előtt, az akkumulátor a vezérlőközpont gombjában.
- Az ablakváltóban élő ablakelőnézet és ablakcím látszik (a tervben csak appikon és név).
- A „Ne zavarj” csempe a vezérlőközpontban; négy kapcsolónál a sor 2×2-es rács.
- A naptárban hónapot lehet lapozni (nyilak, bal/jobb billentyű), a hónap nevére kattintva vissza a mai naphoz.
- A Fiókok oldalon más felhasználó törölhető is (a tervben csak hozzáadás van).
- A Tárhely oldalon nincs „Régi mentések”, amíg nincs mentés.
- A Dátum és idő oldalon automatikus beállítás nélkül kézzel is megadható a dátum és az idő.
- Az Egér és érintőpad oldalon az érintőpad sebessége is állítható (a tervben csak az egéré).
- Az Értesítések oldalon a terv rögzített három appja helyett azok látszanak, amelyek már küldtek értesítést.
- A zárképernyőn nincsenek értesítések (el kell dönteni, mi látszhat zárolva).
- A vezérlőközpont egyetlen üvegpanel (a tervben külön üvegelemek), a kapcsolók felirattal ellátott csempék (a tervben kerek gombok).
- Elrendezés (`design/layout.html`): a tervben a felső sáv logója az indítópultot nyitja; nálunk továbbra is a rendszermenüt, és az indítópult gombja (rács ikon) csak akkor kerül a felső sávba vagy a sarokkapszulába, ha a dokkon nincs. Kikapcsolt „Tálcaikonok” mellett az ikonok egy gomb mögé kerülnek (a tervben eltűnnek), kikapcsolt óra helyett naptárikon van (a tervben semmi), hogy az értesítések és a tálcaprogramok mindig elérhetők legyenek. A sarokkapszula a dokkhoz hasonlóan elcsúszik, ha ablak takarja. A „Ne zavarj (próba)” és a „Próba” kapcsolók csak a tervben vannak. A tálcán a név az app neve (nem az ablak címe).
- A szöveges panelek, a sáv, a dokk és a saját appok ablakainak tónusa a háttérhez igazodik (a tervben fix): sötét háttér fölött tiszták, világos fölött sötétebbek (világos módban sötét háttér fölött világosabbak); kikapcsolható.
- Üveg (a tervben `design/glass.html`): a folyékony üveg anyag (a liquidglass-kde-widgets shaderének függvényei szó szerint) váltotta le a terv belső fényét és egyenletes peremét. Eltérések a referenciától: `edgeSpec` .25 (ott .10) és a sarokfény lecsengése .55 (ott .7), kérésre; a tónus erőssége is lefelé nő (ott csak a színe), kérésre; az egér nem viszi a fényt (KWin-effekt, nincs egérhelye a panelnek); a szuperellipszis csak a shell paneljein van (az appablakok sarka a keret 19 px-es köre, a kapszula kör); halvány 1 px-es él Off mellett is (kérésre); a panel sötét vagy világos üvege a háttérből jön, az appablakoké a rendszer módjából; a „Mixed” ablakstílus lapja tömör marad, a címsoron és az Alt+Tab kártyáján ugyanez a perem van (a kártya sarka 30 px-es kör, az ablaké 19 px-es).
- A felugrók nyitáskor nem nagyodnak (a tervben 0.94-ről), csak áttűnnek és 6 px-t csúsznak (mind felülről, az indítópult is): lásd a buktatóknál.
