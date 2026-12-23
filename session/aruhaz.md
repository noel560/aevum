# Áruház – terv

Ez még csak terv, **jóváhagyásra vár**; kód nem készült. Kinézet: `design/store.html`, A (oldalsáv) változat.
A mérések 2026-12-23-án készültek, a Flatpak 1.18.6-tal, eldobható mappába kicsomagolva (a gépre semmi nem települt).

## Eldöntve
- Alapból csak a Flathub, minden app látszik; „ellenőrzött” jel, a többinél egy mondat.
- Rendszercsomag (pacman) csak az Áruház beállításaiban, figyelmeztetés után. AUR nincs.
- Rendszerfrissítés a Gépházban lesz; a „Gépház megnyitása” kártya addig kimarad.
- Nincs fiók, fizetés, értékelés. KDE-ablak nem jöhet elő.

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

Mindhárom esetben ugyanaz az üzenet: „Előbb a rendszert kell frissíteni.” Amíg nincs Frissítés oldal, a terminálos teljes
frissítést (`sudo pacman -Syu`) írja ki, de nem indítja el; a Frissítés oldal elkészültével gomb lesz belőle.

## Indítópult, kereső, Gépház
- Mérve: a futó Quickshell egy másodpercen belül észreveszi a telepítést és az eltávolítást, **ha az
  `exports/share/applications` mappa a shell indulásakor már létezik**. Ha nem, az app csak a shell újraindítása után látszik.
  Ezért az `install-dev.sh` előre létrehozza (`applications`, `icons/hicolor`). Az ikon tényleges kirajzolása még próbára vár.
- Az Alkalmazások oldal a Flatpak-appot a `.desktop` helyéről ismeri fel, és az `aevum-store`-ral távolítja el, a méretével.

## Téma, ikonok, kurzor, fájlválasztó a Flatpak-appokban
| Mi | Állapot |
|---|---|
| Sötét/világos | az élő portál átadja (`color-scheme`) |
| Betű (Inter) | látszik a homokozóban |
| GTK3-téma (Breeze) | a Flatpak magától feltette az app mellé |
| Ikonok, kurzor | **a homokozó nem látja**: a nevük (Colloid, Bibata) átmegy, a fájljaik nem, mert a `/usr/local`-ban vannak. Megoldás: valódi másolat a `/usr/share/icons`-ba (kb. 120 MB) |
| Kiemelőszín | nem megy át, a portál nem küldi; kimarad |
| Saját fájlválasztó | egy homokozóból indított kérés eljutott az `aevum-portal`-hoz; hogy az app a kiválasztott fájlt el is olvassa, még próbára vár |
| KDE-s Flatpak-appok színei | nincs kipróbálva |

## Szakaszok
1. **Alapok** (*Opus*): `flatpak` az `install-dev.sh`-ba és a `Packages.keep`-be, exportmappák, ikon- és kurzortéma a
   `/usr/share/icons`-ba; próba valódi Flatpak-appal: ikon, kurzor, fájlválasztó olvasással és mentéssel. A `libflatpak` crate
   fordításának kipróbálása (ha nem megy: kis C-felület).
2. **`aevum-store`** (*Opus*): katalógus és gyorsítótár, keresés, részletek, telepített és frissíthető appok, műveletek
   haladással és megszakítással. Egységtesztek kis próbakatalógussal, valódi művelet eldobható Flatpak-mappában.
3. **Ablak** (*Sonnet*): kezdőlap, kategóriák, keresés, app oldala, Telepítve, Frissítések, Beállítások; nincs net, üres és hibás
   állapotok, keskeny ablak, magyar fordítás.
4. **Beépülés** (*Sonnet*): bezárt ablaknál értesítés haladással és Leállítással (mint a Fájloknál), automatikus appfrissítés
   időzítővel és kapcsolóval, Gépház Alkalmazások oldala, dokk, kereső.
5. **Rendszercsomagok** (*Opus*, biztonsági rész): `aevum-packages` egységtesztekkel, polkit-szabály, kapcsoló és figyelmeztetés,
   `archlinux-appstream-data` új függőségként, „rendszer” jel, a Gépház átállítása.
6. **Végső próba** (*Sonnet*): beágyazott KWin sötét és világos módban, valódi egér- és billentyűeseményekkel, dokumentáció.

Az 1–4. szakasz után az Áruház a Flathubbal már teljes; az 5. külön is halasztható.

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

## Jóváhagyandó (javaslattal)
1. Az ikon- és kurzortéma a `/usr/share/icons`-ba kerüljön. Ára: a Plasma beállításaiban is megjelenik a választékban, de ott
   semmit nem vált át. **Javaslat: igen.**
2. A közösségi csomag mondata „Nem igazolt, hogy a készítő adja ki.” legyen a terv „Nem a készítő adja ki.” helyett, mert a
   Flathub csak azt tudja, hogy nincs igazolva. **Javaslat: igen.**
3. Rendszercsomagnál a fenti „előbb frissíts” szabály. **Javaslat: igen.**
4. Az appok automatikus frissítése alapból bekapcsolva, mint a tervben. **Javaslat: igen.**
