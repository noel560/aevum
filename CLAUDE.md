# Aevum

Saját, Arch-alapú Linux disztró: letisztult, macOS-szerű "liquid glass" kinézet, átlagembernek is olyan egyszerű, mint a Windows.

## Munkamód
- Magyarul válaszolj.
- Ne adj időbecslést.
- Commitolhatsz, amikor indokolt. Minden commit után pusholj.
- A commit üzenetek angolul legyenek (a régi magyar üzeneteket nem írjuk át). Ne kerüljön beléjük `Co-Authored-By`, munkamenet-link vagy más utalás az ügynökre; pull requestbe sem.
- A repó nyilvános lesz (GPL-3.0-or-later): titok, személyes adat és nem szabad licencű anyag ne kerüljön bele.
- A kódmegjegyzések angolul legyenek.
- Minden látható változtatásnál (új funkció, javítás, megváltozott viselkedés) bővítsd a `CHANGES.txt`-t ugyanabban a commitban: felülre egy rövid, hétköznapi sor angolul (`en:`) és magyarul (`hu:`). Ebből áll a Frissítés oldal „Mi változik?” ablaka és a GitHub-kiadás szövege; a régi bejegyzéseket ne írd át (lásd `session/csomagtarolo.md`, „Kiadási napló”).
- Minden, ami a GitHubon nyilvánosan látszik, angol: hibajegyek (cím, leírás, megjegyzés, címke), pull requestek, kiadások szövege, commit üzenetek, és amit a workflow az összefoglalóba vagy a naplóba ír. A repó magyar dokumentációja (`CLAUDE.md`, `TODO.md`, `docs/`) magyar marad.
- A végén írd le egyszerűen, lépésenként, magyarázva, hogyan lehet kipróbálni, az angol gombnevekkel. Mondd meg őszintén, mit próbáltál ki és mit nem.
- Átadhatóság: minden nagyobb lépés után frissítsd az érintett témafájlt (`docs/`), a `CLAUDE.md`-t csak akkor, ha általános dolog változott, és a `TODO.md` elején a „Hol tartunk” részt (állapot és következő lépés), hogy a munka bármikor átadható legyen a Codexnek (az `AGENTS.md`-n át ezeket olvassa).
- Új részletet a témafájlba (`docs/`) írj, ne a `CLAUDE.md`-be. Ide csak az kerüljön, ami minden feladathoz kell. Új témának új fájl és egy sor a „Témafájlok” táblázatba. `@`-hivatkozást ne használj, mert az minden munkamenetbe betöltené a fájlt.
- Munka előtt olvasd el a feladathoz tartozó témafájlt (lásd „Témafájlok”).

## Valódi gép
A fejlesztés a valódi gépen futó Aevumban folyik (`~/aevum`), nem VM-ben. A gépben benne van a Windows lemeze is, és nincs pillanatkép.
- Lemezre író próba (telepítő, particionálás, fájlrendszer készítése, lemezkép kiírása) csak emulált gépen futhat.
- Rendszert érintő parancs (`sudo`, csomag telepítése vagy törlése, indítómenü, bejelentkező) előtt kérdezz, és várd meg a választ.
- A kipróbálási lépéseket valódi gépre írd, visszaúttal (VMware-pillanatképre ne hivatkozz).
- A gépen a csomagból telepített Aevum fut: a repó módosítása abban magától nem jelenik meg, a fejlesztői telepítők pedig a `/usr/local`-ba
  teszik a repó változatát, a csomagé elé. Minden próbánál írd le, hogyan lehet visszaállni a csomagéra.

## Témafájlok
A részletes döntések, szabályok, próbamódok és témához kötött buktatók itt vannak. A „lásd …” hivatkozások egy másik témafájlra is mutathatnak; ha nem tudod, hol van valami: `grep -rn "kulcsszó" docs/`.

| Fájl | Miről szól | Mikor olvasd el |
| --- | --- | --- |
| `docs/sajat-appok.md` | ablakstílus (`WindowLook`), a saját appok közös ablaka (`AppWindow`) | bármelyik saját app ablakánál, új appnál |
| `docs/fajlok.md` | Fájlok: műveletek, Kuka, ZIP, meghajtók, titkosítás, hálózat, telefon, húzás | `shell/files/`, `shell/fajlok.qml`, `tools/files`; az asztali ikonoknál is |
| `docs/terminal.md` | Terminál: színsémák, zsh, prompt, billentyűk | `shell/terminal*`, `tools/term-history` |
| `docs/szovegszerkeszto.md` | Szövegszerkesztő: mentési szabályok, kódolás, helyesírás | `shell/editor*`, `tools/editor` |
| `docs/kepernyokep.md` | Képernyőkép: választó, mentés, billentyűk | `shell/Screenshot.qml`, `tools/screenshot` |
| `docs/aruhaz.md` | Áruház: Flatpak, az `aevum-store` segéd, ablak, automatikus frissítés | `shell/store*`, `tools/store`, `tests/flatpak` |
| `docs/gephaz.md` | Gépház: főoldal, oldalak, kereső, kijelzők, Super+P | `shell/settings/`, `shell/gephaz.qml`, `shell/Displays.qml`, `tools/accounts` |
| `docs/fajlvalaszto.md` | fájlválasztó és „Mivel nyissam meg?”, portál | `shell/chooser*`, `tools/portal`, `session/kde-open` |
| `docs/nyelv-elso-inditas.md` | nyelv, billentyűzetkiosztás, első indítás varázsló | `LocaleSettings.qml`, `shell/welcome*`, `tools/system-locale`, `tools/keyrow` |
| `docs/shell.md` | indítópult, Meta, kereső, billentyűparancsok, tálcaikonok, vágólap, médiabillentyűk, vezérlőközpont, felugrók animációja, kikapcsolt KDE-felületek | ezeknél, minden új felugrónál és globális billentyűnél |
| `docs/elrendezes.md` | `shell.json`, dokk, tálca, felső sáv, a felugrók és a zenevezérlő helye, a `tests/layout/run.sh` próbapad | `Layout.qml`, `Config.qml`, `Dock.qml`, `Taskbar.qml`, `Bar.qml`; minden beágyazott próba előtt |
| `docs/asztal.md` | asztali ikonok, az asztal jobb kattintásos menüje | `shell/desktop/`, `DesktopMenu.qml` |
| `docs/ertesitesek.md` | értesítések, naptár, más programok folyamatjelzője, kevés szabad hely | `Notifications.qml`, `Toasts.qml`, `CalendarPanel.qml`, `tools/jobs` |
| `docs/hang-zene.md` | rendszerhangok, hangcsomagok, zenevezérlő, a kártya színe a borítóból | `Sounds.qml`, `Media*.qml`, `Players.qml`, `tests/media` |
| `docs/energia.md` | leállítás, bekapcsológomb, akkumulátor, tétlenség, Energia oldal | `PowerDialog.qml`, `Battery.qml`, PowerDevil |
| `docs/glass.md` | glass effekt és javításai, üveg anyaga és szintjei, alkalmazkodó tónus, szövegszín a sávokon, telítettség, elmosás | `session/glass/`, `Glass.qml`, `Theme.qml`, `effects/`; minden üvegpanelnél és rajta lévő szövegnél |
| `docs/kinezet.md` | sötét és világos mód, KDE-alapbeállítások, ikontéma, ikonjelek (Lucide), kurzor, kiemelőszín, háttérkép | új ikonnál vagy színnél, `theme/`, `tools/accent`, `Wallpaper*.qml` |
| `docs/ablakkeret.md` | címsor, ablakgombok, a perem fénye, Alt+Tab | `theme/decoration/`, `theme/switcher/`, `theme/plasma/` |
| `docs/zar-bejelentkezo.md` | zárképernyő, SDDM, betöltőképernyő, KWallet, jelszókérő (polkit) | `theme/lock/`, `theme/login/`, `theme/common/`, `shell/splash.qml`, `shell/polkit.qml`, `tools/login-*`, `tools/wallet` |
| `docs/inditomenu.md` | saját GRUB-menü (az `aevum-backup` csomagban): működés, **visszaút, ha nem indul a gép**, próbák | `session/boot/`, `session/build-boot-theme.sh`, `session/install-boot-menu.sh`, `tests/boot/` |
| `docs/terv-bejelentkezo-grub.md` | jóváhagyott terv: üveg a bejelentkezőn és a zárképernyőn (kész), saját GRUB-menü; kockázatok | mielőtt ezekhez hozzányúlsz |
| `docs/terv-telepito.md` | jóváhagyott terv: saját telepítő, lemezválasztás a Windows mellett, driverek, ISO; **mi nem kerülhet még nyilvános ISO-ba** | telepítőnél, ISO-nál, driverfelismerésnél |
| `docs/telepito.md` | a telepítő segédje: mit vizsgál, mikor zárol egy lemezt, hogyan ír és mit tesz hiba után, próbák | `tools/installer`, `tests/install/guest-write.sh`, `written.py` |
| `docs/telepites-mentes.md` | telepítő, ISO, Btrfs-mentés, új gép | `session/install-arch.sh`, `tests/install/`, `session/aevum-logs`, `session/setup-dev.sh`, `session/files.sh`, `packaging/`, frissítés és mentés |
| `session/csomagtarolo.md` | saját csomagtároló: csomagok, kulcs, aláírás, kiadás a GitHubon | `packaging/`, `.github/`, `tests/release/`, új függőségnél, kiadásnál |
| `docs/latvanyterv.md` | melyik terv hol van, miben térünk el tőle | felület módosításánál, a `design/` használatakor |
| `docs/valodi-gep-proba.md` | valódi gépen még kipróbálandó lista | új funkció után (bővítsd), valódi gépes próbánál |

További leírások: `po/README.md` (fordítás), `session/aruhaz.md`, `session/mentes.md` (tervek, szakaszok), `session/uj-vm.md`, `session/valodi-gep.md` (telepítés valódi gépre, a Windows mellé), `session/zarkepernyo.md`, `session/bejelentkezo.md`, `session/kwallet.md` (visszaállítás TTY-ból).

## Eldöntött dolgok
- Compositor: KWin. Hyprland nem.
- Ablaklista: libtaskmanager (`org.kde.taskmanager`). Nem stabil API, ezért csak a `shell/Windows.qml` használja.
- Saját shell: Quickshell (QML) a felülethez, Rust a logikához. A plasmashell nem indul el, a KDE Gépház nem elérhető a felhasználónak.
- Saját gépház, áruház, első indítás varázsló.
- Saját fájlkezelő, terminál, szövegszerkesztő és képernyőkép-eszköz (nem témázott KDE-app). Az Aevumban a Fájlok kiváltja a Dolphint, a képernyőkép-eszköz a Spectacle-t, a Terminál a Konsole-t, a Szövegszerkesztő a KWrite-ot.
- A teendők, a KDE-s maradékok leltára és az ötletek: `TODO.md`.
- Nyelv: a forrásszövegek angolok, a magyar fordítás (`po/hu.po`), a rendszer nyelve dönt. gettext + `org.kde.ki18n` (a `qsTr` a Quickshellben nem tölt fordítást). Shellben `Tr.i18n("…")` (`shell/Tr.qml`), a zárképernyőn és a bejelentkezőn fájlonként `KI18nContext { id: tr }`. Szöveg módosítása után `po/update.sh`, a hiányzó magyart ugyanabban a commitban pótolni. Mondatot ne fűzz össze darabokból. Részletek: `po/README.md`. A látványterv magyar szövegei a `hu.po`-ban élnek tovább.
- Betű: Inter, terminálban JetBrains Mono (a Terminálban a Nerd Font változata). Ablakgombok alapból jobbra.
- Csomagok: a GitHub Releases-ből, aláírva. Saját kiadást csak a felhasználó indít, és a KWint, Qt-t, Plasmát vagy saját csomagot érintőt csak ő hagyja jóvá; a kis Arch-frissítés sikeres próba után, kulcs nélkül magától kimegy (`session/csomagtarolo.md`); a főkulcsot és a jelszavát az ügynök nem kéri és nem olvassa. ISO-t csak `--latest=false`-szal szabad kiadni, különben minden gép frissítése leáll.
- Apple ikon, betűtípus és háttérkép nem kerülhet a disztróba.

## Látványterv
A `design/index.html` a minta: a shell ennek a színeit, méreteit és viselkedését kövesse. Logó: `design/logo/`.

Az egyes tervek állapota és az eltérések a tervtől: `docs/latvanyterv.md`.

## Ismert buktatók
- Próbához külön WirePlumbert csak kikapcsolt hardverfigyeléssel indíts (`tests/sound/server.sh`): különben a valódi hangkártya keverőjét is átállítja.
- A Quickshell `FileView.setText` nem ír, ha a szöveg ugyanaz, mint amit legutóbb írt: ha a fájlt közben más kiürítette (a Gépház oldalkérése, a kivágás jele), előbb `setText("")` kell.
- A `GridView`/`ListView` a `currentIndex` sorának adja a fókuszt: a sorban lévő szerkesztőmező (helyben átnevezés) közben a nézet `currentIndex`-e legyen -1, és a `reuseItems` ki legyen kapcsolva.
- Qt-frissítés után (kisebb verzióváltásnál is) a `quickshell` csomagot újra kell építeni (privát Qt API; `session/build-quickshell.sh`, csak akkor épít, ha kell), amíg az Arch nem teszi meg, „built against Qt …” figyelmeztetést ír, és összeomolhat.
- QML-listában a sorból indított művelet, ami bezárja a listát, megsemmisíti a sort: a külső neveket előbb helyi változóba kell tenni (`settings/PickerRow.qml`).
- A beágyazott próbák saját D-Bus-beállítással fussanak (`session/proba-bus.conf`): a rendes munkamenetbusz portálokat indít, amik kijelző híján összeomlanak, és core dumpot hagynak.
- A KWin nem adja át a nyitott ablakok listáját a szokásos wlr/ext protokollon: a dokkhoz KWin script (D-Bus) vagy a libtaskmanager kell.
- KDE-s maradékok, amiket cserélni kell még: `TODO.md` „KDE-leltár”.
- Új telepítendő fájl a `session/files.sh`-ba kerül (nem az `install-*.sh`-ba): ebből készül a fejlesztői telepítés és a csomag is. Útvonal a forrásban mindig `/usr/local/…`.
- Az `utility`, `notification`, `dock` stb. névtéren kívül a KWin a rétegablakot közönséges ablaknak veszi, és a beépített `scale` effektje megjelenéskor animálja. Az elmosás ilyenkor második keretként, a panelhez képest jobbra lent látszik, és onnan csúszik a helyére. Ezért a háttér névtere `desktop`, a felső sávé és a dokké `dock`.
- Ne olvass egy kezelőben olyan tulajdonságot, ami ugyanabból a változásból számolódik (az Áruház `kind`-ja a `current`-ből): még a régi lehet. Így lépett kettőt vissza a keresőmező ürítése, „binding loop” figyelmeztetéssel.
- QML-ben a `visible` olvasva a tényleges láthatóság (rejtett szülőnél is `false`). Ha egy elem a saját szélességéből dől el, hogy látszik-e, a méretét ne a benne lévők `visible`-jéből számold, hanem az adatból, különben körbeér (így ugrált a Fájlok útvonalsávja).
- A HoverHandlert az egérre figyelő elemek szülőjére kell tenni: egy fölöttük lévő testvér elnyeli a hovert.
- A beágyazott KWin a valódi munkamenet logind-zárolását követi (a PID-je alapján is megtalálja): ha a valódi képernyő zárva van, a próba is azonnal zárol. Rendszerbusz nélkül indítva nem (`DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent`, a `--virtual` módnak nem kell). A `--no-lockscreen` mellett a ScreenShot2 fekete képet ad.
- A Quickshell-ablak (`FloatingWindow`) a KWin-szkriptből adott `frameGeometry`-t nem fogadja el; keskeny ablak próbájához a `shell/` egy másolata kell más `implicitWidth`-del.
- A fejlesztői shell a repóból fut és mentéskor újratölt (a csomagból telepített nem). Próbához beágyazott virtuális KWin használható (`dbus-run-session kwin_wayland --virtual`) külön `XDG_CONFIG_HOME` mappával, hogy a valódi beállítások ne változzanak. A nyitás-zárás képkockánként: `session/anim-proba.sh` (KWin ScreenShot2, `KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1`). A saját buszon önműködően induló szolgáltatások túlélik a próbát, ezeket le kell állítani.
- Quickshell: a `pixelSize` egész szám (11.5 esetén a komponens „is not a type” hibával nem töltődik be). Sikertelen újratöltés után a hibás típus megmaradhat a javítás után is: a shellt újra kell indítani.
- A `ListView` a sorait `z: 1`-re teszi: ami a `contentItem`-ben a sorok fölé kell, annak nagyobb `z` kell.
- `containmentMask`-ként JS-objektum csak típusos függvénnyel működik (`function contains(point: point): bool`), különben „does not have an invokable contains method”.
- QML-ben (Qt 6) a tulajdonságból kiolvasott `rect`/`point` (`const t = win.target`) nem másolat: hivatkozás, ami a tulajdonság változásakor az új értéket adja. Ha utána módosul, amitől a tulajdonság függ, előbb másolni kell (`Qt.rect(t.x, …)`); így nem működött a képernyőkép területkijelölése.
- Az `Image` a `sourceSize` változásakor újratölt, és közben üres (`asynchronous: false` mellett is): ha a gyökérelem előbb kisebb (a kscreenlocker 800×600-zal indul), egy-két üres képkocka kimegy. Ott a méret a kijelzőé legyen (`Screen.width`), és `retainWhileLoading: true`.
- QtCore `Settings`: kötésben olvasva (`value()`) még a `location` beállítása előtt fut, és az alapértéket adja („Failed to initialize QSettings”); `Component.onCompleted`-ben kell olvasni.
- `busctl call` argumentumai előtt `--` kell: a `-1` vagy egy „-”-szal kezdődő fájlnév különben kapcsoló.
- A felhasználó D-Bus-a és systemd-je túléli a kijelentkezést, ha a felhasználónak más is fut (SSH, terminálprogram), és új szolgáltatásfájlt maguktól nem vesznek észre. Új D-Bus-szolgáltatás vagy egység telepítése után `ReloadConfig` és `daemon-reload` kell (az `install-dev.sh` megteszi), különben „The name is not activatable” (így fagyott le a Firefox a fájlablakra várva).
- Aevum munkamenetben fejlesztve az élő shell is azonnal betölti a mentett kódot: ami D-Bus-on vagy beállításfájlba ír, az a valódi beállításokat módosítja, mielőtt a próba lefutna.

## Szakaszok
- [x] 0. Fejlesztői környezet: Arch + KDE Plasma (Wayland) VMware-ben
- [x] 1. Üres asztal: saját munkamenet plasmashell nélkül, egyszerű felső sáv órával. A Plasma munkamenet maradjon meg tartaléknak.
- [x] 2. Kockázatok: glass effekt, ablaklista a dokkon, ablakgombok, zárképernyő
- [ ] 3. Shell: téma, dokk (kész), indítópult (kész), keresés (kész), vezérlőközpont (kész), értesítések és naptár (kész), ablakváltó (kész)
- [ ] 4. Appok: gépház, üdvözlő, áruház; saját fájlkezelő, terminál és képernyőkép-eszköz
- [ ] 5. Disztró: mentés/visszaállítás, telepítő, ISO, próba valódi gépeken

A VM-ben a blur és a sebesség nem mérvadó: a glass effektet valódi gépen is ki kell próbálni.

## Mappák
`design/` (látványterv), `session/` (munkamenet, fejlesztői telepítő), `shell/` (QML), `tools/` (Rust), `theme/`, `effects/` (KWin-effektek), `po/` (fordítások), `packaging/` (pacman-csomagok), `iso/`, `docs/` (témafájlok)
