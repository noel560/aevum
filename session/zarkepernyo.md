# Zárképernyő

A KWin zárolója (kscreenlocker) fut Aevum-témával. Saját Quickshell zár nem lehetséges:
a KWin nem ismeri az `ext-session-lock` protokollt.

- Telepítés: `sudo session/install-lock.sh`, majd ki- és bejelentkezés.
  A repóban módosítás után újra kell futtatni (másolat, nem link).
- Csomagból telepített gépen, próbának: `sudo session/install-lock.sh --try`, vissza: `--remove`, mindkettő után
  ki- és bejelentkezés.
- Zárolás: rendszermenü → Zárolás, vagy Meta+L. Tétlenség és alvás után magától is zár.
- Próba zárolás nélkül:
  `session/install-lock.sh --stage /tmp/aevum-lock && /usr/lib/kscreenlocker_greet --testing --shell /tmp/aevum-lock`
- A jelszómező automatikus próbája (beágyazott KWin, hamis PAM: a jó jelszó „jo”, a valódi
  jelszó és a pam_faillock számlálója nem érintett): `session/lock-proba.sh`; két kijelzővel, amelyek közben eltűnnek és visszajönnek:
  `session/lock-screens-proba.sh`

## Ha kizár

**Az első próba előtt** jelentkezz be egy konzolon, és hagyd nyitva: Ctrl+Alt+F3.
VMware-ben, ha a gazdagép elkapja: nyomd le a Ctrl+Alt+Space-t, a Space-t engedd el,
a Ctrl+Alt-ot tartsd, és nyomj F3-at.

1. **Feloldás jelszó nélkül** a konzolról:

       loginctl list-sessions          # az a sor kell, ahol seat0 és tty1 áll
       loginctl unlock-session SZÁM

   Vissza az asztalra: Ctrl+Alt+F1. Ez akkor is jó, ha fekete képernyő látszik
   angol hibaszöveggel (összeomlott zároló).

2. **A jó jelszót sem fogadja el:** 3 hibás próba után a rendszer 10 percre letilt
   (a konzolos bejelentkezést is). Várj, vagy a nyitva hagyott konzolon:
   `faillock --user "$USER" --reset`

3. **A saját téma a hibás:** `sudo session/install-lock.sh --remove` – a következő zárolásnál
   a beépített egyszerű zároló jön. Sudo nélkül:
   `mkdir -p ~/.config/aevum && touch ~/.config/aevum/no-lockscreen`, ez a következő
   bejelentkezéstől a KDE alap zárképernyőjét adja.

4. **Végső esetben:** `loginctl terminate-session SZÁM` (a mentetlen munka elvész),
   vagy újraindítás. A Plasma (Wayland) munkamenetet ez a téma nem érinti.
