# Ablakstílus és a saját appok ablaka

## Döntések és leírás
- Ablakstílus (`shell/WindowLook.qml`): `glass`, `mixed` (alap) vagy `solid`, a `~/.config/aevum/decoration.conf`-ban a gombok oldala mellett (`style=`, `buttons=`), mert az ablakkeret is olvassa; váltáskor KWin `reconfigure`.
  - Teljesen csak a saját appjainkra hat: áttetsző ablak és elmosás (`AppWindow.qml` adja, a színek a `WindowLook`-ból).
  - Más programok tartalma nem lehet áttetsző: a Breeze nem tudja, ehhez saját widgetstílus (pl. Kvantum-téma) kellene; nincs tervben. „Üveg” stílusban az ablakkeretük címsora áttetsző (0.68-as fedés).
  - Elmosás nélkül (sem glass, sem KWin blur) minden tömör, és a választó nem látszik. Ha csak a glass hiányzik, a KWin blur marad, sűrűbb fedéssel.
- Saját appok ablaka (`shell/AppWindow.qml`): oldalsáv teljes magasságban, mellette a fejléc (vissza/előre: `History.qml`, cím, ablakgombok: `WindowButtons.qml`) és a tartalom; `page` változásakor áttűnés és felcsúszás (350 ms, `Theme.ease`). Új saját app (terminál, fájlkezelő is) ebből induljon, az app id-je `org.aevum.`-mal kezdődjön (`//@ pragma AppId`).
  - A mi ablakkeretünk az `org.aevum.*` ablakokra nem rajzol címsort (árnyék, perem, lekerekítés, átméretezés marad). Ezt a munkamenet az `AEVUM_APP_FRAME=1`-gyel jelzi (`install-decoration.sh` utáni bejelentkezéstől); enélkül a KWin címsora marad, és a fejlécben nincsenek ablakgombok.
  - `AppWindow.paneColor`: a lap (fejléc és tartalom) saját színe (a Terminál); `AppWindow.background`: saját ablakszín.
  - Ha a Tab-bal elért elem (`activeFocusOnTab`) a lap látható részén kívül esik, az `AppWindow` odagörget; a lapoknak ezzel nincs dolguk. Ami az ablak fölé nyílik (`overlay`), tartsa magánál a Tab-ot, különben a mögötte lévő gombokat lehet vele nyomni (`store/Shots.qml`).
  - Húzás a fejlécnél (`startSystemMove`), dupla kattintásra teljes méret. A KWin ablakmenüje (fejlécen jobb kattintás) nincs meg.
