# Aevum

Saját, Arch-alapú Linux disztró: letisztult, macOS-szerű "liquid glass" kinézet, átlagembernek is olyan egyszerű, mint a Windows.

## Munkamód
- Magyarul válaszolj.
- Ne adj időbecslést.
- Commitolhatsz, amikor indokolt. Minden commit után pusholj.
- A commit üzenetek angolul legyenek (a régi magyar üzeneteket nem írjuk át).
- A kódmegjegyzések angolul legyenek.

## Eldöntött dolgok
- Compositor: KWin. Hyprland nem.
- Ablaklista: libtaskmanager (`org.kde.taskmanager`). Nem stabil API, ezért csak a `shell/Windows.qml` használja.
- Saját shell: Quickshell (QML) a felülethez, Rust a logikához. A plasmashell nem indul el, a KDE Gépház nem elérhető a felhasználónak.
- Saját gépház, áruház, első indítás varázsló.
- Nyelv: a forrásszövegek angolok, a magyar fordítás (`po/hu.po`), a rendszer nyelve dönt. gettext + `org.kde.ki18n` (a `qsTr` a Quickshellben nem tölt fordítást). Shellben `Tr.i18n("…")` (`shell/Tr.qml`), a zárképernyőn és a bejelentkezőn fájlonként `KI18nContext { id: tr }`. Szöveg módosítása után `po/update.sh`, a hiányzó magyart ugyanabban a commitban pótolni. Mondatot ne fűzz össze darabokból. Részletek: `po/README.md`. A látványterv magyar szövegei a `hu.po`-ban élnek tovább.
- Telepítő: Calamares. ISO: archiso. Frissítés előtt Btrfs-mentés, egy kattintásos visszaállítás.
- Ablakstílus (`shell/WindowLook.qml`): `glass`, `mixed` (alap) vagy `solid`, a `~/.config/aevum/decoration.conf`-ban a gombok oldala mellett (`style=`, `buttons=`), mert az ablakkeret is olvassa; váltáskor KWin `reconfigure`.
  - Teljesen csak a saját appjainkra hat: áttetsző ablak és elmosás (`AppWindow.qml` adja, a színek a `WindowLook`-ból).
  - Más programok tartalma nem lehet áttetsző: a Breeze nem tudja, ehhez saját widgetstílus (pl. Kvantum-téma) kellene; nincs tervben. „Üveg” stílusban az ablakkeretük címsora áttetsző (0.68-as fedés).
  - Elmosás nélkül (sem glass, sem KWin blur) minden tömör, és a választó nem látszik. Ha csak a glass hiányzik, a KWin blur marad, sűrűbb fedéssel.
- Saját appok ablaka (`shell/AppWindow.qml`): oldalsáv teljes magasságban, mellette a fejléc (vissza/előre: `History.qml`, cím, ablakgombok: `WindowButtons.qml`) és a tartalom; `page` változásakor áttűnés és felcsúszás (350 ms, `Theme.ease`). Új saját app (terminál, fájlkezelő is) ebből induljon, az app id-je `org.aevum.`-mal kezdődjön (`//@ pragma AppId`).
  - A mi ablakkeretünk az `org.aevum.*` ablakokra nem rajzol címsort (árnyék, perem, lekerekítés, átméretezés marad). Ezt a munkamenet az `AEVUM_APP_FRAME=1`-gyel jelzi (`install-decoration.sh` utáni bejelentkezéstől); enélkül a KWin címsora marad, és a fejlécben nincsenek ablakgombok.
  - Húzás a fejlécnél (`startSystemMove`), dupla kattintásra teljes méret. A KWin ablakmenüje (fejlécen jobb kattintás) nincs meg.
- Glass effekt: https://github.com/4v3ngR/kwin-effects-glass
  - Csak az Aevum munkamenetben: saját pluginmappa és `session/glass/kwinrc` (`session/install-glass.sh`). KWin-frissítés után újra kell fordítani. Kikapcsolás: `~/.config/aevum/no-glass`.
- Telítettség: saját KWin-effekt (`effects/saturation/`, a shader a pluginba fordítva; GPL, a README köszönetnyilvánítása marad), `session/install-saturation.sh`, csak az Aevum munkamenetben, saját pluginmappa. A glasstól független (kikapcsolás: `~/.config/aevum/no-saturation`). KWin-frissítés után újra kell fordítani. D-Bus: `org.aevum.Saturation` `/Saturation`, `setSaturation` 0.5–2.0. Az értéket az effekt menti (`~/.config/aevum/saturation.conf`) és olvassa (betöltéskor, `reconfigureEffect`-re). 100%-on nem aktív. Ablakonként hat (`OffscreenEffect`), a láncban az elmosás után (99), ezért a háttér nem telítődik kétszer. Próba pixelértékekkel: `session/saturation-proba.sh`.
- Címsor és ablakgombok: saját KDecoration3 plugin (`theme/decoration/`, `session/install-decoration.sh`), csak az Aevum munkamenetben. `kdecoration`-frissítés után újra kell fordítani. A sötét/világos mód az ablak színsémáját követi. Bal oldali gombok: `~/.config/aevum/decoration.conf` → `buttons=left` (a KWin gombsorrendje közös a Plasmával, ezért nem azt használja).
- Zárképernyő: a KWin kscreenlockere saját témával (`theme/lock/`, `session/install-lock.sh`), csak az Aevum munkamenetben. Quickshell `WlSessionLock` nem használható (a KWin nem ad `ext-session-lock`-ot). Mentőutak: `session/zarkepernyo.md`.
- Bejelentkező képernyő: SDDM-téma (`theme/login/`, `session/install-login.sh`), mindkét munkamenetet fogadja. A telepítés (másolat) és a bekapcsolás (`--enable`) külön lépés, előnézet: `--preview`. A zárképernyővel közös elemek: `theme/common/`. A felhasználó színsémáját nem látja: `theme.conf` `dark`, ezt a `theme.conf.user` írja felül (lásd Bejelentkező módja). greetd nem (a felhasználó- és munkamenetkezelést nekünk kellene megírni). Visszaállítás TTY-ból: `session/bejelentkezo.md`.
- Sötét és világos mód a KDE színsémából jön (`plasma-apply-colorscheme`), a shell, az appok, a címsor és a zárképernyő ezt követi. Közös a Plasma munkamenettel; ez elfogadott. A shell nem tárolja külön.
- KDE-alapbeállítások (ikontéma, widgetstílus, betűk): `session/defaults/kdeglobals`, csak az Aevum munkamenet `XDG_CONFIG_DIRS`-ében, zárolva (`[$i]`), így a Plasmában választottak nem hatnak rá. A színséma ott csak alapérték. Módosítás után `sudo session/install-dev.sh` és újbóli bejelentkezés.
- A shell beállításai: `~/.config/aevum/shell.json` (`shell/Config.qml`: üveg sűrűsége, dokkméret, nagyítás, dokk elrejtése, Kuka a dokkon, másodpercek az órán, rögzített appok). Élőben követi; a gépház is ezt írja.
- Kiemelőszín: `~/.config/aevum/accent.conf` (`accent=#rrggbb`, `Config.setAccent`), külön INI, mert a zárképernyő és az ablakváltó is olvassa (`QtCore.Settings`). Gépház: Megjelenés (`settings/AccentPicker.qml`: a terv öt színe és egyéni). A `shell/accent.js` az egyéni színt olvasható tartományba sötétíti vagy világosítja, ezért a kiemelőszínen mindenhol fehér a szöveg. A KDE-programok színe nem változik. A bejelentkező alapszínű marad (a felhasználó mappáját nem látja).
- Indítópult (`shell/Launcher.qml`, `shell/Apps.qml`): tiltólista rejti el a technikai eszközöket (`Apps.hidden`), így a később telepített appok megjelennek. Az alapappok neve és keresőszavai `Apps.known`. Indítás `kstart`-tal (saját scope, a shell újraindítása nem zárja be).
- Meta billentyű (`shell/Shortcuts.qml`): a shell a plasmashell „activate application launcher” globális műveletét szolgálja ki a kglobalaccelen, `gdbus`-szal. Új kötést nem vesz fel, az alapértéket nem írja, a Plasma beállítása nem változik.
- Kereső (`shell/Search.qml`, parancsok: `shell/Commands.qml`): **Meta+Space** (a tervben Ctrl+K, az az appoké marad). Saját `aevum` → `search` globális művelet (`shell/Shortcuts.qml`), ez új `[aevum]` bejegyzés a közös `kglobalshortcutsrc`-ben. Programok és rendszerparancsok, a felső sáv nagyító gombja is nyitja (`qs ipc call search toggle`). Újraindítás, leállítás, kijelentkezés csak második Enterre vagy kattintásra.
- Billentyűparancsok: a KWin csak a `~/.config/kglobalshortcutsrc`-t olvassa (közös a Plasmával), ezért a munkamenet cseréli (`session/aevum-shortcuts enter` a KWin előtt, `leave` utána; az Aevumé `~/.config/aevum/kglobalshortcutsrc`, az első induláskor a Plasmáé másolata, a KDE-ablakot nyitó kötések nélkül). A félretett `kglobalshortcutsrc.plasma` a jelző: amíg megvan, az élő fájl az Aevumé; áramszünet után a következő indulás rendezi (`/etc/xdg/plasma-workspace/env/`). `AEVUM_SHORTCUTS=1` nélkül (régi telepítés) a Gépház oldala nem látszik, hogy a Plasmáé ne módosuljon. A Plasmában később felvett parancsok nem kerülnek át az Aevumba.
  - Gépház: `settings/ShortcutsPage.qml` (válogatott lista, magyar nevek; új elem a `catalogue`-ba), olvasás és írás D-Buson (`ShortcutStore.qml`, `setForeignShortcutKeys`). Felvétel közben `ShortcutInhibitor`, különben a KWin elkapná a billentyűket.
  - Saját parancsok: `shell/CustomCommands.qml` (`~/.config/aevum/commands.json`, `aevum` → `command-<szám>`), a shell regisztrálja és futtatja (`Shortcuts.qml`).
  - Próba: beágyazott KWinben a shell és a Gépház együtt, `kglobalacceld`-del és `AEVUM_SHORTCUTS=1`-gyel; a fájlcserét a KWin indulása előtt kell elvégezni.
- Leállítás: a rendszermenüben és az indítópult leállítás gombjának menüjében külön pont az Alvás, Újraindítás, Leállítás, Kijelentkezés (`SessionActions.powerEntries`). Az Alvás azonnal fut, a másik három kis megerősítő ablakot nyit, ami csak arra az egy műveletre kérdez rá. A közös „Mit szeretnél?” ablak (`shell/PowerDialog.qml`, a megerősítő is ez) csak a bekapcsológombra nyílik: a PowerDevilnél a gomb „semmi” (`powerdevilrc`), a shell a `PowerOff`/`PowerDown` globális műveletet figyeli (`Shortcuts.qml`); zárolt képernyőn a gomb altat. A kereső parancsai nem ezt használják, ott a második Enter a megerősítés.
- Rendszertálca (`shell/TrayButton.qml`, `TrayMenu.qml`, `TrayMenuList.qml`): a shell a StatusNotifierItem gazdája (Quickshell), a menüt saját stílusban rajzolja. Régi, XEmbed-es tálcaikonok (pl. Wine) nem látszanak.
- Akkumulátor (`shell/Battery.qml`, UPower): ikon és százalék a sávban, hátralévő idő a vezérlőközpontban, figyelmeztetés 20% és 10% alatt. Akkumulátor nélkül semmi nem látszik.
- Tétlenség: a KDE PowerDevil fut az Aevum munkamenetben (`aevum-session.target`), alapértékek: `session/defaults/powerdevilrc` (nem zárolt, a gépház a `~/.config/powerdevilrc`-t írja majd). Teljes képernyős ablaknál a shell tiltja a tétlenséget (`Bar.qml` `IdleInhibitor`), videónál a lejátszó kérése. A bekapcsológombot a shell kezeli (lásd Leállítás). Az alacsony töltöttségről csak a shell szól (`powerdevil.notifyrc`).
- Vágólap (`shell/ClipboardKeeper.qml`): a Klipper a shellben fut (`org.kde.plasma.private.clipboard`, privát API, csak itt). Csak az aktuális elemet tartja meg (képet is), előzmény-felület nincs (`session/defaults/klipperrc`).
- Hangerő-, fényerő- és lejátszás-billentyűk (`shell/MediaKeys.qml`): a KDE szabványos globális műveletei (`kmix`, `org_kde_powerdevil`, `mediacontrol`), mert a KWin zárolója ezeket zárolt képernyőn is átengedi. A fényerő-billentyűket a PowerDevil hajtja végre, a shell csak a visszajelzést adja. A `[kmix]` bejegyzés új a közös `kglobalshortcutsrc`-ben. A `kded6` `mprisservice` modulja le van tiltva (`session/defaults/kded5rc`, a kded6 ezt a nevet olvassa), különben a lejátszás-gombok kétszer hatnának. Hang: `Audio.qml`, lejátszó: `Players.qml` (MPRIS). Visszajelzés: `Osd.qml` (a tervben nincs ilyen; zárképernyőn nem látszik).
- Vezérlőközpont (`shell/ControlCenter.qml`): hálózat `Net.qml` (Quickshell.Networking), fényerő `Backlight.qml` (sysfs + logind, powerdevil nélkül), éjszakai fény `NightLight.qml` (`kwinrc` `[NightColor]`, a Plasmával közös; a `kwriteconfig6 --notify` kell, különben a KWin nem veszi észre). Aminek nincs hardvere vagy programja, az nem jelenik meg. Wi-Fi-hálózatlista: `NetworkList.qml`; vállalati (EAP) és WEP hálózathoz új csatlakozás nincs. Egyetlen üvegpanel, benne egységes rácsban a csempék és a csúszkák (sorok 64 px, sarok 18 px, térköz és margó 10 px, a panel sarka 28 px).
- Felugró panelek nyitása és zárása: a KWin animálja egy saját szkripteffekttel (`session/effects/aevumpopups`, JS, nem kell fordítani), így az elmosás és a tartalom együtt mozog. A shell nem animál, csak megjeleníti és eltünteti az ablakot (`visible: open`), a rétegablak névtere `utility` (erről ismeri fel az effekt). Csak az Aevum munkamenetben: `XDG_DATA_DIRS` és `session/defaults/kwinrc`. Minden teljes képernyős felugró (menük, indítópult, kereső, naptár, vezérlőközpont, tálcamenü, párbeszédek) a `shell/OverlayWindow.qml`-ből indul; új felugró is ebből induljon, és a tartalma ne animáljon. A billentyűk visszajelzése (`Osd.qml`) kis ablak, ugyanezzel a névtérrel.
- Felső sáv (`shell/Bar.qml`): alapból két kapszula (46 px-t foglal); ha a kijelzőn maximalizált ablak van, 30 px-es teljes szélességű csík. A foglalt hely ugrik (animálva minden képkockán átméretezné az ablakot), csak a kinézet animál. A felugrók helye mindkét állapotot követi (`compact`).
- Értesítések (`shell/Notifications.qml`): a shell az `org.freedesktop.Notifications` szolgáltatás (Quickshell). Az előzmények csak a memóriában vannak; a szöveg formázás nélkül jelenik meg. A felugrók (`Toasts.qml`) értesítésenként külön rétegablak `notification` névtérrel: a becsúszást a KWin beépített `slidingnotifications` effektje adja. Legfeljebb három, a kritikus kézi bezárásig marad. Teljes képernyős ablaknál csak a kritikus ugrik fel, a többi a listába kerül.
- Naptár és értesítéslista: `shell/CalendarPanel.qml`, az óra gombja (`qs ipc call calendar toggle`). „Ne zavarj”: `shell.json` `dnd`, csempe a vezérlőközpontban, hold ikon az óra mellett.
- Ablakváltó (Alt+Tab): a KWin ablakváltójának saját elrendezése (`theme/switcher/`, `KWin.TabBoxSwitcher`, élő `WindowThumbnail`), csak az Aevum munkamenetben. A billentyűket és a sorrendet a KWin kezeli. Az üveghátteret, az elmosást és az árnyékot a `PlasmaCore.Dialog` adja a saját Plasma-témából (`theme/plasma/`, az SVG-t a `generate.py` írja; módosítás után a `metadata.json` `Version` értékét növelni kell, különben a KSvg a gyorsítótárból rajzol).
- Sötét üveg: az árnyalat világosabb a terv `--g` színénél (40,47,78), a paneleken felülről derengés (`Glass.qml`) és erősebb perem, mert sötét háttér fölött különben nem látszott üvegnek; a glass `Saturation` 1.9. Menük, felugrók színe `Theme.popupGlass` (sötétben sűrűbb). Sűrűséget ne csökkents: fehér ablak fölött a szöveg olvashatatlan lenne.
- A glass effektre két saját javítás kerül (`session/glass/`, a `build-glass.sh` alkalmazza; a rögzített glass verzió cseréjekor ellenőrizni kell): `belso-ablak-regio.patch` – a KWin belső ablakainál különben az egész téglalap elmosódik; `decorated-corners.patch` – a glass minden elmosott ablakra ráírta a saját sarokbeállítását (0), így a keretes ablakok alsó sarka szögletes lett.
- Aktív sarkok és képernyőszélek az Aevum munkamenetben ki vannak kapcsolva (`session/defaults/kwinrc`); az ablak szélhez húzása megmaradt.
- Saját appikonok a `shell/icons/` mappában, egyelőre csak a shell használja.
- Asztali jobb kattintásos menü (`shell/DesktopMenu.qml`, megnyitás `Wallpaper.qml`): „Háttérkép módosítása”, „Világos vagy sötét mód”, „Dokk beállításai”, „Gépház”. A „Dokk beállításai” a dokk ikonok melletti részén jobb kattintásra is megvan.
- Gépház (`shell/gephaz.qml`, `shell/settings/`): a shelltől külön Quickshell-folyamat, egy példány (`session/org.aevum.settings.desktop`, csak Aevumban látszik; megnyitás `SettingsApp.qml`). Ablaka az `AppWindow`, saját fejléccel. Kezdőlap csempékkel (`HomePage.qml`), oldalsáv kategóriákkal: Hálózat (Wi-Fi, Bluetooth), Személyre szabás (Megjelenés, Háttérkép, Asztal és dokk), Rendszer (Kijelző, Hang), Egyebek (Nyelv és billentyűzet, Billentyűparancsok, Névjegy). Az oldallista a `SettingsWindow.qml`-ben (`pages`) van; csak működő oldal kerülhet bele, „Hamarosan” nincs. Ami az adott gépen nem hat (ablakkeret, zárképernyő, bejelentkező nincs telepítve), az nem jelenik meg.
  - Wi-Fi oldal (`WifiPage.qml`): csak Wi-Fi-adapterrel látszik (`Net.wifi`). A hálózat sora (`shell/NetworkRow.qml`: csatlakozás, jelszó, hiba, bontás, elfelejtés) közös a vezérlőközponttal; itt `detailed` (állapot a név alatt, gomb). `plasma-nm` nincs és ne is legyen: a titokkérő ügynöke KDE-s ablakot nyitna. Rejtett hálózathoz nincs csatlakozás.
  - Bluetooth oldal (`BluetoothPage.qml`): csak adapterrel látszik (Quickshell.Bluetooth, BlueZ). A párosítás kérdéseire a saját BlueZ-ügynök felel (`tools/bluetooth-agent`, a felhasználó nevében fut, soronként beszél a `BluetoothAgent.qml`-lel; `install-dev.sh` teszi fel, enélkül az „Új eszköz” rész nem látszik). Az oldal nyitva tartása alatt fut, a gép csak ekkor látható és csak innen keres; a megkezdett párosítás más oldalra lépve is befejeződik. `bluedevil` ne legyen (a `kded5rc` tiltja a modulját): a saját ablakaiban kérdezne. Ki- és bekapcsolás csak a `shell/BluetoothPower.qml`-lel (a vezérlőközpont is): a kikapcsolás az adapter rfkill-tiltása, amit a `systemd-rfkill` újraindítás után visszatölt (a `Powered`-et a BlueZ `AutoEnable` felülírná). Csak a `hciN` kapcsolót tiltja, mert a platformkapcsoló egyes laptopokon az adaptert is eltünteti.
    - Próba hamis BlueZ-zal egy külön buszon (`DBUS_SYSTEM_BUS_ADDRESS`); a VM-ben nincs Bluetooth.
  - A kártyák és csempék színe a `WindowLook.card` (ablakstílus szerint). Rust csak rendszerjoghoz vagy komolyabb logikához (`tools/`); cxx-qt és Kirigami nem.
  - Kereső (`SearchIndex.qml`): egyes beállításokat ad, hétköznapi kulcsszavakkal („nincs hang”, „kicsi a betű”); minden beírt szónak szerepelnie kell; ha van, amiben a szavak egy szó elején állnak, a szó belsejében talált nem jelenik meg. A magyar `msgstr` az angol szavakat is megismétli, így magyar rendszeren mindkét nyelven talál. Új beállításhoz ide is kell bejegyzés.
  - Saját fájlválasztó (`FileBrowser.qml`, háttérképhez és ICC-profilhoz): a KDE fájlválasztója nem nyílik meg. A Gépház semmilyen KDE-s ablakot nem hozhat fel.
  - Próba hamis hálózatokkal: a `shell/` egy másolatában cserélt `Net.qml` (a VM-ben nincs Wi-Fi).
  - Próbához: `qs ipc --pid <pid> call gephaz page <id>`, `search "<szöveg>"`, `setting <beállítás-id>`, `maximize`, `back`, `forward`, `style glass|mixed|solid` vagy `buttons left|right` (az utóbbi kettő menti is).
- Nyelv és billentyűzet (`shell/settings/LocaleSettings.qml`): a munkamenet kiosztásai a `kxkbrc`-ben (a Plasmával közös; a KWin csak `kwriteconfig6 --notify` írásra olvassa újra, a `reloadConfig` jel nem elég), legfeljebb négy. A nyelv és a bejelentkező kiosztása rendszerbeállítás (`systemd-localed`), a `tools/system-locale` segéd írja `pkexec`-kel: aktív, helyi wheel-felhasználónak jelszó nélkül (`session/org.aevum.system-locale.rules`), másnak rendszergazdai jelszóval, távolról egyáltalán nem. A segéd csak `language en|hu` és `keyboard <kiosztás[:változat]>…` parancsot fogad (az `evdev.lst` alapján ellenőrizve), ne bővüljön. Nem rendszergazdánál a bejelentkezőre csak gombnyomásra másol (különben minden változtatásnál jelszót kérne). Nyelvváltás után az oldal újraindítást kér, amíg a munkamenet `LANG`-ja eltér. Két kiosztástól jelző a felső sávon (`LayoutButton.qml`) és a zárképernyőn (`LayoutPill.qml`, `Loader`-rel, hogy egy hiányzó modul ne akassza meg a feloldást); váltás Meta+Alt+K (a KWiné).
- Asztal és dokk oldal (`shell/settings/DesktopPage.qml`, lista: `PinnedApps.qml`): dokk, Ablakok (ablakgombok oldala, másodpercek), rögzített appok. A `shell.json` `dockHide` (`smart` az alap, `never` helyet foglal, `always`), `dockTrash`, `clockSeconds`. A rögzített appok sorrendje a futó dokkon csak `syncLaunchers()`-szel rendeződik át (`Windows.qml`). Ha nem férnek el, a dokk ikonjai kisebbek. Adott oldal megnyitása: `SettingsApp.open("desktop")`, a `$XDG_RUNTIME_DIR/aevum-settings-page` fájlon át (`gephaz.qml` figyeli). App neve és ikonja: `Apps.qml` (a gépház nem használhatja a `Windows.qml`-t).
- Kijelző oldal (`shell/settings/DisplayPage.qml`): a terv sorrendjében: fényerő (`Backlight.qml`); Színek: telítettség 50–200% (`Saturation.qml`) és éjszakai fény (`NightLight.qml`); Kijelzők (csak több csatlakoztatott kijelzőnél): Kiterjesztés / Megkettőzés / Csak egy, és húzható elrendezés (`ScreenArrangement.qml`); Kép: fő kijelző, tájolás, felbontás, frissítési ráta, méretezés, HDR, színprofil. Aminek nincs hardvere vagy effektje, az nem látszik (HDR és ICC-profil a `kscreen-doctor -o` „incapable” jelzése szerint, „A monitor sajátja” profil csak EDID-del).
  - A kijelzőlogika (`shell/Displays.qml`, `RevertDialog.qml`) a shell és a Gépház közös. Minden változtatás az összes kijelző teljes állapotából készül, a visszaállítás a két állapot fordított különbsége; új beállítás is a `state()`/`difference()` párba kerüljön. Az elrendezés igazítása (ne legyen átfedés vagy rés): `shell/arrange.js`, tiszta függvény.
  - Super+P (és a laptopok kijelzőváltó billentyűje): `shell/DisplaySwitcher.qml` (`qs ipc call display toggle`), saját `aevum` → `display` globális művelet. A KDE kscreen-OSD-je nem jelenhet meg (a modulja le van tiltva).
  - Próba két virtuális kijelzővel: `kwin_wayland --virtual --output-count 2` (a `Meta`-kötéshez futnia kell a `kglobalacceld`-nek); HDR- és ICC-képes kijelző virtuálisan nincs.
  - A képernyőket a `kscreen-doctor` (`libkscreen`) olvassa és állítja (`Displays.qml`), ablakot nem nyit; a beállítást a KWin jegyzi meg (`kwinoutputconfig.json`, a Plasmával közös). A `kscreen` csomag nem kell; ha fel van téve, a kded-modulja le van tiltva (`kded5rc`), hogy ne ugorjon fel az ablaka. A megváltozott méretű képernyőtől jobbra vagy lejjebb lévők vele mozdulnak.
  - Minden váltást (mód, elrendezés, fő kijelző, tájolás, felbontás, ráta, méretezés, HDR, profil) 15 másodpercen belül jóvá kell hagyni (`RevertDialog.qml`), különben visszaáll. A visszaállítást külön őrfolyamat végzi (saját `setsid` munkamenetben, a bemenetén vár), így a Gépház bezárásakor, összeomlásakor vagy kilövésekor is lefut.
- Hang oldal: kimenet és bemenet (PipeWire), appankénti hangerő nincs. Névjegy: csak olvas, Aevum-verziószám még nincs.
- Háttérkép: `~/.config/aevum/wallpaper.conf` (`wallpaper=` + URL-kódolt érték: `aevum`, `dawn`, `mint` vagy útvonal; `Config.qml` írja). INI, mert a zárképernyő `QtCore.Settings`-szel olvassa. Rajzolja: `shell/Backdrop.qml`. A bejelentkezőn az alap háttér marad.
- Bejelentkező módja: a shell (`LoginMode.qml`, csak a szolgáltatásban: `AEVUM_LOGIN_SYNC=1`) minden váltáskor `pkexec`-kel futtatja a `tools/login-mode` segédet, ami a `theme.conf.user` fájlt írja. A polkit-szabály (`session/org.aevum.login-mode.policy`) jelszó nélkül csak a helyi, aktív munkamenetnek engedi. A segéd szándékosan csak `light`/`dark` argumentumot fogad, a célfájl fix; ne bővüljön útvonallal vagy más kulccsal. Több fióknál az utolsó váltás látszik.
- Jelszókérő (polkit): saját ügynök (`shell/polkit.qml`, `PolkitDialog.qml`), a shelltől külön folyamat (`session/aevum-polkit.service`), mentéskor nem tölt újra. Ha nem indul el, nem tud bejelentkezni vagy sorozatban leáll, az `OnFailure` a KDE ügynökét (`plasma-polkit-agent.service`) indítja. Csak az Aevum munkamenetben (`aevum-session.target`). Próbához a futó ügynököt le kell állítani, mert munkamenetenként egy lehet.
- Betű: Inter, terminálban JetBrains Mono. Ablakgombok alapból jobbra.
- Apple ikon, betűtípus és háttérkép nem kerülhet a disztróba.

## Látványterv
A `design/index.html` a minta: a shell ennek a színeit, méreteit és viselkedését kövesse. Logó: `design/logo/`.

Eltérések a tervtől (a shellben ez érvényes):
- A dokk alapból nem foglal helyet, a maximalizált ablak a képernyő aljáig ér. Ha ablak maximalizált vagy a dokk területére lóg, a dokk lecsúszik, és az egér a képernyő aljához érve hozza elő. A gépházban „mindig látszik” (ekkor helyet foglal) és „mindig elrejtve” is választható. Teljes képernyős ablaknál nem jelenik meg.
- Az ablak sarka 19px (a tervben 26px): a tartalom a keret széléig ér, a nagyobb kerekítés belevágna.
- A zárképernyőn a tervből egyelőre csak az Alvás gomb van (újraindítás/leállítás a greeterből nem megy, Wi-Fi és értesítések a 3. szakaszban).
- A dokk ikonjai húzással nem rendezhetők, a sorrend a gépházban állítható.
- A gépházban az üveg sűrűségének beállítása még nincs, a „Betű és elemek mérete” sem (a Méretezés van helyette). A kereső a terv oldalai helyett egyes beállításokat ad. Az Asztal és dokk oldalon a tervhez képest rögzített appok is vannak.
- A bejelentkezőn a tervhez képest: munkamenet-választó és billentyűzetkiosztás a jobb felső sarokban, több fióknál nyilak a monogram mellett, Wi-Fi gomb még nincs. Alvás, Újraindítás, Leállítás megerősítés nélkül (nincs nyitott program).
- A tervben a kiemelőszín csak öt kész szín; nálunk egyéni is választható.
- A tervben nincs Billentyűparancsok oldal.
- A tervben nincs több kijelző beállítása, sem Super+P váltó.
- A tervben nincs billentyűzetkiosztás-jelző, sem Hang, Nyelv és billentyűzet, Névjegy oldal.
- A tervben nincs tálca és akkumulátorjelző: a tálcaikonok a jobb oldali kapszulában a nagyító előtt, az akkumulátor a vezérlőközpont gombjában.
- Az ablakváltóban élő ablakelőnézet és ablakcím látszik (a tervben csak appikon és név).
- A „Ne zavarj” csempe a vezérlőközpontban; négy kapcsolónál a sor 2×2-es rács.
- A naptárban hónapot lehet lapozni (nyilak, bal/jobb billentyű), a hónap nevére kattintva vissza a mai naphoz.
- A zárképernyőn nincsenek értesítések (el kell dönteni, mi látszhat zárolva).
- A vezérlőközpont egyetlen üvegpanel (a tervben külön üvegelemek), a kapcsolók felirattal ellátott csempék (a tervben kerek gombok).
- A felugrók nyitáskor nem nagyodnak (a tervben 0.94-ről), csak áttűnnek és 6 px-t csúsznak (mind felülről, az indítópult is): lásd a buktatóknál.

## Ismert buktatók
- KWin-effekt saját shaderrel: a KWin ablakshaderének teljes láncát meg kell tartani (`modulation`, színkezelés), különben az átlátszóság-animációk elvesznek. Az effektek `reconfigure`-ját a `/KWin reconfigure` nem hívja, csak a `/Effects` `reconfigureEffect`.
- Qt-frissítés után (kisebb verzióváltásnál is) a `quickshell` csomagot újra kell építeni (privát Qt API), amíg az Arch nem teszi meg, „built against Qt …” figyelmeztetést ír, és összeomolhat.
- QML-listában a sorból indított művelet, ami bezárja a listát, megsemmisíti a sort: a külső neveket előbb helyi változóba kell tenni (`settings/PickerRow.qml`).
- A beágyazott próbák saját D-Bus-beállítással fussanak (`session/proba-bus.conf`): a rendes munkamenetbusz portálokat indít, amik kijelző híján összeomlanak, és core dumpot hagynak.
- A KWin nem adja át a nyitott ablakok listáját a szokásos wlr/ext protokollon: a dokkhoz KWin script (D-Bus) vagy a libtaskmanager kell.
- KDE-s maradék, amit témázni vagy cserélni kell még: fájlválasztó.
- A `Region { item: … }` (blurRegion, mask) nem követi az elem `scale`/`transform` animációját: ilyenkor a méretet és helyet kötésekkel kell megadni.
- Az `utility`, `notification`, `dock` stb. névtéren kívül a KWin a rétegablakot közönséges ablaknak veszi, és a beépített `scale` effektje megjelenéskor animálja. Az elmosás ilyenkor második keretként, a panelhez képest jobbra lent látszik, és onnan csúszik a helyére. Ezért a háttér névtere `desktop`, a felső sávé és a dokké `dock`.
- A HoverHandlert az egérre figyelő elemek szülőjére kell tenni: egy fölöttük lévő testvér elnyeli a hovert.
- A shell a repóból fut és mentéskor újratölt. Próbához beágyazott virtuális KWin használható (`dbus-run-session kwin_wayland --virtual`) külön `XDG_CONFIG_HOME` mappával, hogy a valódi beállítások ne változzanak. A nyitás-zárás képkockánként: `session/anim-proba.sh` (KWin ScreenShot2, `KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1`). A saját buszon önműködően induló szolgáltatások túlélik a próbát, ezeket le kell állítani.
- Az elmosás kliensoldalon nem animálható: az erőssége nem állítható, és a `blurRegion` egy képkockát késhet a tartalomhoz képest. Átlátszóság-animáció közben az elmosás az átlátszóság négyzetével erősödik (glass és KWin blur egyaránt), ez a helyes áttűnés.
- Nagyított ablak mögött a blur és a glass az elmosott terület sarkához skáláz, nem az ablakéhoz: ha az elmosás nem az ablak bal felső sarkában kezdődik (teljes képernyős rétegablak), elcsúszik. Eltolást jól követ. Transzformált ablak mögé csak `WindowForceBlurRole`-lal mos.
- Quickshell: a `pixelSize` egész szám (11.5 esetén a komponens „is not a type” hibával nem töltődik be). Sikertelen újratöltés után a hibás típus megmaradhat a javítás után is: a shellt újra kell indítani.
- A Klipper ablak nélküli folyamatban az első másoláskor kilépteti a programot (0 kóddal), ezért a shell szolgáltatása `Restart=always`.
- Virtuális KWinben bemeneti esemény nélkül a második másolás nem jut érvényre: vágólap-próbához valódi billentyűleütés kell (KWin `connectToEIS` + libei).
- PowerDevil-próbához hamis (üres) rendszerbusz kell (`DBUS_SYSTEM_BUS_ADDRESS`), különben elaltathatja a gépet.
- Aevum munkamenetben fejlesztve az élő shell is azonnal betölti a mentett kódot: ami D-Bus-on vagy beállításfájlba ír, az a valódi beállításokat módosítja, mielőtt a próba lefutna.

## Szakaszok
- [x] 0. Fejlesztői környezet: Arch + KDE Plasma (Wayland) VMware-ben
- [x] 1. Üres asztal: saját munkamenet plasmashell nélkül, egyszerű felső sáv órával. A Plasma munkamenet maradjon meg tartaléknak.
- [x] 2. Kockázatok: glass effekt, ablaklista a dokkon, ablakgombok, zárképernyő
- [ ] 3. Shell: téma, dokk (kész), indítópult (kész), keresés (kész), vezérlőközpont (kész), értesítések és naptár (kész), ablakváltó (kész)
- [ ] 4. Appok: gépház, üdvözlő, áruház; meglévő fájlkezelő és terminál témázva
- [ ] 5. Disztró: mentés/visszaállítás, telepítő, ISO, próba valódi gépeken

A VM-ben a blur és a sebesség nem mérvadó: a glass effektet valódi gépen is ki kell próbálni.

## Valódi gépen még kipróbálandó
A VM-ben nincs Wi-Fi, Bluetooth és háttérvilágítás, ezért ezek nincsenek hardveren tesztelve.
- [ ] Kijelző oldal valódi monitoron: felbontás, ráta, méretezés (törtérték is), a lista görgetése; lejáratkor, Visszaállításra és a Gépház bezárásakor visszaáll; alvás vagy zárolás a visszaszámlálás alatt.
- [ ] Billentyűparancsok (`sudo session/install-dev.sh`, majd újra bejelentkezés): módosítás fizikai billentyűzetről (magyar kiosztással AltGr-es és ékezetes billentyűk is); saját parancs; kijelentkezés után a Plasmában a régi parancsok vannak-e; áramszünet-szerű leállítás után is; a zárolás parancsa látszik-e. (Csak beágyazott KWinben volt kipróbálva, a munkamenet be- és kilépése nélkül.)
- [ ] Kiemelőszín telepítve (`sudo session/install-lock.sh`, majd újra bejelentkezés): a zárképernyő és az Alt+Tab követi-e; egyéni szín húzása egérrel.
- [ ] Két valódi kijelző: a monitorok neve; húzás egérrel (egymás mellé és alá is); Kiterjesztés, Megkettőzés (eltérő felbontásokkal), Csak egy; fő kijelző (hova kerülnek a sáv, az ablakok, az értesítések); álló tájolás; Super+P fizikai billentyűzetről és a laptop kijelzőváltó billentyűje; bedugáskor és kihúzáskor nem ugrik fel KDE-ablak; melyiken jelenik meg a megerősítő; újraindítás után megmarad-e az elrendezés. (Csak virtuális kijelzőkkel volt kipróbálva.)
- [ ] HDR-képes monitoron a HDR kapcsoló, valódi monitoron a színprofil (ICC-fájl és „A monitor sajátja”), visszaállítással.
- [ ] Fényerő a Kijelző oldalon (laptopon), a vezérlőközponttal és a billentyűkkel együtt.
- [ ] VMware-ben a felbontás: az ablak átméretezésekor a VMware felülírhatja a választottat.
- [ ] Telítettség telepítve: csúszka, visszaállítás, kijelentkezés után villanás nélkül megmarad; teljes képernyős videón és játékban is hat (direct scanout); sebesség sok és nagy ablaknál; zárképernyőn.
- [ ] Alt+Tab fizikai billentyűzetről: nyomva tartás, Shift, nyilak, sok ablaknál az előnézetek sebessége.
- [ ] Glass effekt: kinézet és sebesség, a vezérlőközpont mögötti elmosás és a nyitás-zárás áttűnése is.
- [ ] Wi-Fi a vezérlőközpontban és a Gépház Wi-Fi oldalán: ki- és bekapcsolás, hálózatlista, csatlakozás jó és hibás jelszóval, ismert hálózat, bontás, elfelejtés, hardveres letiltás. (A lista csak hamis hálózatokkal volt kipróbálva.)
- [ ] Bluetooth (`sudo session/install-dev.sh` után): ki- és bekapcsolás a vezérlőközpontban és a Gépházban; keresés; fejhallgató, egér, billentyűzet (kód beírása) és telefon párosítása, a gépről és a telefonról indítva; hang a párosított fejhallgatón; akkumulátorszint; bontás, elfelejtés; újraindítás után magától csatlakozik-e; kikapcsolva újraindítás után is kikapcsolva marad-e, és visszakapcsolható-e. (Csak hamis BlueZ-zal volt kipróbálva.)
- [ ] Fényerő: csúszka és billentyűk (Shifttel 1%), a visszajelzéssel.
- [ ] Hangerő-, némítás-, mikrofon- és lejátszás-billentyűk fizikai billentyűzetről, nyomva tartva is. (Csak D-Buson kiváltva voltak kipróbálva.)
- [ ] Ugyanezek zárolt képernyőn (a mikrofonnémítás ott valószínűleg nem megy).
- [ ] Éjszakai fény: tényleg melegebb lesz-e a kép.
- [ ] Képernyőkép gomb (Spectacle telepítése után, VM-ben is próbálható).
- [ ] Indítópult: Alvás, Újraindítás, Leállítás, Zárolás gombok.
- [ ] Több kijelző: a Meta azon nyissa az indítópultot, amelyik aktív; a felugró értesítés is az aktívon jelenjen meg.
- [ ] Értesítések egérrel: műveletgombok, bezárás, egér alatt nem tűnik el, „Mind törlése”, lista görgetése, hónaplapozás. (Kattintás nélkül, IPC-ről volt kipróbálva.)

- [ ] Bejelentkező élesben (VM-ben is): jó és hibás jelszó, váltás Aevum és Plasma között, Alvás, Újraindítás, Leállítás, Caps Lock jelzés, több kijelző. (Csak előnézetben volt kipróbálva.)
- [ ] Akkumulátor: százalék, töltés jelzése, hátralévő idő, figyelmeztetés 20% és 10% alatt. (Csak hamis UPowerrel volt kipróbálva.)
- [ ] Tálca valódi programokkal (pl. Steam, Discord): ikon, menü, almenü egérrel. (Csak próbaprogrammal volt kipróbálva.)
- [ ] Leállítás-ablakok: egér, nyilak, Enter, Esc; a négy művelet tényleg lefut-e a rendszermenüből, az indítópultról és a „Mit szeretnél?” ablakból.
- [ ] Bekapcsológomb: a „Mit szeretnél?” ablak nyílik (nem alszik el közben), zárolva altat, alvásból ébresztve nem ugrik fel az ablak.

- [ ] Tétlenség: elsötétítés, képernyő-lekapcsolás, alvás, zárolás ébredéskor, fedél lecsukása. (Az alvás nincs kipróbálva, csak a képernyő-lekapcsolás virtuális KWinben.)
- [ ] Videónézés ablakban (Firefox, YouTube): ne kapcsoljon le a képernyő.
- [ ] Fényerő-billentyűk PowerDevillel: egy lépés nyomásonként, visszajelzéssel.

- [ ] Nyelv és billentyűzet telepítve: nyelvváltás és újraindítás; a bejelentkező a választott kiosztásokkal indul-e kijelentkezés után, újraindítás nélkül (nincs kipróbálva); nem wheel-felhasználónál jelszókérés; wheel-felhasználónál nincs.
- [ ] Kiosztásváltás fizikai billentyűzetről (Meta+Alt+K), a zárképernyő jelzőjére kattintva is.
- [ ] Hang oldal több eszközzel: eszközváltás, mikrofon nélküli gép.
- [ ] Asztal és dokk oldal egérrel: kapcsolók, méretcsúszka, app hozzáadása, sorrend, eltávolítás; jobb kattintás a dokkon és az asztalon („Dokk beállításai”); elrejtett dokk előhozása. (Az oldal csak IPC-ről volt kipróbálva, kattintás nélkül.)
- [ ] Gépház telepítve: a bejelentkező követi-e a módot (jelszókérés nélkül), a zárképernyőn a választott háttér látszik-e.

## Mappák
`design/` (látványterv), `session/` (munkamenet, fejlesztői telepítő), `shell/` (QML), `tools/` (Rust), `theme/`, `effects/` (KWin-effektek), `po/` (fordítások), `iso/`
