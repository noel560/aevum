# Mentett jelszavak (KWallet)

A programok (Chrome, VS Code, Electron-appok, `git` libsecret-tel, Flatpak-appok) a mentett
jelszavaikat a KWalletbe teszik (`ksecretd`, Secret Service). Az Aevumban ez a `kdewallet` nevű
tároló, és a belépési jelszó nyitja. A KDE varázslója (GPG-s alapbeállítással) így nem jön elő.

## Hogyan működik

- **Jelszavas belépés:** a `kwallet-pam` (a `sudo session/install-dev.sh` telepíti) a belépési
  jelszóból kulcsot képez (`kdewallet.salt`), és PAM-módban elindítja a `ksecretd`-t. Az
  `aevum-session --inner` a `pam_kwallet_init`-tel átadja neki a munkamenet környezetét, ekkor
  kinyitja a tárolót. Ha még nincs tároló, Blowfish-sel létrehozza, kérdés nélkül.
- **PAM-fájlok:** nem írjuk át őket. Az `/etc/pam.d/sddm` és az `/etc/pam.d/sddm-autologin` az
  `sddm` csomagé, és már tartalmazza a `-auth optional pam_kwallet5.so` és a
  `-session optional pam_kwallet5.so auto_start` sort. A sor eleji `-` miatt a modul hiányában
  kimaradnak, ezért a `kwallet-pam` csomag telepítése kapcsolja be őket. `optional` modul, a
  belépést nem akadályozhatja meg.
- **Automatikus belépés:** nincs jelszó, a PAM nem nyit. A Fiókok oldal bekapcsoláskor kérdez:
  - *Induláskor egyszer kéri* (alap): a tároló a belépési jelszóval védett. Indulás után az első
    program, amelyiknek mentett jelszó kell, egyszer kéri (egyelőre a KDE ablakában).
  - *Jelszó nélkül*: üres jelszavú tároló, soha nem kér. A lemezen gyakorlatilag titkosítatlan:
    aki a géphez vagy a lemezéhez hozzáfér (pl. lopás után), elolvassa.
  Kikapcsoláskor a jelszó nélküli tárolót újra a belépési jelszó védi.
- **Jelszócsere:** a Fiókok oldal a `passwd` után a tárolót is átállítja
  (`/usr/local/lib/aevum/aevum-wallet change`). A KWallet ezt csak saját ablakkal tudná, ezért a
  segéd (`tools/wallet`) maga titkosítja újra a fájlt: leállítja a `ksecretd`-t (kilépéskor kiírja
  a nyitott tárolót), átírja a fájlt, majd PAM-módban, az új kulccsal indítja újra.
- **Fájlok:** `~/.local/share/kwalletd/kdewallet.kwl`, `kdewallet.salt`,
  `kdewallet_attributes.json`; beállítás: `~/.config/kwalletrc`. A Plasma munkamenet ugyanezt a
  tárolót nyitja.

## Ha a jelszót terminálban változtattad meg

A tároló ilyenkor a régi jelszónál marad, és minden belépés után a KDE ablakában kéri azt.
Átállítás (a jelszavak nem kerülnek a parancselőzménybe):

    read -rs -p 'Régi jelszó: ' a; echo; read -rs -p 'Új jelszó: ' b; echo
    printf '%s\n%s\n' "$a" "$b" | /usr/local/lib/aevum/aevum-wallet change; echo $?; unset a b

`0`: kész; `2`: az új jelszó nem a belépési jelszó; `3`: a tárolónak egyik sem a jelszava.

## Visszaállítás TTY-ból

Konzol: Ctrl+Alt+F3 (VMware-ben Ctrl+Alt+Space, a Space-t elengedni, majd F3), belépés.

1. **A PAM-os nyitás kikapcsolása:**

       sudo pacman -R kwallet-pam

   A PAM-sorok maradnak, a hiányzó modul miatt kimaradnak. A következő belépéstől a tároló
   minden munkamenetben a KDE ablakában kéri a jelszót. Ha a csomagot meg akarod tartani, a két
   `pam_kwallet5.so` sort tedd megjegyzésbe (`#`) az `/etc/pam.d/sddm` és az
   `/etc/pam.d/sddm-autologin` fájlban (`sudo nano …`). Az `sddm` frissítése ilyenkor `.pacnew`
   fájlt hagy, a módosított fájl marad.
2. **Ha a tároló nem nyílik, és a jelszavát sem tudod:** tedd félre a mappát.

       mv ~/.local/share/kwalletd ~/kwalletd-felretett

   A következő jelszavas belépéskor új, üres tároló jön létre. A mentett jelszavak a félretett
   mappában maradnak; a régi jelszóval visszahozhatók (a mappát vissza kell nevezni).
3. Kilépés a konzolról (`exit`), vissza a grafikus felületre: Ctrl+Alt+F1 vagy F2.

## Próba

- Beágyazott KWinben, saját buszon: a segéd a valódi `ksecretd`-t indítja PAM-módban
  (`AEVUM_WALLET_CHKPWD`: hamis jelszó-ellenőrző, `AEVUM_WALLET_NO_SCOPE`: `systemd-run` nélkül,
  `AEVUM_WALLET_DEBUG`: a `ksecretd` üzenetei; a Qt-naplóhoz `QT_FORCE_STDERR_LOGGING=1`).
  `secret-tool store`/`lookup` mutatja, kér-e jelszót. Ki volt próbálva: létrehozás, jelszócsere,
  jelszó nélküli mód és vissza, és hogy a sima `ksecretd` saját ablaka elfogadja-e az új jelszót.
- A valódi PAM-út (`kwallet-pam` + SDDM) csak telepítés után próbálható.
