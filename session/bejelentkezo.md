# Bejelentkező képernyő

SDDM-téma (`theme/login/`). A közös elemeket (`theme/common/`) a zárképernyő is használja.

1. **Előnézet** (sudo nélkül, semmit nem módosít): `session/install-login.sh --preview`
   A kinézetet mutatja. A bejelentkezést, az alvást és a leállítást nem hajtja végre.
2. **Telepítés:** `sudo session/install-login.sh`
3. **Bekapcsolás:** `sudo session/install-login.sh --enable`, majd kijelentkezés.

A repóban módosítás után a telepítést újra kell futtatni (másolat, nem link).
Sötét háttér: `/usr/share/sddm/themes/aevum/theme.conf.user` → `[General]`, `dark=true`
(a shell írja a sötét/világos váltáskor, a `tools/login-mode` segéddel; a telepítő megtartja).
Háttérkép: `/var/lib/aevum/login/` (`wallpaper.conf`, saját képnél `picture.png`), a shell
írja a Gépházban választott háttérből a `tools/login-wallpaper` segéddel. Ha nincs, az alap
háttér látszik. Előnézet másik mappával: `AEVUM_LOGIN_WALLPAPER_DIR=<mappa> session/install-login.sh --preview`.

A bejelentkező a KWinen fut (`session/aevum-login.conf`), és a Gépházban beállított kijelzőkkel
jön fel: `docs/zar-bejelentkezo.md`. Fejlesztői gépen ehhez előbb `sudo session/install-dev.sh` kell,
utána az `--enable`; nélküle a téma a régi módon, Xorgon fut.

## Ha nem jön be: vissza a konzolról

A **konzol** egy fekete, szöveges képernyő, ami akkor is működik, ha a bejelentkező nem. Itt két
paranccsal vissza lehet állni a régi bejelentkezőre (Xorg). A fájljaid és a beállításaid megmaradnak.

### Egyszer próbáld ki előre, amikor még minden jó
1. Mentsd el a munkádat.
2. Nyomd le egyszerre: **Ctrl + Alt + F3**. (Laptopon lehet, hogy az **Fn** is kell hozzá.)
   VMware-ben, ha nem történik semmi: tartsd lenyomva a **Ctrl + Alt**-ot, nyomd meg és engedd el a
   **szóközt**, és a Ctrl + Alt-ot végig tartva nyomd meg az **F3**-at.
3. Fekete képernyő jön, az alján ez: `login:`. Írd be a felhasználóneved, **Enter**.
4. `Password:` – írd be a jelszavad, **Enter**. Gépelés közben **semmi nem látszik**, csillag sem; ez így jó.
5. Ha megjelenik egy `$` végű sor, bent vagy. Írd be, hogy `exit`, **Enter**: ezzel kiléptél.
6. Vissza az asztalra: **Ctrl + Alt + F2**, ha az nem az, akkor **F1** vagy **F7**.

Ha a jelszavadat nem fogadja el, valószínűleg más a konzol billentyűzete: az angolon a **z** és az **y**
helyet cserél, és a számok meg a jelek is máshol vannak. Ezt most érdemes kideríteni, nem bajban.

### Ha a bejelentkező nem jön fel vagy nem használható
Előbb várj egy kicsit: ha a KWin nem indul el, a bejelentkező magától feljön a régi módon. Ha nem:

1. **Ctrl + Alt + F3**, majd belépés, ahogy fent.
2. Írd be, **Enter**, majd a jelszavad (most sem látszik), megint **Enter**:

       sudo aevum-login x11

   Ezt írja ki: „Kész: a bejelentkező a régi módon, Xorgon fog futni.”
3. Írd be, **Enter**:

       sudo systemctl restart sddm

   Ez a nyitott asztalt is bezárja, a mentetlen munka elvész.
4. Pár másodperc múlva ott a bejelentkező. Jelszóíráskor nézd meg a jobb felső sarokban a kiosztást (**HU** vagy **US**).
   Ha a kép a szöveges konzol marad: **Ctrl + Alt + F1**.

Ez újraindítás után is így marad. A kijelzők sorrendjét és méretezését ilyenkor nem követi; belépés után
az asztalon minden a megszokott.

**Vissza az új bejelentkezőre** (terminálból is): `sudo aevum-login wayland`, majd kijelentkezés és a gép újraindítása.
**Melyik van most:** `aevum-login`

### Ha az `aevum-login` parancs sincs meg
Ugyanaz kézzel, egy sorban:

    printf '[General]\nDisplayServer=x11\n' | sudo tee /etc/sddm.conf.d/zz-aevum-login-x11.conf

majd `sudo systemctl restart sddm`.

### Ha a régi módon sem jó
Akkor a témával van baj. Egy másik témával:

    printf '[General]\nDisplayServer=x11\n[Theme]\nCurrent=\n' | sudo tee /etc/sddm.conf.d/zz-aevum-login-x11.conf

majd `sudo systemctl restart sddm`: az SDDM saját, egyszerű bejelentkezője jön. Vissza: `sudo aevum-login wayland`.

### Tudnivalók
- Ha a téma be sem töltődik, az SDDM magától a beépített tartalékot mutatja, hibaüzenettel.
- Ha a jó jelszót sem fogadja el: 3 hibás próba után a rendszer 10 percre letilt (a konzolon
  is). Várj, vagy a már bejelentkezett konzolon: `faillock --user "$USER" --reset`
- Mi történt: `journalctl -b -u sddm` és `journalctl -b | grep aevum-login-kwin`.
