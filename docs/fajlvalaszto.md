# Fájlválasztó és „Mivel nyissam meg?” (portál)

## Döntések és leírás
- Fájlválasztó és „Mivel nyissam meg?” (`shell/chooser.qml`, `shell/chooser/`): a portál saját háttere (`tools/portal`, `org.freedesktop.impl.portal.desktop.aevum`, `session/portal/`). Kérésenként külön Quickshell-folyamat (`org.aevum.chooser`), a kérés és a válasz környezeti változóban, illetve fájlban megy. A többi portál (képernyőmegosztás stb.) marad a KDE-é, és ha a mi hátterünk nincs, a fájlablak is.
  - Qt-programok: `PLASMA_INTEGRATION_USE_PORTAL=1`, GTK: `GTK_USE_PORTAL=1`, `GDK_DEBUG=portals` (`session/aevum-session`, csak az Aevum munkamenetben).
  - Ismeretlen fájl `xdg-open`-nel: `session/kde-open` (`/usr/local/lib/aevum/bin/`, csak az Aevum munkamenet `PATH`-jában) ilyenkor az `aevum-portal open` parancsot futtatja a KDE ablaka helyett; minden más a `/usr/bin/kde-open`-é.
  - A „mindig ezzel” kapcsoló `xdg-mime default`-ot ír; a felismeretlen (`application/octet-stream`) fájloknál nincs.
  - Nem cserélhető le: a KDE-programok saját „Megnyitás ezzel” ablaka (Dolphin; a `plasma-integration` a `desktop.kde` szolgáltatás `ChooseApplicationPrivate` hívását névre szólóan végzi, a nevet átvenni nem érdemes, mert a képernyőmegosztás is azon van); a nem „native” GTK-párbeszédek (`GtkFileChooserDialog`); a saját Qt-t vagy eszköztárat hozó programok ablakai.
  - Korlát: az ablak nem tapad a hívó ablakhoz (nem modális), és hálózati helyeket (smb) nem mutat.
  - Próba: beágyazott KWinben saját buszon `xdg-desktop-portal` + `aevum-portal` (`AEVUM_CHOOSER_QML` a repóra); a hívó maradjon a buszon, amíg a válasz megjön (`gdbus call` után a portál eldobja a kérést).
  - Környezet (`session/aevum-session`): a portál már a KWin indulása alatt elindulhat (D-Bus-aktiválás), ezért a kijelzőtől nem függő változók (`XDG_CURRENT_DESKTOP`, `XDG_CONFIG_DIRS`, …) még a KWin előtt, a `WAYLAND_DISPLAY`, `DISPLAY`, `XAUTHORITY` az `--inner`-ben megy át a systemd-nek és a D-Busnak; utána a futó portál és háttereinek újraindítása (`try-restart`, egy korábbi munkamenetből itt maradt is). E nélkül a portál nem az `aevum-portals.conf`-ot olvassa, és GTK-s ablak jön. A takarítás a KWin kilépése után is lefut (ha el sem indult).
  - Próba: `xdg-desktop-portal -v` saját buszon (`session/proba-bus.conf`), `XDG_CURRENT_DESKTOP=Aevum:KDE`: „Using portal configuration file … aevum-portals.conf”.
