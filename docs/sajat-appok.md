# Ablakstílus és a saját appok ablaka

## Döntések és leírás
- Ablakstílus (`shell/WindowLook.qml`): `glass` (alap), `mixed` vagy `solid`, a `~/.config/aevum/decoration.conf`-ban a gombok oldala mellett (`style=`, `buttons=`), mert az ablakkeret is olvassa; váltáskor KWin `reconfigure`.
  - Teljesen csak a saját appjainkra hat: áttetsző ablak és elmosás (`AppWindow.qml` adja, a színek a `WindowLook`-ból).
  - Más programok tartalma nem lehet áttetsző: a Breeze nem tudja, ehhez saját widgetstílus (pl. Kvantum-téma) kellene; nincs tervben. „Üveg” stílusban az ablakkeretük címsora áttetsző (0.68-as fedés).
  - Elmosás nélkül (sem glass, sem KWin blur) minden tömör, és a választó nem látszik. Ha csak a glass hiányzik, a KWin blur marad, sűrűbb fedéssel.
- Saját appok ablaka (`shell/AppWindow.qml`): oldalsáv teljes magasságban, mellette a fejléc (vissza/előre: `History.qml`, cím, ablakgombok: `WindowButtons.qml`) és a tartalom; `page` változásakor áttűnés és felcsúszás (350 ms, `Theme.ease`). Új saját app (terminál, fájlkezelő is) ebből induljon, az app id-je `org.aevum.`-mal kezdődjön (`//@ pragma AppId`).
  - A mi ablakkeretünk az `org.aevum.*` ablakokra nem rajzol címsort (árnyék, perem, lekerekítés, átméretezés marad). Ezt a munkamenet az `AEVUM_APP_FRAME=1`-gyel jelzi (`install-decoration.sh` utáni bejelentkezéstől); enélkül a KWin címsora marad, és a fejlécben nincsenek ablakgombok.
  - `AppWindow.paneColor`: a lap (fejléc és tartalom) saját színe (a Terminál); `AppWindow.background`: saját ablakszín.
  - Ha a Tab-bal elért elem (`activeFocusOnTab`) a lap látható részén kívül esik, az `AppWindow` odagörget; a lapoknak ezzel nincs dolguk. Ami az ablak fölé nyílik (`overlay`), tartsa magánál a Tab-ot, különben a mögötte lévő gombokat lehet vele nyomni (`store/Shots.qml`).
  - Párbeszéd az ablakban: `shell/DialogSheet.qml` (a megerősítő, a Fájlok névütközése, billentyűlistája, szerver- és jelszóablaka, a Szövegszerkesztő mentése, a Terminál beállításai). Új párbeszéd is ebből készüljön: a teljes ablakos `Rectangle` színe `sheet.dimming`, a tartalom színei a palettából.
    - A KWin csak az ablak mögötti képet mossa el, az ablak tartalmát nem. Ezért nyitott párbeszédnél az `AppWindow` a tartalmát (`below`) egy képbe veszi, sötétítve rajzolja ki, és a lap helyét kivágja belőle (`sheetcut.frag`); a lap ugyanennek a helynek az elmosott képét mutatja az üveg tónusa alatt (`sheet.frag`). A kivágáson át az ablak KWin-üvege látszik, ezért a lap valódi üveg. Csak nyitva kerül bármibe.
    - A tónus képpontonként annyi, amennyi a halvány szövegnek is kell. Mérve tarka, világos és sötét háttéren, mindkét módban, hét párbeszéden: a szöveg legalább 11:1, a halvány szöveg legalább 4,5:1 (sötét módban, a lap csempéin 4,46).
    - Ha a lap alatt más is van (gyorsnézet: `overlayCovered`, vagy egy másik párbeszéd), saját tömör alapot kap, különben az élesen átlátszana.
    - Az asztalon (`Wallpaper.qml`) saját rétegablaka van, ott a KWin üvege rajzolja (`Glass`), és a színek az üveg tónusát követik. „Tömör” ablakstílusnál és elmosás nélkül a régi tömör lap marad.
    - Buktató: QML-elemen belül a `top`, `left` stb. a horgonyvonalat jelenti, nem az ilyen nevű `id`-t; hiba nélkül üres értéket ad.
  - Húzás a fejlécnél (`startSystemMove`), dupla kattintásra teljes méret. A KWin ablakmenüje (fejlécen jobb kattintás) nincs meg.
