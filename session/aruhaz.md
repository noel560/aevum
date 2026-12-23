# Áruház – terv

**Jóváhagyva** (2026-12-23), az 1–4. és a 6. szakasz kész, az 5. hátravan. Kinézet: `design/store.html`, A (oldalsáv) változat.
A mérések 2026-12-23-án készültek, a Flatpak 1.18.6-tal, eldobható mappába kicsomagolva (a gépre semmi nem települt).

## Eldöntve
- Alapból csak a Flathub, minden app látszik; „ellenőrzött” jel, a többinél egy mondat.
- Rendszercsomag (pacman) csak az Áruház beállításaiban, figyelmeztetés után. AUR nincs.
- Rendszerfrissítés a Gépházban van; a Frissítések oldal alján „Gépház megnyitása” kártya visz oda (`session/mentes.md` „A Frissítés oldal”).
- Nincs fiók, fizetés, értékelés. KDE-ablak nem jöhet elő.
- Az ikon- és kurzortéma a `/usr/share/icons`-ban van, saját néven (`Aevum-Icons`, `Aevum-Cursors`), hogy ne ütközzön a
  Colloid- és Bibata-csomagokkal.
- A közösségi csomag mondata: „Nem igazolt, hogy a készítő adja ki.”
- Az appok automatikus frissítése alapból be van kapcsolva, de **mért kapcsolaton nem indul** (NetworkManager `Metered`; az
  ismeretlen állapot nem mértnek számít, a „valószínűleg mért” mértnek).
- Telepítés előtt a **teljes letöltendő méret** látszik, a közös alappal együtt (a libflatpak telepítési tervéből, letöltés
  nélkül kiszámolva).
- A kereső magyar szóra akkor is talál, ha az appnak nincs magyar szövege: saját szólista köti a hétköznapi magyar szavakat a
  katalógus kategóriáihoz és angol kulcsszavaihoz („böngésző” → `WebBrowser`, „videó” → `Video`, `Player`, „rajz” → `Graphics`,
  `2DGraphics`), ékezet nélkül is. Névre illő találat elöl, a csak kategóriából jövő hátrébb.
- Rendszercsomagnál az „előbb frissíts” szabály. Az 5. szakasz csak a Gépház rendszerfrissítő oldala **után** jöhet.

## Mivel
| Feladat | Eszköz | Miért |
|---|---|---|
| Applista, leírás, kategória, ellenőrzött jel | a Flathub AppStream-katalógusa, amit a Flatpak maga tölt le | 3426 asztali app, az ikonok 64 és 128 px-ben helyben; keresés net nélkül is, és a beírt szó nem megy ki a gépről |
| Keresés | saját, helyi, ékezet nélkül, magyar kulcsszólistával | a Flathub webes keresője a „böngésző” szóra kétszer is 0 találatot adott, a „bongeszo”-ra 22-t |
| Ajánlott, népszerű | Flathub web API (`app-picks`, `collection/popular`), naponta egyszer, gyorsítótárazva | ez nincs a katalógusban |
| Képernyőképek | `dl.flathub.org`, csak az app oldalán | |
| Telepítés, frissítés, eltávolítás, haladás, megszakítás | libflatpak (`FlatpakTransaction`) Rustból (`libflatpak` crate) | a parancssori `flatpak` csak terminálban ír százalékot, azt kellene visszafejteni |
| Rendszercsomagok adatai | `archlinux-appstream-data`, ugyanazzal az olvasóval | |

- `tools/store` (`aevum-store`): a felhasználó nevében fut, JSON-sorokat ír, mint az `aevum-files`.
- `tools/packages` (`aevum-packages`): rendszergazdaként, csak a pacmanhoz.
- `shell/store.qml`, `shell/store/`: `org.aevum.store`, `AppWindow`, Lucide, `Tr.i18n`.

## Jogosultság
- Flatpak: rendszerszintű telepítés (`/var/lib/flatpak`, a `mentes.md` `@flatpak` alkötete), minden fiók látja. **Nem kell
  hozzá saját rendszergazdai segéd:** a Flatpak saját szolgáltatása végzi. Az Arch csomagjának szabálya szerint a gépnél ülő
  rendszergazdától (`wheel`) nem kér jelszót, mástól rendszergazdait, polkiten át, tehát a mi ablakunkban.
- Pacman: `aevum-packages install <név>` és `remove <név>`, mindig rendszergazdai jelszóval, csak helyi munkamenetből. Nevet
  ellenőriz, csak a hivatalos tárolókból (`core`, `extra`, `multilib`) telepít; útvonalat, kapcsolót, mást nem fogad.
- A Gépház Alkalmazások oldala is erre áll át a mostani `pkexec pacman -Rs` helyett; a `Packages.keep` védelmét a segéd is
  ellenőrzi.

## Elavult csomaglista (nincs részleges frissítés)
Az Áruház soha nem futtat `-Sy`-t. A segéd telepítés előtt:
1. `pacman -Qu`: ha van függő frissítés, a gép nem egyezik a csomaglistával, a telepítés részleges frissítés lenne: **nem telepít**.
2. Megnézi, mi jönne (`pacman -Sp`). Ha már telepített csomagot is cserélne vagy frissítene, **nem telepít**. A felület a
   függőségeket és a méretet a megerősítőben kiírja.
3. `pacman -S`, `-y` nélkül. Ha a csomag régi változata már nincs a tükrön (404), a pacman a letöltésnél áll meg, a rendszer
   nem változik.

Mindhárom esetben ugyanaz az üzenet: „Előbb a rendszert kell frissíteni.” Mellette gomb a Gépház
rendszerfrissítő oldalára (ezért annak kell előbb elkészülnie).

## Indítópult, kereső, Gépház
- Mérve: a futó Quickshell egy másodpercen belül észreveszi a telepítést és az eltávolítást, **ha az
  `exports/share/applications` mappa a shell indulásakor már létezik**. Ha nem, az app csak a shell újraindítása után látszik.
  Ezért az `install-dev.sh` előre létrehozza (`applications`, `icons/hicolor`). Az app saját ikonja is rögtön kirajzolódik.
- Az Alkalmazások oldal a Flatpak-appot a `.desktop` helyéről ismeri fel, és az `aevum-store`-ral távolítja el, a méretével.

## Téma, ikonok, kurzor, fájlválasztó a Flatpak-appokban
| Mi | Állapot |
|---|---|
| Sötét/világos | megy (GNOME-app sötétben indult) |
| Betű (Inter) | látszik a homokozóban |
| GTK3-téma (Breeze) | a Flatpak magától feltette az app mellé |
| Ikonok | a homokozó csak a `/usr/share/icons`-t látja, ezért oda kerültek (kb. 120 MB a kurzorral); onnan minden linkjük is jó |
| Kurzor | a GTK4-app a kurzor alakját a KWintől kéri, így a munkamenetét kapja; X11-es és GTK3-app nincs kipróbálva |
| Kiemelőszín | nem megy át, a portál nem küldi; kimarad |
| Saját fájlválasztó | megy: az app a kiválasztott fájlt beolvasta és visszamentette, más hozzáférés nélkül |
| KDE-s Flatpak-appok színei | nincs kipróbálva |

## Szakaszok
1. **Alapok** (*kész*, próba: `tests/flatpak/run.sh tests/flatpak/basics.sh`): `flatpak` az `install-dev.sh`-ba és a `Packages.keep`-be, exportmappák, ikon- és kurzortéma a
   `/usr/share/icons`-ba; próba valódi Flatpak-appal: ikon, kurzor, fájlválasztó olvasással és mentéssel. A `libflatpak` crate
   (0.7) fordul, és valódi telepítést olvas.
2. **`aevum-store`** (*kész*, próba: `cargo test -p aevum-store` és `tests/flatpak/store.sh`; lásd „A segéd”): katalógus és gyorsítótár, keresés magyar szólistával, teljes letöltési méret, részletek, telepített és frissíthető appok, műveletek
   haladással és megszakítással. Egységtesztek kis próbakatalógussal, valódi művelet eldobható Flatpak-mappában.
3. **Ablak** (*kész*, `shell/store/`; részletek: `docs/aruhaz.md`): kezdőlap, kategóriák, keresés, app oldala, Telepítve, Frissítések, Beállítások; nincs net, üres és hibás
   állapotok, keskeny ablak, magyar fordítás.
4. **Beépülés** (*kész*; részletek: `docs/aruhaz.md`): bezárt ablaknál értesítés haladással és Leállítással (mint a Fájloknál), automatikus appfrissítés
   időzítővel és kapcsolóval, mért kapcsolaton nem, Gépház Alkalmazások oldala, dokk, kereső.
5. **Rendszercsomagok** (*Opus*, biztonsági rész; **előfeltétele a Gépház rendszerfrissítő oldala**): `aevum-packages` egységtesztekkel, polkit-szabály, kapcsoló és figyelmeztetés,
   `archlinux-appstream-data` új függőségként, „rendszer” jel, a Gépház átállítása.
6. **Végső próba** (*kész*): beágyazott KWin sötét és világos módban, valódi egér- és billentyűeseményekkel, dokumentáció.
   Valódi rendszerszintű telepítéssel és a polkittal nem volt kipróbálva.

Az 1–4. szakasz után az Áruház a Flathubbal már teljes, a 6. az 5. előtt is elvégezhető.

## A segéd (`tools/store`, `aevum-store`)
A parancsok és a JSON-sorok pontos leírása a `tools/store/src/main.rs` elején. Az ablaknak ezt kell tudnia:
- **Katalógus:** az ablak nyitásakor `refresh` (fél napnál frissebbnél nem tölt le semmit); amíg nincs katalógus, minden lista
  `{"error":"catalog"}`. Nyelvenként egy tárgymutató a `~/.cache/aevum/store`-ban, a katalógus változásakor újra készül.
  Mérve a valódi katalógussal (3425 app): feldolgozás 0,25 mp, egy keresés 0,04 mp, ezért minden kérés külön folyamat lehet.
- **Ajánlott, népszerű:** `featured` előbb azt adja, ami megvan (végső esetben a beépített listát), és naponta egyszer egy
  második sorban a frisset; mindig az utolsó sor számít. A népszerűség adja a kategóriák és a találatok sorrendjét is.
- **Kategóriák** (`categories.rs`): `internet`, `chat`, `media`, `games`, `graphics`, `office`, `learning`, `development`, `tools`. A
  tervhez képest új a `learning` (Tanulás és tudomány), mert kb. 340 app különben az Eszközök közé kerülne.
- **Keresés:** névre illő találat elöl, aztán kulcsszó, fajta (a magyar szólista: `concepts.rs`), leírás. Minden szónak illenie
  kell. A nagy irodai csomagok a táblázat- és szövegszerkesztők között is megvannak.
- **Méret** (`size`): `app` + `shared` = `download`; a `fits` azt mondja, elfér-e. A fordításokból a Flatpak az összes nyelv
  méretét mondja, letölteni csak a felhasználóét tölti le; ezért nyelvenként 6%-ot számolunk (a GNOME-é 1,6 GB, abból a magyar
  1%, a német 6%). A szám így felső becslés, „legfeljebb” kell elé (Számológép üres gépre: 778 MB
  kiírva, 596 MB jött le).
- **Műveletek** (`install`, `remove`, `update`): egyszerre egy fut, a másik vár (`waiting`). Leállítás: „cancel” a stdin-en, vagy
  a stdin vége, ezért a `stdinEnabled` legyen bekapcsolva. Leállításkor az is törlődik, amit közös részként ez a telepítés tett
  fel; hibánál (megszakadt hálózat) megmarad, hogy az újrapróbálás ne kezdje elölről.
- **Eltávolítás** a közös részeket is elviszi, ha már egy app sem használja őket (a Flatpak dönti el; a saját mappába telepített
  appokat is nézi). Az app beállításai (`~/.var/app/<azonosító>`) megmaradnak.
- **Frissítés:** az átnevezett app a régi helyére kerül. `--background`: soha nem kér jelszót.
- **Hibák** egy szóval (`why`), a mondat az ablaké. Hálózat nélkül a Flatpak magától „nincs ilyen app”-ot vagy „nincs frissítés”-t
  mondana: a segéd ilyenkor még egyszer megkérdezi a forrást, és `offline`-t ad.
- `system` a kártyán: a pacmanos pár `.desktop` fájlja (Firefox, VLC…): ilyenkor „Megnyitás” kell „Telepítés” helyett.
- Képernyőkép csak a `dl.flathub.org`-ról; a leírás formázás nélküli darabokban jön, sima szövegként kell kirajzolni.

## Kockázatok
- **Nagy első letöltés:** egy 8 MB-os játék kb. 1,3 GB közös alapot tett fel. A következő, ugyanarra épülő appnál ez már nem
  jön le. Az app oldala a közös részt külön kiírja, és kevés helynél nem indul el.
- **Angol szövegek:** magyar neve vagy rövid leírása 362 appnak van a 3426-ból, hosszú magyar leírása egynek sem.
- **A web API nem ígér állandóságot** (nyilvános leírást nem találtam hozzá). Ha nem válaszol, az Ajánlott és a Népszerű beépített
  listából jön, minden más működik.
- **KDE-ablak a Flatpak-appoktól:** képernyőmegosztásnál, képernyőképnél és egyes engedélykéréseknél a KDE portáljának ablaka
  jöhet (KDE-leltár 10. és 14.). Ezt nem az Áruház okozza, de Discorddal vagy OBS-szel gyakoribb lesz; külön feladat.
- **Két Firefox:** a gépen pacmanos van. Az Áruház a gyakori alapappoknál felismeri a pacmanos párt, és „Megnyitás”-t mutat.
- **Automatikus frissítés új közös alappal:** nem rendszergazdánál jelszó kellene hozzá; a háttérben nem kérdez, a Frissítések
  oldalon marad.
- **A terv „ellenőrzött” példái mások a valóságban:** a Discord ellenőrzött, a VLC nem.
