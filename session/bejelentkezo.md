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

## Ha nem jön be

**Az első próba előtt** nézd meg, hogy be tudsz-e lépni egy konzolon: Ctrl+Alt+F3.
VMware-ben, ha a gazdagép elkapja: nyomd le a Ctrl+Alt+Space-t, a Space-t engedd el,
a Ctrl+Alt-ot tartsd, és nyomj F3-at.

A konzolon jelentkezz be, majd:

    sudo rm /etc/sddm.conf.d/10-aevum.conf
    sudo systemctl restart sddm

Visszajön az SDDM alap bejelentkezője. Az újraindítás a futó grafikus munkamenetet is
bezárja, a mentetlen munka elvész.

- Ha a téma be sem töltődik, az SDDM magától a beépített tartalékot mutatja, hibaüzenettel.
  Ha betöltődik, de rosszul működik, a fenti két parancs kell.
- Ha a jó jelszót sem fogadja el: 3 hibás próba után a rendszer 10 percre letilt (a konzolon
  is). Várj, vagy a már bejelentkezett konzolon: `faillock --user "$USER" --reset`
- Ha a kurzor vagy a képernyő teljesen eltűnt, a Ctrl+Alt+F3 akkor is működik.
