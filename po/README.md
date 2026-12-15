# Fordítások

A forrásszövegek angolok, minden nyelv egy `po/<nyelv>.po` fájl. A rendszer nyelve dönti el,
melyik látszik; amelyik nyelvhez nincs fájl, ott az angol.

## Váltás a VM-ben

Egyszer, hogy a magyar nyelvi beállítás meglegyen, és a fordítások települjenek:

    sudo sed -i 's/^#hu_HU.UTF-8 UTF-8/hu_HU.UTF-8 UTF-8/' /etc/locale.gen
    sudo locale-gen
    cd ~/aevum && sudo session/install-dev.sh

Magyar:

    sudo localectl set-locale LANG=hu_HU.UTF-8
    reboot

Angol:

    sudo localectl set-locale LANG=en_US.UTF-8
    reboot

Ugyanez a Gépház „Nyelv és billentyűzet” oldalán is megy (`install-dev.sh` után), az a két
nyelvet le is generálja.

A beállítás az egész rendszerre szól (a Plasma munkamenetre és a KDE appokra is).
A billentyűzetkiosztást nem változtatja meg.

A bejelentkező újraindítás nélkül is megnézhető magyarul: `LANGUAGE=hu session/install-login.sh --preview`
(a dátum ilyenkor a rendszer nyelvén marad).

A zárképernyő és a bejelentkező QML-je telepített másolat: kódmódosítás után
`sudo session/install-lock.sh`, illetve `sudo session/install-login.sh`.

## Szöveg módosítása

1. A kódban angolul: `Tr.i18n("Shut Down")`, paraméterrel `Tr.i18n("Low battery: %1%", percent)`,
   magyarázó környezettel `Tr.i18nc("name of a wallpaper", "Mint")`.
2. `po/update.sh` – frissíti a sablont és a `.po` fájlokat, és kiírja, ami hiányzik.
3. A hiányzó `msgstr` sorok kitöltése (a `#, fuzzy` jelölést törölni kell).
4. `sudo session/install-dev.sh`, majd a shell újraindítása:
   `systemctl --user restart aevum-shell`.

A Rust-segédek közül az `aevum-jobs` maga küld értesítést: ott `i18n("…", &[…])`,
`i18nc("környezet", "…", &[…])`, `i18np("egy", "több", n, &[…])` (`tools/jobs/src/tr.rs`, glibc
gettext ugyanabból a katalógusból); a `po/update.sh` ezeket is kigyűjti. Új Rust-forrásmappát a
`po/update.sh`-ban kell felvenni.

## Új nyelv

1. `msginit --no-translator -l de_DE -i po/aevum.pot -o po/de.po`
2. A fájl kitöltése (szövegszerkesztővel vagy Poedittel). A dátum- és időformátumok is
   fordítandó szövegek (Qt formátum, pl. `MMM d`).
3. `po/update.sh`, majd `sudo session/install-dev.sh`. Kódot nem kell módosítani.
4. Néhány fájlba a fordítás közvetlenül kerül (`Name[de]=` és társai):
   `session/org.aevum.settings.desktop`, `session/aevum.desktop`,
   `session/org.aevum.login-mode.policy`, `theme/login/metadata.desktop`, a `theme/` és a
   `session/effects/` alatti `metadata.json` fájlok.
