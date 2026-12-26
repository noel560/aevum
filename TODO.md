# Teendők

## Hol tartunk
**A „Mi változik?” ablak érthetően mondja meg, mi új** (`CHANGES.txt`, `session/csomagtarolo.md` „Kiadási napló”). Az appok között már nem
jelenik meg a shell frissítése „Files” néven, és újra látszik a „Details for Advanced Users” gomb. Átment: `cargo test -p aevum-update`,
`tests/update/run.sh`, `tests/release/scripts.sh`; az ablak hamis segédekkel virtuális KWinben, képeken. Nincs kipróbálva: valódi kiadás a
naplóval, a csomag építése, valódi frissítés. **Az első frissítés, ami ezt hozza, még a régi ablakot mutatja**; az új a rákövetkezőnél látszik.
**Következő lépés:** kiadás (a felhasználó indítja).

Előtte:
**A telepítő 2. szakasza kész: a segéd már telepít, csak emulált gépen kipróbálva** (`docs/telepito.md`, `tools/installer`). Egész lemezre, és
a `beside` kapcsolóval (alapból ki) a Windows mellé, üres helyre. Ablak nincs hozzá, egyik csomagban sincs benne, és csak telepítőlemezről
indított gépen fut. Átment: `tests/install/run.sh refuse`, `faults`, `protect`, `whole`, `beside`, `boot whole`, `boot beside`, `look`, `disks`.
Nincs kipróbálva: valódi lemez, alaplap, Windows; valódi áramszünet (az írásnaplóból van végigszámolva); az NVIDIA- és Broadcom-driver a
3. szakasz. **Feltétel továbbra is:** a Windows melletti telepítés nem kerülhet nyilvános ISO-ba, amíg valódi gépen ki nem próbáltuk.
**Következő lépés:** 3. szakasz, NVIDIA-csomagok és driverek (*Opus*), vagy a 4., az ablak (*Sonnet*).

Előtte:
**Hangkeverő: kész** (A változat, kimenetválasztás nélkül; vezérlőközpont és Gépház, Sound; `docs/hang-zene.md`, „Hangkeverő”). Átment:
`tests/sound/mixer.sh` beágyazott KWinben (kattintás, húzás, sok app, alacsony képernyő), `tests/sound/ports.sh`. A hangpróbák most már
hardver nélkül futnak (`tests/sound/server.sh`). Nincs kipróbálva: valódi appok (Firefox több lappal, Flatpak, Proton), valódi hang, a
csomag építése. **Következő lépés:** kiadás (a felhasználó indítja), majd valódi gépes próba (`docs/valodi-gep-proba.md`).

Előtte:
**A KWin ablaknézete („Filter windows…”, Ctrl/Meta+F7, F9, F10) ki van kapcsolva** (`docs/shell.md`, „Kikapcsolt KDE-felületek”).
Kipróbálva: a billentyűk felszabadítása ideiglenes beállításmappában, friss és meglévő fájlon; beágyazott KWinben az effekt nem töltődik be.
Nincs kipróbálva: valódi gép, a csomag építése. A leltár alapján a felhasználó jóváhagyásával levéve a
virtuális asztalok, az egérközépre, az energiaprofil és a képernyőolvasó billentyűi is; a többi marad. **Következő lépés:** kiadás, majd
valódi gépes próba.

Előtte:
**Saját GTK 3-as téma, a világos és sötét módot követi** (`docs/kinezet.md`, „GTK 3-as téma”): a GTK 3-as programok és az Electron-appok
üzenetablakai (pl. Claude) is Aevum-színűek; a munkamenet végén a Plasma a régi beállítást kapja vissza. Átment: `tests/gtk/settings.sh`,
`tests/gtk/run.sh` (képeken nézve, a Claude Electronjával és a Firefoxszal is), élő módváltás beágyazott KWinben. Nincs kipróbálva: valódi be- és
kilépés, a Claude valódi kérése, a csomag építése. **Következő lépés:** kiadás, majd valódi gépes próba (`docs/valodi-gep-proba.md`). Később: a
téma a Flatpak-appoknak.

Előtte:
**A bejelentkezőn az első pillanattól a rendszer kiosztása érvényes** (`docs/zar-bejelentkezo.md`): a hiba az Xorgos bejelentkezőé volt
(`session/aevum-login-xsetup`, új függőség: `xorg-setxkbmap`); a KWines jó volt, de egyetlen kiosztásnál nem mutatott jelzőt, most mutat.
Átment: `login-proba.sh`, `lock-proba.sh`, emulált gépen Xorg és KWin (`hu`, illetve `hu,us`). Nincs kipróbálva: valódi gép, a csomag
építése, a `tests/install/run.sh login` (a kiadott csomagokat telepíti, a javítás még nincs bennük). **Következő lépés:** kiadás, majd valódi
gépes próba (`docs/valodi-gep-proba.md`).

Előtte:
**A középső gomb nem illeszt be, a Firefoxban görget** (`docs/shell.md`, „Középső gomb”). Kipróbálva: a KWin-kapcsoló beágyazott KWinben (a
felhasználó `true` értéke erősebb), a Firefox-alapértékek egy lemásolt Firefoxon, ideiglenes profillal. Nincs kipróbálva: valódi egérrel
semmi, a csomag építése. **Következő lépés:** kiadás, majd valódi gépes próba (`docs/valodi-gep-proba.md`).

Előtte:
**Az üveg pereme az íveken egyenletes, a felhasználó jóváhagyta** (`docs/glass.md`, „Egyenletes perem”): új glass-javítás
(`smooth-rim.patch`), ugyanez a zár- és bejelentkezőképernyőn, ahol az alsó gombok egész képpontra kerültek. Átment: `lock-proba.sh`,
`login-proba.sh`, `lock-screens-proba.sh`; képeken nézve az indítópult, a lejátszó, a Gépház 125%-on. Nincs kipróbálva: valódi monitor, a
sebesség, a csomag építése. **Nyitott:** az indítópult bal felső sarkánál jelentett külső folt nem jött elő (`docs/valodi-gep-proba.md`).
**Következő lépés:** kiadás, majd valódi gépes próba.

Előtte:
**Színes szélű kis betűk javítva** (`docs/kinezet.md`, „Buktatók”): natív szövegrajzolás a saját ablakokban, szürke élsimítás a többi Qt Quick
felületen. A felirat-rajzolás a valódi monitoron, próbaablakkal volt összehasonlítva. Nincs kipróbálva: a telepített shell és appok a javítással,
zárképernyő, ablakváltó, bejelentkező, csomag építése. **Következő lépés:** kiadás, majd valódi gépes próba (`docs/valodi-gep-proba.md`).

Előtte:
**Két hiba javítva két monitornál (valódi gépen jelentve, beágyazva előidézve):** a tálca a rossz monitorra került, miután a monitorok
kikapcsoltak és visszajöttek (`docs/elrendezes.md`, „Fő kijelző”), és a zárképernyőn a visszatért monitoron beírt jó jelszó nem oldott fel
(`docs/zar-bejelentkezo.md`, „Több kijelző”). Új segéd: `tools/screens`. Próbák: `tests/layout/screens.sh` és `session/lock-screens-proba.sh`; a
régi kóddal elbuknak, az újjal minden soruk jó. Nincs kipróbálva: valódi monitorok ki- és bekapcsolása, a csomag építése. A csomagos gépre a
következő kiadással jut el (`aevum-shell` és `aevum-theme`). **Következő lépés:** kiadás, majd valódi gépes próba (`docs/valodi-gep-proba.md`).

Előtte:
**A GRUB-menü állandó feliratai élsimított képek (Inter), a felhasználó jóváhagyta** (`docs/inditomenu.md`, „Képként rajzolt feliratok”).
A mentések listája és a visszaszámlálás száma PF2 maradt. Emulált gépen a `script` és minden `menu` eset átment (hiányzó és csonka kép, félbeszakadt
frissítés is). Nincs kipróbálva: valódi gép, a `system` lánc, a csomag építése. **Következő lépés:** valódi gépes próba
(`install-boot-menu.sh --try`); a csomagos gépekre a kiadással jut el.

Előtte:
**Az indítópult három hibája javítva (valódi gépen jelentve)** (`docs/elrendezes.md`, „Tálca nyitott indítópult mellett”): a Meta a tálca
kijelzőjén nyit, a panelek egész képpontra esnek, a tálca nyitott indítópultnál is kattintható. Próbák: beágyazott KWinben két virtuális
kijelzővel, teljes képernyős ablakkal, a tálca mind a négy oldalán. Nincs kipróbálva: valódi gép és játék, tálcaikon, lejátszó, tört
méretezés. A csomagos gépre a következő kiadással jut el. **Következő lépés:** valódi gépes próba (`docs/valodi-gep-proba.md`).

Előtte:
**A GRUB-menü betűje kevésbé zajos: DejaVu Sans, teljes hinteléssel, világosabb alsó sorokkal** (`docs/inditomenu.md`, „Buktatók”). A felhasználó
8 változatból választotta, emulált gépen; valódi gépen még nem látta, a kiadással jut el a gépekre. A fejlesztői próbához előbb
`sudo pacman -S ttf-dejavu` kell. A `tests/boot/run.sh install` három „the usual menu is back / nothing of it stays” sora elbukik ott, ahol az
`aevum-backup` telepítve van (a `--off` a csomag menüjét kapcsolja vissza); ez a változás előtt is így volt.

Előtte:
**Az első nyilvános ISO: a telepítő terve jóváhagyva, az 1. szakasz (a csak olvasó segéd) kész** (`docs/terv-telepito.md`, `docs/telepito.md`,
`tools/installer`). Csomagba nem kerül bele. **Feltétel:** a Windows melletti, egylemezes telepítés nem kerülhet nyilvános ISO-ba, amíg
valódi gépen ki nem próbáltuk (a `beside` kapcsoló, alapból ki). Az 580-as NVIDIA-driver licence engedi a terjesztést, a
feltételei a tervben.

Próbák: egységtesztek mindkét fordítással; `tests/install/run.sh look` emulált gépen, 24 lemezképpel. Nincs kipróbálva: valódi lemez, valódi
Windows, valódi NVIDIA- és Broadcom-kártya, két kártyás laptop. A felhasználó még futtassa le a segéd `disks` parancsát a valódi gépén (csak
néz). A lenti kiadás és a valódi gépes próba ettől függetlenül hátravan.

Korábban:
**A saját GRUB-menü kész, a `main`-en van és az `aevum-backup` csomag része** (`docs/inditomenu.md`: működés, visszaút, próbák). A felhasználó a
VM-ben kipróbálta, mind a hat lépés jó volt. Friss telepítéskor és a már telepített gépek frissítésekor magától bekapcsol; aki kikapcsolja
(`sudo aevum-boot-menu disable`), annak kikapcsolva marad.

Próbák emulált gépen, valódi Archon, mind sikerült: a kiadott `aevum-backup` (r262) frissítése az újra, a menü magától bekapcsol, látható
és rejtett indulás, a csomag eltávolítása; kikapcsolva marad frissítés után is; és újra a teljes `system` lánc (elrontott kernel,
mentések, régi rendszer, áramszünetek, visszaút). Nincs kipróbálva: teljes friss telepítés az új menüvel (`tests/install/run.sh`, a várt
sorok frissítve), `tests/switch`, a fejlesztői telepítő (`install-dev.sh`, `install-backup.sh`, `remove-dev.sh`) új sorai, a kiadás a GitHubon, valódi Windows és alaplap.

A 2026-12-25-i kiadási futás a `quickshell` forrásának összegén elhasalt (az upstream szerver átcsomagolta, a tartalom ugyanaz);
javítva a `session/build-quickshell.sh`-ban (`session/csomagtarolo.md`). A kiadást új futásként kell indítani, nem a régit újrafuttatni.

**Következő lépés:** a kiadás, amit a felhasználó indít (`session/csomagtarolo.md`). Ezzel a valódi gépén is bekapcsol a menü, ezért előtte
legyen kéznél az Arch ISO, és utána jön a valódi gépes próba (`docs/valodi-gep-proba.md`, Windows és BitLocker).

A menü előtti állapot:
**Jóváhagyott terv: üveg a bejelentkezőn és a zárképernyőn, saját GRUB** (`docs/terv-bejelentkezo-grub.md`). **Kész: az 1. és a 2. rész,
a bejelentkező (a felhasználónak tetszik) és a zárképernyő üvege** (`docs/zar-bejelentkezo.md`). Próbák a VM-ben, beágyazott KWinben:
`session/lock-proba.sh` (hamis PAM, üveg nélkül is), `session/login-proba.sh`, két kijelző, világos, sötét és fehér háttér. Nincs
kipróbálva: a zárképernyő telepítve, valódi zárolással; valódi videokártya. Az üveg a
felhasználó kérésére erősebb lett: az asztal alapértékei, sarokfény, és nincs erős vonal a mező körül. Az első próbájánál a gépén még a
csomag zárképernyője futott (az `install-lock.sh --try` nem futott le). **Következő lépés: a felhasználó megnézi mindkettőt
(`install-lock.sh --try`, `install-login.sh --try`), és csak a jóváhagyása után jön a 3. rész, a GRUB-menü téma nélkül, minden
biztosítékkal (*Opus*).**

Korábban:
**Kész: Enter a megerősítő ablakban, és „Restart to Windows”** (`docs/energia.md`). A megerősítés a művelet gombján nyílik, az Enter
azonnal végrehajtja; a négy lehetőséges „Mit szeretnél?” ablak (bekapcsológomb) és a fájltörlés megerősítése nem változott. Próbák: a
segéd egységtesztje hamis EFI-változókkal; beágyazott KWinben, hamis `systemctl`-lel és `pkexec`-kel az Enter (számbillentyűzeten is),
a Balra+Enter, az Esc, mindkét hibaág, a menü Windows-sorral és nélküle. Nincs kipróbálva: valódi Windowsos gép, a polkit-szabály, a
BootNext valódi írása. A próbapadon az indítópult leállítás menüjére a kattintás sokszor elvész (a módosítás előtti kóddal is); az oka
nincs felderítve. A csomagos gépekre a következő kiadással jut el. A lentebbi 4. rész (dokumentáció) még hátravan.

**Jóváhagyott terv: a valódi gép második hibaköre (8 pont). Kész: az 1. rész** (portál, Dolphin, borító és profilkép sarka, tálca
teljes képernyő fölött), **a 2. rész** (üvegsarkok, üveg párbeszédek), **a 3. rész** (Auto-Mute, a bejelentkező a KWinen, a Gépház
kijelzőivel). A Dolphin kivételét a felhasználó jóváhagyta. A csomagos gépekre mindez a következő kiadással jut el, azt a felhasználó
indítja; előtte próbálja ki a konzolos belépést (`session/bejelentkezo.md`). Következő lépés: a 4. rész, dokumentáció (*Sonnet*).

A bejelentkező próbái: emulált gépen, valódi SDDM-mel, két virtuális kijelzővel: hidegindítás; fordított sorrend, fő kijelző és 1,25-ös
méretezés követése; belépés és kijelentkezés mindkét munkamenetbe; rossz jelszó; konzolra váltás és vissza; a konzolos visszaút Xorgra
és vissza, kézzel is; a KWin elhal indulás előtt és a kész bejelentkező alól, az indító hiányzik. Nincs kipróbálva: valódi videokártya
és monitor, VMware, Caps Lock és kiosztásváltás a bejelentkezőn. A próbarendszerben a Plasma munkamenetben a plasmashell nem indult el,
Xorgos bejelentkezőről sem; az oka nincs felderítve.

Az 1. rész próbái: a munkamenet-szkript hamis `systemctl`-lel és KWinnel (sorrend, takarítás akkor is, ha a KWin el sem indul); a
portál saját buszon az `aevum-portals.conf`-ot választja; tálca beágyazott KWinben négy oldalon, két kijelzővel, Meta-ra, az ablak
mérete végig ugyanaz; borító és profilkép felnagyítva; a `--packages` csomaglista feloldva 710 csomag, Dolphin nélkül. Nincs
kipróbálva: valódi belépés a javított szkripttel (rendszergazda nélkül nem telepíthető), Firefox-feltöltés, Prism, Flatpak
`OpenURI`, a Plasma utána, a teljes telepítés (`tests/install/run.sh`, KVM nélkül órák).

Talált, **nem javított** régi hiba (*Sonnet*): felső tálca **és** felső sáv együtt: a Meta-ra vagy gombbal nyíló indítópult rátakar a
tálcára, mert a horgony (`Taskbar.qml` `anchorOf` `inset`) nem számolja a felső sávot.

**2. rész: üvegsarkok, majd párbeszédek** (*Opus*)
- [x] **„Harapott” sarkok** (asztali menü, indítópult, appablakok, tálca, lenyíló lejátszó): `session/glass/`, `shell/Glass.qml`.
  - Ok: a shader körvonala élsimított, de a plugin csak az elmosott régió egész pixeles téglalapjaira rajzol, így a régió lépcsői levágják a
    simított szélt. Mérve az indítópult bal felső sarkán (`r` = 30, sötét háttér): a fényesség minden sorban egy lépésben ugrik 40-ről
    kb. 95-re, ott, ahol a régió lépcsője kezdődik. Az árnyék kivágása (`Glass.qml`, `hole`) kör alakú, a körvonal szuperellipszis.
  - Javítás: új javítófájl a hét után (`session/build-glass.sh` sorrendje): anyagos felületnél (`aevumMaterial` 1 és 2) a rajzolt terület
    1–2 px-szel nagyobb a régiónál, a körvonalat egyedül a shader vágja; a mért alak (`partBox`, `partShape`) maradjon az eredeti régióé, a
    `regionFall` térkép a ráhagyásban is adja meg a panel sorszámát. A képernyőszélen lévő (`open`) oldal és a nem illeszthető alakú panel
    ne változzon. Az árnyék ugyanazt a körvonalat kövesse.
  - Próba: felnagyított előtte-utána képek (a felhasználó kérte, meg kell mutatni) sötét és világos háttéren: menü, indítópult, appablak, tálca
    és kapszulái, lejátszó; `tests/layout/rim.sh` és `readability.sh` az előtte értékekkel összevetve; nyitás-zárás (`session/anim-proba.sh`).
- [x] **Tömör párbeszédek**: mind a hétben fix `Theme.dark ? "#262b3d" : "#ffffff"`: `shell/settings/ConfirmOverlay.qml` (a Gépház, Áruház,
  Fájlok, Terminál, Szövegszerkesztő, fájlválasztó és az asztal közös megerősítője), `shell/files/ConflictDialog.qml`, `KeysDialog.qml`,
  `ConnectDialog.qml`, `UnlockDialog.qml`, `shell/editor/FileDialog.qml`, `shell/terminal/SettingsDialog.qml`.
  - Ok: a KWin csak az ablak mögötti képet mossa el, az ablakon belüli tartalmat nem, ezért a sima áttetsző szín nem elég.
  - Javítás: egy közös lap (pl. `shell/DialogSheet.qml`), ami az ablak alatta lévő tartalmát mossa el (`ShaderEffectSource` és `MultiEffect`, csak
    nyitva), rajta az üveg tónusa, halvány éle és simított sarka. „Solid” ablakstílusnál, és ahol nincs elmosás, tömör marad.
  - Próba: mind a hét, sötét és világos módban, Glass/Mixed/Solid stílussal; a szöveg legalább 4,5:1; a billentyűk (`dialogkeys.js`) változatlanok.

**3. rész: hang és bejelentkező** (*Opus*)
- [x] **Auto-Mute** (ALC897: a hátsó kimenet nem szól, amíg az alsamixerben ki nem kapcsolják).
  - Ok: az illesztő „Auto-Mute Mode”-ja bedugott előlapi fejhallgatónál a hátsó kimenetet is némítja; a PipeWire útvonalai közül csak az
    `analog-output-speaker.conf` kapcsolja ki, az `analog-output-lineout.conf` nem. Az `alsa-utils` nincs telepítve, a beállítást semmi nem menti.
  - Javítás: udev-szabály a hangkártyákra (`controlC*`) és egy kis segéd, minden induláskor. Három választásnál („Line Out+Speaker” is van)
    „Speaker Only”; kettőnél csak akkor „Disabled”, ha van „Line Out” csatlakozó és nincs „Speaker Playback Switch”; máskor (laptop) nem nyúl
    hozzá. A fejhallgató melletti némítást a PipeWire végzi (`analog-output-headphones.conf`, `Front`: `switch = off`). Új fájlok a `session/files.sh`-ba,
    új csomagfüggőség csak ha kell (`session/csomagtarolo.md`). A döntés ALSA nélkül is tesztelhető függvény legyen.
  - Próba: a döntés egységtesztje; a valódi hang csak a felhasználó gépén (Rear, Front, mindkettő bedugva, újraindítás után is).
- [x] **Bejelentkező kijelzői** (sorrend, fő kijelző, felbontás, frissítési ráta, méretezés a Gépházból).
  - Ok: az SDDM alapból Xorgon fut (`DisplayServer=x11`), a KWin `kwinoutputconfig.json`-ját nem látja.
  - Javítás: `DisplayServer=wayland`, a `CompositorCommand` egy saját indító, ami a `kwin_wayland`-et futtatja (`--drm --no-lockscreen
    --no-global-shortcuts --locale1`), `GreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell` (a `layer-shell-qt` már fent van). Helye:
    `packaging/aevum-desktop/PKGBUILD` (`zz-aevum.conf`) és `session/install-login.sh`. A `~/.config/kwinoutputconfig.json` tartalmát a shell
    adja át változáskor és belépéskor (`LockLoginSync.qml` mintájára, csak `AEVUM_LOGIN_SYNC=1` mellett) egy root-segédnek a szabványos bemeneten; a
    segéd útvonalat nem fogad, mérethatárt és ismert kulcsokat, értékeket ellenőriz, rögzített helyre ír (`tools/login-wallpaper` és a
    policyja a minta). Az ICC-profilok útvonala ne menjen át.
  - Mentőút: ha a KWin a kapott beállítással nem indul el, az indító beállítás nélkül próbálja újra; konzolos visszaállás Xorgra a
    `session/bejelentkezo.md`-be. A `theme/login/Main.qml` a vezérlőket a `primaryScreen`-en mutatja: ellenőrizni, hogy ez Waylanden a fő kijelző-e.
  - A terv előtt kipróbálva: két virtuális kijelzős KWinben a `kwinoutputconfig.json` másolatából egy friss KWin visszaállította a sorrendet, a fő
    kijelzőt és a méretezést (1,25).
  - Próba: két virtuális kijelző fordított sorrenddel; hibás, hiányzó és más monitorra készült beállítás; belépés, kilépés, újra belépés mindkét
    munkamenetbe; a segéd tesztjei. Élesben először a VM-en, előtte belépés egy konzolon (Ctrl+Alt+F3).

**4. rész: dokumentáció** (*Sonnet*): az érintett témafájlok (`docs/glass.md`, `zar-bejelentkezo.md`, `hang-zene.md`, `fajlvalaszto.md`, `fajlok.md`,
`elrendezes.md`, `telepites-mentes.md`, `sajat-appok.md`), új sorok a `docs/valodi-gep-proba.md`-be (két monitor a bejelentkezőnél, ALC897, Prism, Firefox-feltöltés,
játék fölött a Meta), majd ez a rész rövidüljön.

Tudnivalók a próbákhoz:
- A csomagos VM-en a próbapadnak meg kell adni a telepített plugint: `AEVUM_GLASS_PLUGINS=/usr/lib/aevum/qt6/plugins` (az alap `/usr/local`), a
  kerethez `AEVUM_DECORATION_PLUGINS=/usr/lib/aevum/decoration/plugins`. Módosított shell: `AEVUM_LAYOUT_SHELL=<a shell/ másolata, cp -rL>`.
- Asztali menü: `pointer "300,200" 500ms rclick 300ms`. Zenekártya: `player test "Test Player" "Title" "Artist" 200`, majd
  `playercmd play`, `playercmd "artfile <kép>"`, `ipc media toggle`. Nagyítás: `ffmpeg -vf "crop=40:40:x:y,scale=480:480:flags=neighbor"`.
- Nincs kipróbálva: a Firefox feltöltése, a Prism, a valódi hangkártya és a valódi monitorok.

Korábban:
**A valódi gépes telepítés sikerült** (Radeon RX 7600, két monitor), az ott talált hibák javítva: a tálca csak a fő kijelzőn is
lehet; a kurzor rázásra nagyítása kikapcsolható; kurzortéma választható és hozzáadható; a Plasmára utaló szövegek eltűntek; a
tálcaikonok egységes színűek; a Firefoxban megvan mindhárom ablakgomb; a hangcsatlakozó a Hang oldalon és a vezérlőközpontban
választható; a Terminál világos színei olvashatók. Kipróbálva beágyazott KWinben (két virtuális kijelző, hamis hangkártya és egér,
valódi Firefox). Nincs kipróbálva: a valódi gépen, ALC897-tel, a valódi Spotifyjal; oda a következő kiadással kerül. Az óra Windows mellett is kész: a telepítő a többi
lemezen is Windowst keres, és ha talál, helyi időben hagyja az órát; a Gépház Dátum és idő oldalán kapcsoló. Következő lépés:
kiadás, utána a
`docs/valodi-gep-proba.md` új sorai a gépen (*Sonnet*).

Korábban:
**Valódi gépes próba előkészítve**: az `install-arch.sh --packages` az Arch ISO-ból rögtön a kész, aláírt csomagokból teszi fel
az Aevumot; a Windowst, a Windows indítóját vagy BitLockert tartalmazó lemezt visszautasítja, felülbírálni nem lehet. Új naplógyűjtő
(`session/aevum-logs`, a következő kiadástól a csomagban is), kezdőknek való útmutató (`session/valodi-gep.md`), próbapad (`tests/install/`).
Kipróbálva emulált UEFI-gépen, a valódi Arch ISO-val: 12 Windowsos és BitLockeres lemezkép (valódi BitLocker-mintákkal)
visszautasítva, bitre változatlan, a régi szkript mindet felülírta volna; teljes telepítés az éles kiadásból (r244), utána indulás a
lemezről, bejelentkezés, mentés, frissítő, naplógyűjtés a rendszerből és ISO-ról is. Nincs kipróbálva: valódi gép,
valódi Windows-lemez, valódi videókártya, Wi-Fi a telepítőben. Az Nvidia-driver nincs benne a telepítőben. Az adatlemezt a
telepítő nem utasítja vissza, de megmutatja, mi van rajta, és ha fájlok is, hosszabb megerősítést kér; AMD kártyához felteszi a
`vulkan-radeon`-t (mindkettő emulált gépen kipróbálva, a Ventoy nem). Következő lépés: telepítés az útmutató szerint (a kisebb hibák javítása *Sonnet*).

Korábban:
Az **új logó kész** (gyöngyfehér csempe sötét „A”-val). A Gépház főoldala, a Névjegy és az üdvözlő a teljes csempét
mutatja, a felső sáv a felhasználó döntése szerint egyszínű „A” maradt. Kipróbálva beágyazott KWinben, az igazi shellel,
világos és sötét módban. Nincs kipróbálva: valódi bejelentkezés, telepített csomag, valódi gép. A csomagból telepített
gépekre a következő kiadással kerül.

Korábban:
A **csomagtároló 7e szakasza kész** (a Frissítés oldal szövegei és a dokumentáció), ezzel a 7. szakasz minden része megvan.
A „start menu” helyett „az elsőként megjelenő menü” szerepel; az üveghatás, a döntést kérő és a régóta elmaradt frissítés
szövege érthetőbb; a mentések nézete megmondja, hogy a saját fájlok nincsenek bennük; ha régóta nem jött új lista, az oldal
ezt írja a „naprakész” helyett (próbahelyzet: `tests/update-page/run.sh old`). Kipróbálva beágyazott KWinben, hamis segédekkel,
magyarul. Nincs kipróbálva: a csomagból telepített gépen, a mentésből induló gép ablakai. Következő lépés: a felhasználó
próbája, majd saját kiadás (benne a 7d utáni javítás is). Utána jöhet az Áruház 5. szakasza.

Korábban:
A **csomagtároló 7d szakasza kész**, a felhasználó VM-je átállt, és a régi KWines próba (6.8.3-ról a mostanira, a Gépház Frissítés
oldaláról, valódi asztalon) minden lépése sikerült. Egy hiba jött elő, **javítva**: telepítés közben (kb. 77%) megjelent a
Quickshell „Config reload failed … @shell.qml[-1:-1]: File not found” ablaka. Oka: a futó shell figyelte a saját fájljait, és a
félig kicserélt mappából töltött újra; a betöltőképernyő is így tett volna, a többi ablak nem. Mostantól a csomagból futó shell
nem tölt újra, a fejlesztői igen; az `aevum-shell` frissítése ezért újraindítást kér. Próba eldobható rendszerben, csomagcserével
nyitott ablakok mellett (`tests/release/swap.sh`): a kiadott r239-cel ugyanez a hiba előjött (shell, betöltőképernyő); a
javítottal a shell, a betöltőképernyő, a Gépház, Fájlok, Terminál, Szövegszerkesztő, Áruház, fájlválasztó és az üdvözlő sem
töltött újra, nem állt le; a fejlesztői shell mentéskor újratöltött (közvetlenül és hivatkozáson át is). Nincs kipróbálva: a
jelszókérő (rendszerbusz kell hozzá; a figyelés ott eddig is ki volt kapcsolva), a javítás valódi gépen, a visszaállítás az
átállás után. Következő lépés: saját kiadás a javítással (a felhasználó indítja). Az r239-ről erre frissítve az ablak **még egyszer
megjelenhet**, mert akkor még a régi shell fut. Utána a **7e** (*Sonnet*).

Korábban:
A **csomagtároló 7d szakasza** (a gépek átállítása a csomagokra). Kész: az átállító szkript
(`session/switch-to-packages.sh`), a frissítő segéd (régi lista jelzése, egyszeri újrakezdés), a `remove-dev.sh` és a
munkamenet javítása (a csomagok és a fejlesztői telepítés egymás mellett), a tárolók sorrendje (`packaging/repositories.conf`: a
tükrökről eltűnt csomagok miatt a mi csomagjaink sem jöttek volna le). Leírás: `session/csomagtarolo.md` „Átállás a csomagokra
(7d)”. Kipróbálva eldobható rendszerben, 2026-11-20-i Archról (KWin 6.8.3): átállás az éles kiadásra és a mostani kódra;
net nélkül; meghiúsult telepítés; áramszünet két ponton, net nélküli folytatással; Ctrl+C; utána a munkamenet, és a fejlesztői
telepítés a csomagok fölé és vissza. A kiadás kiment (`packages-20261224-15`), és **a felhasználó VM-je átállt**, az ellenőrzések jók.
Próba régi KWinről valódi asztalon: `tests/switch/old-machine.sh`, az átállás előtti VM-pillanatképből.

Korábban:
A **csomagtároló 7c szakasza kész** (napi figyelés, automatikus próba, jóváhagyás): naponta 04:17 UTC-kor magától fut. A kis
Arch-frissítés sikeres próba után magától kimegy, a KWint, Qt-t, Plasmát vagy saját csomagot érintő jóváhagyásra vár. Leírás:
`session/csomagtarolo.md` „Napi figyelés (7c)”. Kipróbálva a GitHubon, kiadás nélkül: a figyelés, a teljes fordítás, és
frissítés az első kiadásról üres rendszerben, a munkamenettel (szoftveres videókártyán). Kipróbálva a gépen: elrontott shell és
nem illő KWin megbukik; hamisított, aláíratlan és idegen kulccsal aláírt `[aevum]` lista elutasítva; átállás aláírtról
aláíratlan Arch-listára; a kiadó és értesítő szkriptek hamis `gh`-val. Nincs kipróbálva: valódi kiadás az új úton (kicsi és
jóváhagyott), a hibajegyek és az e-mailek, a várakozó futás leváltása, újrafordítás új KWinhez vagy Qt-hoz a régi kódból, a
45 napos figyelmeztetés élesben. Következő lépés: a felhasználó próbája, utána a **7d** (a gépek átállítása, *Opus*).

Korábban:
A **csomagtároló 7b szakasza kész**, az első kiadás kint van (`packages-20261223-4`, 7 csomag). Kulcskészítő
(`packaging/make-key.sh`), `aevum-keyring`, fordítás és aláírás a GitHubon (`.github/workflows/packages.yml`,
`packaging/sign.sh`, `packaging/release.sh`); a kiadást a felhasználó indítja és hagyja jóvá. Leírás:
`session/csomagtarolo.md` „Aláírás”. Kipróbálva az éles kiadáson: a pacman kötelező aláírás-ellenőrzéssel a nyilvános címről
letölti mind a négy listát és mind a hét csomagot, a kulcs a repóban lévővel egyezik. Eldobható kulccsal: az elrontott vagy
aláíratlan fájl és az idegen kulcs elutasítva. Nincs kipróbálva: az éles kiadás telepítése és frissítés belőle (a gépek még
nem innen frissítenek, ezt a 7d kapcsolja át); a második kiadás, amikor a változatlan csomag a régiből jön át (csak hamis
`gh`-val). Következő lépés: a **7c** (napi figyelés, automatikus próba, jóváhagyás, *Opus*); még nincs elkezdve.

Korábban:
A **csomagtároló 7a szakasza kész** (csomagok): `packaging/build.sh` hat csomagot és egy helyi, aláíratlan
tárolót készít (`aevum-shell`, `-theme`, `-effects`, `-backup`, `-desktop`, `quickshell`; az `aevum-keyring` a 7b-ben jön,
mert kulcs kell hozzá). Egyetlen fájllista van (`session/files.sh`), ebből dolgozik a fejlesztői telepítő is; kivenni a
`session/remove-dev.sh` tudja. Leírás: `session/csomagtarolo.md` „Hogyan készülnek”. Kipróbálva üres, eldobható
rendszerben: telepítés a helyi tárolóból, más verziójú KWin elutasítása, a munkamenet indulása a csomagokból virtuális
kijelzőn (glass, telítettség, keret, Terminál, Fájlok), a fejlesztői telepítés be- és kivétele. Nincs kipróbálva: a valódi
VM-ben, valódi bejelentkezéssel, polkit-jelszókéréssel; a mentés beállítása csomagból, Btrfs-en. A
felhasználó a valódi VM-ben kipróbálta az átírt telepítőket, sikerült. Következő lépés: a **7b** (kulcs, fordítás és aláírás
a GitHubon, *Opus*).

Korábban:
**Felkészülés a nyílt forráskódra**, és jóváhagyva a **saját csomagtároló terve** (`session/csomagtarolo.md`; egy nyilvános
repó, a csomagok a Releases-ben, kézi jóváhagyás). Kész: titokkeresés a teljes előzményben (nincs találat), a commit
üzenetekből kikerültek a Claude-sorok (minden commit azonosítója megváltozott; a régi klónokat újra kell klónozni), GPL-3.0
licenc, rövid README. A repó nyilvános.

Korábban:
A **mentés 6. szakasza kész** (beépülés): **Gépház megnyitása** kártya az Áruház Frissítések oldalán, két parancs a
keresőben (Meta+Space), dokumentáció. Közben javítva az 5. szakasz két hibája: a frissen induló Gépház eldobta a
Frissítés oldalra szóló kérést (az értesítés **Open** gombja a Kezdőlapra vitt), és mentésből indulva az oldal nem
látszott. Kipróbálva: beágyazott KWinben magyarul, hamis segédekkel, egérrel és billentyűkkel; a mentésből indulás
feltétele csak mintasorokon. Nincs kipróbálva: a telepített munkamenet, sötét mód, keskeny ablak. Következő lépés: a
felhasználó próbája, utána az Áruház 5. szakasza (rendszercsomagok, *Opus*) vagy a mentés 7. szakaszának terve
(saját csomagtároló, *Opus*).

Korábban:
A **mentés 5. szakasza kész**: a Gépház **Frissítés oldala** (A változat), a mentések listája visszaállítással, a
magától letöltés értesítéssel. Leírás: `session/mentes.md` „A Frissítés oldal”. Kipróbálva: hamis segédekkel, virtuális
KWinben (állapotok képernyőképen, magyarul; a gombok műveletei kódból indítva, nem egérrel), a shell értesítése és a
kikapcsolás-gomb védelme próbapadon. Nincs kipróbálva: valódi frissítés és visszaállítás az oldalról, egér és
billentyűzet, sötét mód, keskeny ablak. A felhasználó próbája sikerült.

Korábban:
A mentés 5. szakaszának **látványterve**: a Gépház Frissítés oldalának látványterve kész (`design/update.html`), három
változatban: A (egy kártya, javasolt), B (négy lépés), C (idővonal). Kód még nincs. Következő lépés: a felhasználó
választ, és dönt a kérdést igénylő frissítésekről (javaslat: az oldal csak kiírja, hogy most nem telepíthető, a
döntést a 7. szakasz csomagtárolója hozza meg előre); utána a megvalósítás (*Sonnet*).

Korábban:
A **mentés 4. szakasza kész** (frissítő segéd): `aevum-update check | status | install | download | cancel`
(`tools/update`), a `sudo session/install-backup.sh` telepíti, a munka külön rendszeregységben fut. Leírás:
`session/mentes.md` „A frissítő segéd”. Kipróbálva: egységtesztek és `tests/update/run.sh` (valódi pacman eldobható
gyökérben, helyi próbatárolóval: csere, ütközés, megszakadt hálózat, sérült csomag, kevés hely, mentés hibája, leállítás
letöltés és telepítés közben, félbevágás és folytatás); az ellenőrzés a valódi Arch-tárolókkal. A
felhasználó a valódi VM-ben kipróbálta, sikerült.

Korábban:
A **mentés 3. szakasza kész** (indulás mentésből, ha az asztal nem indul): a GRUB menüjében „Mentett állapotok” / „Saved
states”, onnan indulva a shell felajánlja a végleges visszaállítást (`shell/BackupStart.qml`). Az `install-backup.sh`
telepíti, a lépések és a működés: `session/mentes.md`. Kipróbálva emulált gépen, ugyanezzel a felosztással: telepítés,
elrontott kernel, indulás mentésből a GRUB menüjéből, végleges visszaállítás és visszavonás onnan, újraindítás; a kérdés
beágyazott KWinben, hamis segéddel. A felhasználó a valódi VM-ben kipróbálta, működött.

Korábban:
A **mentés 2. szakasza kész** (visszaállítás): `aevum-restore list | restore <sorszám> | undo` (`tools/restore`), a
`sudo session/install-backup.sh` telepíti. Az aktuális és az új rendszer egyetlen lépésben cserél helyet, a jelszavak és a
`/home` maradnak, a nem induló mentést visszautasítja. Kipróbálva: egységtesztek; emulált gépen, ugyanezzel a felosztással,
GRUB-ból indulva: elrontás, visszaállítás, visszavonás újraindítás előtt és után, félbemaradt visszaállítás takarítása,
hiányzó kernel, futó pacman, polkit-műveletek. A felhasználó a valódi
VM-ben kipróbálta: a visszaállítás és a visszavonás is működött.

Korábban:
A **mentés 1. szakasza kész** (`session/install-backup.sh`, `session/backup/`): minden pacman-művelet előtt és után mentés
készül, óránként takarítás; a legutóbbi két rendszerfrissítés és a legutóbbi három bármilyen művelet mentései maradnak.
Kipróbálva emulált gépen, ugyanezzel a felosztással: telepítés, újrafuttatás, sima és fontos csomag, megtartás, kikapcsolás,
más felosztás. Nincs kipróbálva: a valódi VM-ben (jelszó kell hozzá), a `setup-dev.sh` részeként, valódi `pacman -Syu`-val.
A felhasználó a valódi VM-ben telepítette, a mentések elkészülnek.

Korábban:
**Az átállás az új (Btrfs) VM-re megtörtént**, a munka ott folyik. Következő lépés: a mentés/frissítés **1. szakasza**
(mentés, `session/mentes.md`, *Opus*). A gépen beállított értékek **az új fiókok alapértékei lettek**
(`docs/elrendezes.md`; az ablakkeret miatt telepítés kell: `sudo session/install-dev.sh`). Az **indítópult átalakítása is kész** (beágyazott KWinben kipróbálva). Következő lépés: a felhasználó próbája,
utána a mentés 1. szakasza (*Opus*).

Korábban:
A `CLAUDE.md` részletei **témánként a `docs/` alá kerültek**, szó szerint; a `CLAUDE.md`-ben az általános rész és a
„Témafájlok” táblázat maradt. Ahol lentebb „részletek a `CLAUDE.md`-ben” áll, ott a megfelelő `docs/` fájlt kell
nézni, a „Valódi gépen még kipróbálandó” lista a `docs/valodi-gep-proba.md`. Szkripttel ellenőrizve, hogy egyetlen
sor sem veszett el. Következő lépés változatlan: a lenti.

Korábban:
A Gépház rendszerfrissítő oldalának szakaszterve **jóváhagyva** (`session/mentes.md`). A **0. szakasz szkriptjei és
útmutatója készen vannak**: `session/install-arch.sh` (alaprendszer az Arch ISO-ból, UEFI + Btrfs), `session/setup-dev.sh`
(minden Aevum-telepítő sorban), `session/build-quickshell.sh` (újraépítés, ha a csomag más Qt-hoz készült), kezdőknek:
`session/uj-vm.md`. Kipróbálva emulált UEFI-gépen, a valódi Arch ISO-val, kis csomagkészlettel: megszakítás
(a lemez változatlan), telepítés, indulás a lemezről, foglalt lemez felismerése; a teljes csomaglista feloldódik; a
Quickshell újraépül. Nincs kipróbálva: VMware-ben, a teljes csomaglistával, a `setup-dev.sh` egyben, Windowsos lemez.
Következő lépés: a felhasználó az útmutató szerint létrehozza az új VM-et és átáll; utána ott az 1. szakasz (mentés, *Opus*).

Korábban:
Az **Áruház 6. szakasza kész** (végső próba). Beágyazott KWinben, világos és sötét módban, valódi egér- és
billentyűeseményekkel: böngészés a valódi Flathub-katalógus másolatával, keskeny ablak magyarul; telepítés,
leállítás, bezárt ablak és értesítés, frissítés, megnyitás, eltávolítás saját próbaforrásból, eldobható
telepítésben. Javítva: a két QML-figyelmeztetés (és mögötte egy hiba: a keresésből átlépve a „Vissza” nem a
találatokhoz vitt); Tab-bal a hosszú lapok nem görgettek utána (az `AppWindow`-ban, a Gépházra is hat); a
nagyított kép mögött a Tab és az Enter láthatatlan gombokat nyomott; a frissítéseknél a régi verziószám
jelenhetett meg. Nincs kipróbálva: telepítve, rendszerszinten a polkittal, valódi flathubos app telepítése a
felületről, a systemd-időzítő. Következő lépés: a felhasználó próbája (`sudo session/install-dev.sh`), majd a
Gépház rendszerfrissítő oldala (*Opus*), ami az 5. szakasz előfeltétele.

Korábban:
Két javítás az Áruházban: a listák „Install” gombja tömör kiemelőszínű lett, a Bazaar kikerült az ajánlott és a
népszerű appok közül (keresésben marad). Kipróbálva: `cargo test -p aevum-store`, képernyőkép beágyazott KWinben
világos és sötét módban; telepítve nem. Következő lépés: a lenti, 4. szakasz utáni.

Korábban:
Az **Áruház 4. szakasza kész** (beépülés): bezárt ablaknál értesítés haladással és Stop gombbal, automatikus
appfrissítés (időzítő, kapcsoló az Áruház beállításaiban, mért kapcsolaton nem), Flatpak-appok eltávolítása a Gépház
Alkalmazások oldalán, Áruház a dokkon (új fióknál), Meta+Space-ről keresés az Áruházban. Leírás a `CLAUDE.md` Áruház
részében. Kipróbálva: `tests/flatpak/store.sh` (benne az automatikus frissítés), beágyazott KWinben hamis segéddel,
valódi kattintásokkal. Nincs kipróbálva: telepítve, a systemd-időzítő, valódi mért kapcsolat. Következő lépés: a
felhasználó próbája (`sudo session/install-dev.sh`); utána a 6. szakasz (végső próba, *Sonnet*) vagy a Gépház
rendszerfrissítő oldala (*Opus*), ami az 5. előfeltétele.

Korábban:
Az **Áruház 3. szakasza kész**: az ablak (`shell/store/`, a terv A változata): kezdőlap, kategóriák, keresés, app oldala,
Telepítve, Frissítések, Beállítások, „nincs internet”, üres és hibás állapotok, keskeny ablak, magyar fordítás. Leírás a
`CLAUDE.md` Áruház részében. Kipróbálva beágyazott KWinben képernyőképekkel (világos és sötét mód, keskeny ablak, nincs
internet, hosszú appnév), saját aláírt próbaforrásból valódi telepítéssel, leállítással és eltávolítással. Nincs kipróbálva:
telepítve a valódi munkamenetben, a valódi Flathubról és rendszerszinten, billentyűzettel. Következő lépés: a felhasználó
próbája (`sudo session/install-dev.sh`), majd a 4. szakasz (*Sonnet*): értesítés a bezárt ablak után, automatikus
appfrissítés kapcsolóval, Gépház Alkalmazások oldala, dokk, kereső.

Korábban:
Az **Áruház 2. szakasza kész**: `aevum-store` (`tools/store`), az áruház segéde, ablak nélkül: katalógus, keresés magyar szavakkal,
ajánlók, app adatai, letöltési méret a közös résszel, telepített és frissíthető appok, telepítés, frissítés, eltávolítás haladással és
leállítással. Leírás: `session/aruhaz.md` „A segéd”. Kipróbálva: egységtesztek; a valódi Flathub-katalógus (keresések, méretek);
`tests/flatpak/store.sh` felhasználói és rendszerszintű eldobható telepítéssel (megszakítás, átnevezett app, helyhiány, megszakadó
hálózat); a Flathubról a Számológép telepítése és eltávolítása eldobható mappában (kiírt letöltés 778 MB, valódi 596 MB). Nincs kipróbálva: a gép valódi rendszerszintű telepítése és a polkit jelszókérése.

Korábban:
Az **1. szakasz (alapok)** a felhasználónál telepítve és kipróbálva, rendben. `flatpak` függőség, a Flathub mint
forrás, előre létrehozott exportmappák, az ikon- és kurzortéma `Aevum-Icons` és `Aevum-Cursors` néven a `/usr/share/icons`-ban
(a Flatpak-appok csak azt látják). Kipróbálva a `tests/flatpak` próbapadon, beágyazott KWinben, eldobható telepítéssel: futás
közben telepített app megjelenik az indítópultban, a fájlválasztó a miénk, az app a kiválasztott fájlt olvassa és menti; a
`libflatpak` Rust-könyvtár fordul.

Korábban:
Megvalósítva az **első indítás varázsló** (`design/welcome.html` B változata; `shell/welcome/`, `tools/keyrow`,
részletek a `CLAUDE.md`-ben). Új fiók első belépésén magától indul, a nyelv lépés nélkül; meglévő fiókban a Gépház
Névjegy oldaláról nyílik. Kipróbálva beágyazott KWinben (képernyőképek, IPC, pár valódi billentyű és kattintás; a
nyelvváltás hamis rendszerszolgáltatással, a Wi-Fi hamis hálózatokkal); a telepített munkamenetben és valódi új
fiókkal nem. Telepítéshez: `sudo session/install-dev.sh`, utána újra bejelentkezés. A felhasználó
kipróbálta.

A telepítő segédje a `/etc/aevum/installer.conf`-ba írja (`user=`, `asked=language keyboard`), amit már megkérdezett, így
azok a lépések kimaradnak.

Ismert hiányosságok: a Wi-Fi hálózat sora és gombjai csak egérrel érhetők el (a Gépházzal közös `NetworkRow`).

Korábban:
Megvalósítva a **zár- és bejelentkezőképernyő beállításai** (`design/lockeditor.html` C változata, kész stílusok
nélkül): Gépház → „Lock screen”, minden kézzel állítható, „Defaults” gombbal; a világos saját képen a szöveg
olvasható lett (részletek a `CLAUDE.md`-ben). Kipróbálva: `session/lock-proba.sh` (alap és teljesen átállított
beállításokkal is hibátlan), a `tools/login-wallpaper` tesztjei, beágyazott KWinben képernyőképek és pár
egérkattintás. Nincs kipróbálva: a telepített munkamenet, valódi zárolás és bejelentkezés, `pkexec`.
Telepítéshez: `sudo session/install-dev.sh`, `sudo session/install-lock.sh`, `sudo session/install-login.sh`,
utána újra bejelentkezés. A felhasználó kipróbálta.

Eldöntendő: a beépített világos hátterek (spirál, színátmenetek) fényereje a régi maradt; a világos részeken a fehér
szöveg ott is gyenge lehet, a saját képekhez készült tompítás rájuk is bekapcsolható.

Korábban:
Elkészült a **zár- és bejelentkezőképernyő-szerkesztő terve** (`design/lockeditor.html`), választásra vár. Gépház-oldal
(„Zárképernyő”, a Személyre szabás alatt), három változat: A „Kész stílusok” (előnézet, nyolc stílus egy kattintással,
a többi a „További beállítások” alatt), B „Szerkesztés a képernyőn” (teljes méretben, az óra egérrel húzható öt
helyre), C „Előnézet és beállítások” (minden beállítás egyszerre). Javaslat: A. Állítható: az óra helye, formája,
betűtípusa, mérete, színe, a dátum és a háttér elmosása; a jelszómező helye nem. Kipróbálva Firefoxban képernyőképekkel és szkriptelt
kattintásokkal (az óra egyik kombinációban sem ér a jelszóhoz, 1280×720-tól 1920×1080-ig); valódi egérrel nem.
A megvalósításhoz:
- a bejelentkező nem látja a felhasználó mappáját: a beállítást szűk, `pkexec`-es segéddel kell átadni, mint a
  hátteret (`tools/login-wallpaper`), rögzített értékkészlettel;
- új betűk: `ttf-nunito`, `adobe-source-serif-fonts` (Arch extra) az `install-dev.sh`-ba és a `Packages.keep`-be;
- az óra méretét a hely korlátozza (lenti sarokban a szélesség, középen a magasság);
- világos saját képnél a mostani .35-ös fátyol kevés: fehér képen a fehér szöveg számolva kb. 2,3:1, a terv .56-tal
  kb. 4,5:1.
Eldöntendő: saját háttérkép a zárképernyőnek; értesítések zárolva (a tervben egyik sincs). Következő lépés: a
felhasználó választ, utána a megvalósítás (*Sonnet*).

Korábban:
Megvannak a **Terminál beállításai** (Ctrl+, vagy ⋯ → „Settings…”): betűméret (megjegyzi), betűtípus, öt színséma,
visszagörgethető sorok száma (részletek a `CLAUDE.md` Terminál szakaszában). Az előzmény hosszához kis C++ modul
kellett (`tools/term-history`, az `install-dev.sh` fordítja). Kipróbálva beágyazott KWinben; a telepített
munkamenetben és a telepítő szkript új része nem. Telepítéshez: `sudo session/install-dev.sh`, utána új
terminálablak. Következő lépés: a „Rendezett terv” C. pontjának többi eleme, a zár- és bejelentkező-szerkesztő
terve (*Opus*).

Korábban:
Javítva a Terminál hibája (futó programnál Alt+F4 után az ablak visszajön a kérdéssel), és a Szövegszerkesztő
az angol szöveget is ellenőrzi (`hunspell-en_us`; a szótárt a szöveg nyelve választja). Kipróbálva beágyazott KWinben
(ablakbezárás a KWinnel, valódi billentyűk, a csomagokból kicsomagolt szótárak); a telepített munkamenetben nem.

Előtte: megvalósítva a saját **Szövegszerkesztő** (`design/editor.html` B változata; `shell/editor/`, `tools/editor`,
részletek a `CLAUDE.md`-ben). Az Aevum munkamenetben a KWrite helyett nyitja a szövegfájlokat; új függőség:
`hunspell-hu`, `hunspell-en_us` (mellé `sonnet`, `syntax-highlighting`). Kipróbálva egységtesztekkel és beágyazott KWinben
(IPC, valódi billentyűk). Nincs kipróbálva: a telepített munkamenet, egérkattintás és -kijelölés, húzás.
Telepítéshez: `sudo session/install-dev.sh`, utána újra bejelentkezés. Következő lépés: a felhasználó kipróbálja;
utána a Terminál beállításai (*Sonnet*).

Ismert hiányosságok:
- Szerkesztő: gépelés után egy-egy hibás szó piros betűvel, rózsaszín háttérrel jelenhet meg a pontozott vonal
  helyett (a Sonnet formázása, kinézeti).

Korábban:
Elkészült a saját szövegszerkesztő terve (`design/editor.html`, a „Rendezett terv” C. része), választásra várt (azóta a B
megvalósítva, lásd fent). Három változat: A „Oldalsáv” (megnyitott és legutóbbi szövegek balra, mint a Terminálban),
B „Egy lap” (nincs oldalsáv, felül Új, Megnyitás, Mentés; lapok két fájltól), C „Jegyzetfüzet” (a Dokumentumok
szövegei listában, magától ment). Javaslat: B. Kipróbálva Firefoxban képernyőképekkel és szkriptelt kattintásokkal,
fizikai egérrel és billentyűzettel nem. A megvalósításhoz: a kódszínezés (`org.kde.syntaxhighlighting`) és a
helyesírás-ellenőrzés (`org.kde.sonnet`) QML-modulja a fejlesztői gépen megvan, de a magyar szótár (`hunspell-hu`) nincs
telepítve; új függőségként mindhárom kell az `install-dev.sh`-ba és a `Packages.keep`-be. Hogy a modulok a
Quickshellben működnek-e, még nincs kipróbálva. Következő lépés: a felhasználó választ, utána a megvalósítás (*Sonnet*).

Korábban:
A Terminál promptja powerline stílusú lett (színes, összeérő szakaszok, lekerekített kezdés), a Terminál betűje a
JetBrains Mono Nerd Font (részletek a `CLAUDE.md` Terminál szakaszában). Beágyazott KWinben képernyőképekkel
ellenőrizve világos és sötét módban (a betű a csomagból kicsomagolva): a szakaszok rés nélkül illeszkednek. Nincs
kipróbálva: a telepített munkamenet, tört méretezés, betűméret-váltás. Telepítéshez: `sudo session/install-dev.sh`
(új csomag: `ttf-jetbrains-mono-nerd`), utána új terminálablak. Következő lépés: a Terminál beállításai (betű,
színek, előzmény hossza) (*Sonnet*).

Korábban:
A Terminál promptja Starship lett, a mi beállításunkkal (`shell/terminal/zsh/starship.toml`, részletek a
`CLAUDE.md` Terminál szakaszában): kétsoros, mappa, git ág változásjelekkel, hosszú parancs ideje, alatta ❯.
Kipróbálva pszeudoterminálban (hiba, idő, saját `~/.zshrc` felülírása, `starship` nélkül) és a valódi Terminál
ablakban beágyazott KWinben, sötét és világos módban, a csomagból kicsomagolt `starship`-pel. Nincs kipróbálva: a
telepített munkamenet. Telepítéshez: `sudo session/install-dev.sh` (új csomag: `starship`), utána új terminálablak.

Korábban:
Megvalósítva a Terminál új kinézete (`design/terminal.html`, a jóváhagyott A változat útvonalsáv, git-ág és Helyek
nélkül): lapok az oldalsávon, keresés (Ctrl+Shift+F), állapotsor, keskeny ablakban lapsor (részletek a `CLAUDE.md`
Terminál szakaszában). Közben javítva: a görgetés (Ctrl+Shift+nyilak, görgetősáv) eddig nem működött, és a mínusz
ikon (a „kis méret” gombon is) üres volt. Kipróbálva beágyazott KWinben IPC-vel és valódi billentyűeseményekkel,
világos és sötét módban. Nincs kipróbálva: a telepített munkamenet, egérkattintás, a görgetősáv húzása, fish.
Telepítéshez: `sudo session/install-dev.sh`, utána új terminálablak. Ötlet: a kurzor és a kijelölés a kiemelőszínt
kaphatná (a motor ezt QML-ből nem engedi, a sémafájlt kellene generálni).

Korábban:
Elkészültek a saját háttérképek: **Üvegspirál** (világos/sötét, a móddal vált, új telepítés alapja) és
**Üveggyűrűk** (`theme/wallpapers/`, a Gépházban, a zár- és a bejelentkező képernyőn is; részletek a `CLAUDE.md`
Háttérkép szakaszában). A meglévő választás megmarad. Kipróbálva beágyazott KWinben képernyőképekkel: asztal mindkét
módban, Gépház, zár- és bejelentkező előnézet. Nincs kipróbálva: a telepített munkamenet és a valódi bejelentkező.
Telepítéshez: `sudo session/install-dev.sh`, `install-lock.sh`, `install-login.sh`.

Előtte:
Elkészült a Terminál új megjelenésének terve (`design/terminal.html`, a „Rendezett terv” C. része), **választásra
vár**, a shellhez még nem nyúltunk. Három változat: A „Oldalsáv” (lapok és helyek balra, mint a Fájlokban), B
„Kártya” (lapsor és a szöveg saját kártyán), C „Parancsok” (jobb oldalt a futtatott parancsok listája). Javaslat: A.
Kipróbálva Firefoxban képernyőképekkel és szkriptelt kattintásokkal. Következő lépés: a felhasználó választ, utána a
megvalósítás (*Sonnet*). (Azóta megvalósítva, lásd fent.)

Előtte:
Kész az asztali ikonok (a „Rendezett terv” B. pontja): az Asztal mappa az első kijelzőn, kijelölés, húzás, menük,
billentyűk, kis/közepes/nagy ikon, rácshoz igazítás, automatikus rendezés (`shell/desktop/`, részletek a
`CLAUDE.md`-ben). Kipróbálva: egységtesztek és beágyazott KWinben valódi egér- és billentyűeseményekkel. Nincs
kipróbálva: a telepített munkamenet, fizikai egér és billentyűzet. Telepítéshez: `sudo session/install-dev.sh` (új
segéd), utána újra bejelentkezés. A „Rendezett terv” B. részéből a saját háttérképek is elkészültek (lásd fent).

Előtte:
Kész a választható hangcsomag (Gépház, Sound): az `ocean`, a `freedesktop` és a telepített hangtémák közül, „Play”
gomb az értesítés, a hangerő és a képernyőkép hangjához, „Add sound pack” mappából, ZIP-ből vagy tarból (a
hozzáadott törölhető), a hiányzó hang az alapkészletből jön (`tools/files/src/sounds.rs`, részletek a
`CLAUDE.md`-ben). Kipróbálva: `cargo test`, és beágyazott KWinben egérkattintással, hamis lejátszóval. Nincs
kipróbálva: hallásra, a telepített munkamenet, valódi (letöltött) hangtémák. Telepítéshez:
`sudo session/install-dev.sh` (új segéd), utána újra bejelentkezés. Következő lépés: a „Rendezett terv” B. részéből
a saját háttérképek (*Opus*) vagy az asztali ikonok (*Sonnet*).

Előtte:
Bekötve a rendszerhangok (a „Rendezett terv” B. része), a felhasználó által választott `ocean` készlettel
(`shell/Sounds.qml`, részletek a `CLAUDE.md`-ben): értesítés (sürgősnél figyelmeztető hang), hangerő-billentyű és
-csúszka, képernyőkép; „Ne zavarj” mellett az értesítés néma; kapcsoló: Gépház, Sound, „System sounds”. A
fényképezőgép-hang az Oceanben nincs, ezért a freedesktop készletéből jön. Az Ocean fájljai CC BY-SA 4.0 jelzésűek
(nem LGPL, az csak a csomag adata), köszönet: `theme/sounds/`. Kipróbálva beágyazott KWinben hamis lejátszóval: hogy
mikor melyik fájl indul; a hangot nem hallgattam meg, a telepített munkamenet nincs kipróbálva. Telepítéshez:
`sudo session/install-dev.sh`, utána újra bejelentkezés. Következő lépés: a „Rendezett terv” B. részéből a saját
háttérképek (*Opus*) vagy az asztali ikonok (*Sonnet*).

Előtte:
Kész a tálca olvashatósága zsúfolt háttéren (a „Rendezett terv” B. része). Ok: az egész tálca egy szövegszínt
választott a háttér átlagából, így félig fehér ablak vagy széles csíkok fölött a másik fele 2–3,4:1 volt; a rendszer
módja nem számít. Most a glass plugin (`session/glass/local-tone.patch`) a sáv fényességét 96 szeletben is átadja, a
gombok, nevek és ikonok a mögöttük lévő szerint kapnak világos vagy sötét színt (`LocalTone.qml`), és ha egy szó alatt
vált a háttér, halvány betű alakú udvart (`Halo.qml`). Az üveg nem lett sűrűbb: ahol a szín vált, ott a helyi többlet
tónus el is marad. Ugyanez hat a felső sávra, a sarokkapszulára és a zenevezérlőre. Mérve beágyazott KWinben nyolc
háttéren, sötét és világos módban (a legrosszabb 2%, előtte → utána): félig fehér ablak 3,15 → 5,54, fehér folt az óra
mögött 1,95 → 4,19, széles csíkok 2,51 → 4,31, élénk színek 3,40 → 4,67, sima sötét és világos változatlan (9,01,
14,57). Gyenge pont maradt: keskeny (40 px-es) csíkokon egy ikon 3,37 (előtte 3,25), hegyes háttéren 4,30 (előtte 4,48),
„Thick” üvegen egy ikon 2,83. Az appok színes ikonjaihoz nem nyúltam (fehér csempe fehér háttéren halvány). Üresjáratban
nincs többletterhelés. Nincs kipróbálva: valódi GPU, valódi programok, videó a tálca mögött, a telepített munkamenet.
Telepítéshez: `sudo session/install-glass.sh`, utána újra bejelentkezés (a régi pluginnal minden a régi módon megy).
Következő lépés: a „Rendezett terv” B. részéből a rendszerhangok (a készletet a felhasználó választja, a bekötés
*Sonnet*).

Előtte:
Javítva a friss fiók kék címsora. Ok: a `session/defaults/kdeglobals` csak a `ColorScheme=BreezeLight` nevet adta,
színeket nem, és a `plasma-apply-colorscheme` a „már beállított” sémát nem írja ki. A KWin (`decorationpalette.cpp`)
`[Colors:Header]` híján a `[WM]` csoportot nézi, ami nálunk megvan (az `activeFont` miatt), de `activeBackground`
nélkül, ilyenkor a kiemelés színét (kék) veszi. Most a BreezeLight `[Colors:Header]` csoportjai az alapértékek között
vannak (nem zárolva). Reprodukálva és ellenőrizve beágyazott KWinben, üres beállításmappával: előtte kék címsor;
utána friss világos, sötét és újra világos módban jó (saját keretes Qt-ablak és Dolphin), a friss és a visszaváltott
világos egyforma. A `rim.sh` kerülőútja kikerült. Korlát: ha valaki a Plasmában `[Colors:Header]` nélküli sémát
választ (Kvantum-sémák, BreezeClassic), az Aevumban világos lehet a címsor, amíg nem vált módot. Nincs kipróbálva:
valódi új fiók, a telepített munkamenet. Telepítéshez: `sudo session/install-dev.sh`, utána újra bejelentkezés.
Következő lépés: a „Rendezett terv” B. része (a tálca olvashatósága zsúfolt háttéren).

Előtte:
Kész a címsor és az Alt+Tab kártyájának pereme (a „Rendezett terv” A. pontjából). A
`Theme.rim` már nem létezett: a panelek peremét a glass plugin shadere rajzolja, ez lett a minta. A címsor
(`theme/decoration`) ugyanazokkal a képletekkel rajzolja a 3 px-es ajkat és a sarokfényt, körben a panelek 1 px-es
élével; a Plasma-téma (3-as verzió) az élt és az ajkat, a váltó (`cornerlight.frag`) a sarokfényt adja. A Glass outline
szintjét a címsor élőben, a kártya nyitáskor követi. Mérve beágyazott KWinben, a lebegő tálca mellett
(`tests/layout/rim.sh`; a felső szél 1., 2., 3. képpontja mennyivel világosabb a felületnél, 0–255): sötét, Off: tálca
+63/+31/+4, címsor előtte 0/0/0 (csak kívül volt vonal), utána +56/+30/+4, kártya előtte +27/0/0, utána +58/+25/+4;
Normal, a bal felső sarok közelében: tálca +154/+60/+4, címsor +175/+55/+4, kártya +148/+29/+4. Világos módban a
címsor (224) és a kártya (220) majdnem fehér, ott a fény 255-nél telítődik: a perem fehér, de kevésbé látszik, mint a
tálcán. Eltérés: a fény csak a címsoron van, az ablak tartalma mellett csak a halvány él (a tartalomra az ablakkeret nem
rajzolhat). Jó 1,5-ös méretezésnél, üveg címsorral, keskeny ablakkal; teljes méretben nincs perem; a
`switcher-proba.sh` hibátlan. Nincs kipróbálva: valódi GPU, valódi programok, a telepített munkamenet. Telepítéshez:
`sudo session/install-decoration.sh`, utána újra bejelentkezés. Következő lépés: a „Rendezett terv” A. új pontja
(kék címsor friss felhasználónál), aztán a B. része (a tálca olvashatósága zsúfolt háttéren).

Előtte:
Kész a Desktop & Layout egyszerűsítése (a lenti felmérés 1–6. pontja). A `design/layout.html` panelje és a
Gépház lapja az új szerkezetű: elrendezések, App bar, a választott sáv fő beállításai, Top bar, összecsukott
„More options”, rögzített appok; az ablakgombok oldala a Megjelenés oldalra költözött. A `shell.json` kulcsai és a
viselkedés változatlan. Javítva egy régi keresőhiba is: a „Keyboard layouts” találat az Asztal lapra vitt
(ütköző `layouts` azonosító, most `keyboardLayouts`). Kipróbálva beágyazott KWinben magyarul, sötét és világos
módban, képernyőképekkel; a lenyitó és egy keresési találat valódi egérkattintással is. Nincs kipróbálva: valódi
gép, a telepített munkamenet, billentyűzettel kezelés a „More options” fejlécén. Telepítéshez (a magyar
szövegek): `sudo session/install-dev.sh`, utána a Gépház újranyitása. Következő lépés: a „Rendezett terv” A.
pontjából a címsor pereme.

Előtte:
Javítva két képernyőkép-hiba. (1) A tálca (és a dokk) „Screenshot” gombja a Spectacle-t nyitotta: a
`shell.json` rögzített appjai között maradt `org.kde.spectacle`, és a `Config.dolphinToFiles` csak a Dolphint és
a Konsole-t cserélte. Most van felhasználói app (`session/org.aevum.screenshot-tool.desktop`, „Screenshot”,
`qs ipc … call screenshot pick`: 300 ms múlva a választó), a rögzített Spectacle erre cserélődik (csak ha telepítve
van), az indítópultban és a keresőben ez látszik (a kereső „Take a screenshot” parancsa ilyenkor nem duplázza).
A maradék utak (portál, D-Bus, közvetlen hívás) a KDE-leltár 10. pontjában. (2) A választó alsó sávja nem volt
üveg: a kimerevített kép ugyanabban az ablakban volt, a KWin a sáv mögött az ablak alatti élő asztalt mosta el,
amit a kép átlátszatlanul letakart. Most a sáv külön rétegablak a kép fölött (ugyanaz az anyag, mint a tálcán,
a tálca és a dokk fölött), a billentyűzet ennél van (a KWin a billentyűzetes ablakot emeli a rétegén belül
felülre). Mérve beágyazott KWinben, sötét és világos módban, három képen (sötét, csíkos, világos ablak): a
feliratok legalább 6,09:1 (előtte a csíkos képen a minta élesen átlátszott), a kijelölt gomb fehér szövege 4,50
(a kitöltés `Accent.ink`, az alap kéken előtte 4,10). Döntés: a rendszerhangokhoz kész, szabad licencű készlet
(„Rendezett terv” B). Telepítéshez: `sudo session/install-dev.sh`, utána újra bejelentkezés. Nincs kipróbálva:
valódi gép, a telepített munkamenet, két kijelző. Következő lépés: a Desktop & Layout átrendezése (jóváhagyás után).

Előtte:
A Gépház rendbetétele („Rendezett terv” A.) négy részből kész: (1) a főoldali „128 cores” oka az `nproc --all` volt
(a kernel lehetséges CPU-i, 0-127; online 4): `getconf _NPROCESSORS_ONLN`; (2) a „Suggested settings” helyén
„Quick settings” (Dark Mode, Night Light ha elérhető, Do Not Disturb); (3) a zenevezérlő beállításai a Personalization
alatti új „Music player” oldalra költöztek (`MusicPage.qml`, ugyanazok a `shell.json` kulcsok; főoldal, kereső,
magyar fordítás frissítve); (4) a Desktop & Layout felmérése a TODO „Desktop & Layout egyszerűsítése” részében
(a lap még változatlan). Kipróbálva beágyazott KWinben képernyőképekkel, sötét és világos módban: főoldal, Music
player, Desktop & Layout, keresés (angolul és magyarul). Nincs kipróbálva: valódi gép, a telepített munkamenet
(a magyar szövegekhez `po/build.sh` vagy `sudo session/install-dev.sh` kell), Night Light csempe bekapcsolva.
Következő lépés: a Desktop & Layout átrendezése a felmérés javaslata szerint (jóváhagyás után), aztán a „Rendezett
terv” A. pontjának többi eleme (címsor pereme).

Előtte:
Javítva az Alt+Tab animációja (a „Rendezett terv” A. pontjából): nyitáskor egy egész képernyős, világos szegélyű
téglalap nőtt ki a közepéről, zárásnál visszafelé. Mérve (`session/switcher-proba.sh`): a váltó teljes képernyős
sötétítő ablakát (közönséges ablak a KWin szemében) a beépített `scale` effekt 0,8-ról nagyította, az erőltetett
elmosás üvegpereme volt a szegély; a kártyát a `fadingpopups` halványította. Most mindkettőt az `aevumpopups`
animálja a címük alapján (kártya: áttűnés és 6 px csúszás; sötétítés: csak áttűnés, elmosás nélkül). Előtte a
mérőpontok közti eltérés 0,75, utána 0,011 sötét és világos módban, beépített animáció nem fut; az `anim-proba.sh`
sem jelez ugrást. Az élő előnézet működik (a próbaablakok tartalma látszik a kártyán), a videón látott fekete
előnézet valószínűleg fekete tartalmú ablak volt. Nincs kipróbálva: valódi GPU, a telepített munkamenet, fizikai
billentyűzet. Telepítéshez: `sudo session/install-dev.sh`, utána újra bejelentkezés (a KWin a belépéskor tölti be az
effektet). Következő lépés: a „Rendezett terv” A. pontjának többi eleme.

Előtte:
A zenelejátszó kártyák (3. rész) készen vannak, a legutóbbi commit 336dfdc (Cover color, a fekete-fehér borítóhoz
semleges alap, a lassú http-borító kipróbálva). Nincs kipróbálva: valódi GPU, valódi lejátszók valódi borítókkal,
két kijelző, a telepített munkamenet. Döntés: a Lyrics (dalszöveg) nem lesz a tervben. Következő lépés: a rendbetétel,
lásd lent a „Rendezett terv” A pontját (a modellajánlás elemenként: Opus vagy Sonnet).

Előtte:
Zenelejátszó és ikonok (három rész), kész; utána javítva: a szürke (fekete-fehér) borítónál a „Cover color” mód is
semleges, szín nélküli alapot ad az átlátszó üveg helyett (`MediaPanel.tintNow`), ugyanazzal a takarással: kártya
legalább 6,48:1, asztali lejátszó legalább 6,41:1 a félig ég, félig szikla háttéren is, a 180 kártyamérés legrosszabbja
(színezett) 5,17:1, a lassú http-borító kipróbálva (`tests/media/slow-image.py`). 1. Egy ikonkészlet: a shell minden saját jele Lucide (`theme/lucide`,
`shell/Icons.qml`, `Theme.iconStroke`). 2. A zenekapszula margói (`MediaMini` `band`), képernyőképen mérve.
3. Lejátszókártyák (`MediaPanel.qml` közös: row / wide / tall; `MediaSeek`, `MediaTransport`) és a kártya színe a
borítóból (`CoverColors` + `aevum-accent --cover`; Gépház „Card color”: Glass / Cover color). A hiba, hogy csak az
élénk borító színezett: a kérés a borító cseréjekor még a helyettesítő csempét másolta (a segéd szürkét látott, és ez
megmaradt), a lenyíló pedig zárva nem kért. Most csak a kirajzolt borítót kéri (`MediaArt.shown`, `changes`), a
segéd tiszta árnyalat híján az átlagszínt adja, csak a valóban szürke borító marad üveg. A kártya a referencia
tömör változata szerint: felül a borító színe, lefelé az üveg alaptónusába (86% / 95% fedés, a segéd e fedés mellett
a legrosszabb háttérrel számol). Mérve (két háttér, két mód, öt borító, három forma, a lenyíló a felső sávról, a
tálcáról és a dokkról, a szöveg nélküli képhez viszonyítva): minden kártya legalább 5,17:1; a fekete-fehér borító
semleges alappal legalább 6,41:1 (korábban üvegen 1,96–4,30). Részletek: CLAUDE.md
„Zenevezérlő”. Nincs kipróbálva: valódi GPU, Spotify és más valódi lejátszó valódi borítókkal, két kijelző, a
telepített munkamenet (a telepített `aevum-accent` még régi, `sudo session/install-dev.sh` kell). Következő lépés: a
felhasználó szeme szerint a színek (sötét üvegen mély, világoson pasztell) valódi borítókkal; utána az Alt+Tab és a
címsor pereme az új üveghez.

Előtte:
Az üveganyag újrahangolva a referencia szerint: a glass plugin shaderében a jaxparrow07/
liquidglass-kde-widgets `liquidglass.frag` függvényei szó szerint (`sceneSDFAndNormal`, `cornerSpec`,
`edgeSpec`, Snell-kupolás törés, színszórás; GPL-3, forrás a fejlécben), a panelek alakja uniformként
(squircle, `roundness` 6). Értékek: lencsesáv 30 px (legfeljebb a rövidebb oldal 34%-a),
`refractScale` 80, IOR 1,5, chroma .35, `specStrength` 1, `edgeSpec` .25, lecsengés .55; tónus sötét
üvegen (16,20,30) .10 → (8,11,18) .30, világoson fehér .14 → .24; árnyék 12 px le, 26 px, .34; halvány
1 px él Off mellett is. Új: a shell paneljei a mögöttük lévő kép átlagából sötét vagy világos üveget
kapnak (hiszterézissel, 300 ms-os áttűnéssel), a szöveg a panel palettájából követi (`GlassTone.qml`,
`Glass.qml`, `SchemePalette.qml`, a panelek `palette.*` színei; CLAUDE.md „Üveg anyaga”). Az „Adapt to
the background” ezt is kapcsolja (a leírása magyarul is frissítve). Kipróbálva beágyazott virtuális
KWinben, szoftveres GL-lel, négy generált háttéren (sötét, tarka, világos, hegyek-felhők) sötét és
világos módban: indítópult, vezérlőközpont, naptár, sáv, dokk, lebegő tálca, Gépház, Fájlok, Terminál,
a három beállítás minden szintje élőben. Kontraszt: 88 mérésből 86 legalább 4,5:1; nem tartható az
indítópult alján a félig ég, félig szikla háttéren (3,8–4,0), mert a többlet tónus legfeljebb az
alaptónusnyi. Nincs kipróbálva: valódi GPU (a visszaolvasás költsége), valódi fényképek, a telepített
munkamenet, két kijelző, a dokk nagyítása közbeni váltás. Az appablakok a rendszer módját követik;
világos módban sötét háttér fölött a Terminál (vegyes stílus) alja szürkés marad. Következő lépés:
`sudo session/install-glass.sh`, a felhasználó szeme szerint a világos üveg tónusa és a hiszterézis
határai (.15/.26); utána az Alt+Tab és a címsor pereme.

Előtte:
Az üveg végleges anyaga: folyékony üveg (iOS 26 mappa-üveg, a liquidglass-kde-widgets módszere) a
glass plugin hatodik javításában (`session/glass/liquid-material.patch`): lencsesáv a szélen,
szuperellipszis körvonal, sarokfény a régi egyenletes perem helyett, alul sötétebb tónus; a shell
paneljei, a sáv, a dokk és a saját appok ablakai kapják. Az alkalmazkodó tónus már csak sötétít
(világos módban sötét háttér fölött világosít), semleges színnel; a QML-perem (`Theme.rim`,
`inner`) megszűnt, a szintek egy anyag takarásai. Gépház: Glass outline = sarokfény, Refraction =
lencsesáv, Glass style = elmosás és tónus, élőben (`glass.conf`). Szövegárnyék sötét módban a
szöveges felugrókon (egylépéses shader; a sávon mérve drága volt, ott nincs). Részletek, mért
kontrasztok és rajzolási idők: CLAUDE.md „Glass effekt”, „Üveg anyaga”, „Egy anyag, szintekkel”.
Kipróbálva beágyazott virtuális KWinben szoftveres GL-lel, sötét, színes és világos generált
háttéren, sötét és világos módban (indítópult, vezérlőközpont, naptár, sáv, dokk, Gépház, Fájlok,
Terminál képei). Nincs kipróbálva: valódi GPU és valódi háttérképek, a tálca-elrendezés képe, a
telepített munkamenet. Gyenge pont: sötét módban színes háttér előtt a vezérlőközpont fehér csempéin
a kontraszt 4,76 (a 4,8-as célnál kicsit kevesebb), világos módban sötét háttér fölött a panelek
szürkésebbek. Következő lépés: a felhasználó szeme szerinti finomítás valódi gépen; az Alt+Tab
(Plasma-téma) és a címsor pereme az új anyaghoz.

Előtte:
Javítva: világos módban a „Glass outline: Off” nem tüntette el a vonalat a panelek szélén (különösen a
dokkon és a tálcán). Ok: a `Theme.rimLight` (a világos mód fehér, .7-es belső vonala) nem szorzódott
az `outlineScale`-lel, így Off-nál is megmaradt; a kékesszürke `Theme.rim` helyesen eltűnt, és se a
plugin, se a KWin árnyéka/kerete, se külön `border` nem volt az ok (a sötét mód Off-ja tiszta volt). Most
a `rimLight` is skálázódik (Subtle .35, Normal és Strong .7), Off-nál a réteg ki van kapcsolva; a puha
belső fény (`Theme.inner`) külön réteg, marad. Beágyazott KWinben világos módban Off és Normal: dokk,
tálca, lebegő tálca, vezérlőközpont képernyőképpel (a sáv a vezérlőközpont képén látszik); sötét Off is.
Nincs kipróbálva: Subtle/Strong képpel, a lenyíló lejátszó és a többi felugró külön képen, valódi gép.
A panelen belüli elemek (dokk-csempe, aktív tálcagomb, `MediaMini` doboz) `Theme.line` szegélye nem a
panel széle, nem érintettem.

Előtte:
Legutóbb a szöveges panelek (menük, indítópult, vezérlőközpont, naptár, lenyíló lejátszó, párbeszédek)
alkalmazkodó tónusa: a glass ötödik saját javítása (`session/glass/adaptive-tint.patch`) a `utility`
rétegablakok tónusát maga rajzolja, a mögöttük lévő elmosott kép átlaga (1×1-es textúra) és a pont
mögötti szín szerint, úgy, hogy a fő szöveg kontrasztja legalább 4,5:1 maradjon (sötétben 5,8 / 6,4,
világosban 4,8 / 5,5 a cél; a számítás a `blur.cpp`-ben). A Glass style adja a legkisebb tónust
(.2 / .3 / .42). A shell ilyenkor nem rajzol tónust ezeken (`Theme.panelGlass`), az alapszínük
semlegesebb (24,27,35 a kékes 30,36,62 helyett, a nem alkalmazkodó `popupGlass`-nál is), a telítés
rajtuk legfeljebb 1,2. Kapcsoló: Gépház, Appearance, „Adapt to the background” (`glass.conf`
`adaptive=`), a keresőben is, magyarul is; csak akkor látszik, ha a plugin tudja (a glass
`supportInformation`-jében `aevumPanelTint`). A sáv, a dokk és a tálca nem változott. Mérés beágyazott
KWinben (sötét háttér, csíkos háttér, maximalizált fehér ablak; sötét és világos mód; vezérlőközpont,
naptár, indítópult, rendszermenü; a fő szöveg körüli háttér a képernyőképből; a Gépház kapcsolója
libei-kattintással, élőben): a legrosszabb fő szöveg
4,66:1 (régi: sötét módban fehér ablak fölött 3,39), sötét háttér fölött 11–16:1; a kiemelőszínű
kitöltés (3,74:1, alap kék) és a másodlagos szürke szöveg nem része a mérésnek. Rajzolás (VM,
szoftveres GL, `glFinish` között): szöveges panel átlag 1,22 ms (eddig 1,17), medián 0,77 (0,70).
Nincs kipróbálva: valódi GPU, valódi háttérkép, a telepített plugin (`sudo session/install-glass.sh`
kell; addig a futó shell a régi sűrű tónust rajzolja, csak semlegesebb alapszínnel), a lenyíló
lejátszó, a kereső, a tálcamenü, a párbeszédek és a Regular/Thick stílus, a nyitás-zárás
áttűnése képkockánként. Következő lépés: telepítés, és a felhasználó szeme szerint hangolni a
legkisebb tónust és a célokat.

Előtte:
Legutóbb az üveg törése és sűrűsége állítható a Gépházból (Appearance, a „Glass outline” alatt), élőben:
„Glass style” (Clear / Regular / Thick: tónus és elmosás együtt, a Clear a korábbi) és „Refraction”
(Off / Subtle / Normal / Strong, a Normal a korábbi 38 / .32 / .12). Csak futó glass mellett látszanak,
a keresőben is megvannak, a magyar fordítás kész. Az értékek a saját `~/.config/aevum/glass.conf`-ban
(nem a zárolt, Plasmával közös `kwinrc`-ben); a glass negyedik javítása (`session/glass/aevum-levels.patch`)
olvassa, `QFileSystemWatcher`-rel figyeli, és a `kwinrc` értékeit szorozza. Off-nál a törés nem fut
(nincs térkép, a shader kihagyja); a rétegablakok Off-nál sem kapnak keret szerinti törést. A régi
`shell.json` `tint` kulcs megszűnt (nem volt hozzá felület). Beágyazott KWinben csíkos háttéren mind
a 4 × 3 állapot sötét és világos módban képekkel, valódi kattintással a Gépházban, Alt+Tab, teljes
képernyős és maximalizált ablak mellett kipróbálva. Mérés (VM, szoftveres GL, a vezérlőközpont
nyitása-zárása közben, `glFinish` között): a shell rétegablakai átlagosan 0,32 ms (Off) és 0,41 ms
(Strong), medián mindkettő 0,09 ms; a Gépház ablaka 0,75 és 0,79 ms. Nincs kipróbálva: valódi GPU-n,
valódi háttéren, magyar nyelvű keresés, a telepített plugin (`sudo session/install-glass.sh` kell,
enélkül a „Refraction” és a stílus elmosása nem hat, csak a tónus). Következő lépés: telepítés, és a
felhasználó szeme szerint hangolni a Subtle/Strong szorzókat és a Regular/Thick tónusát.

Előtte:
Legutóbb az üveg pereme: a `Theme.rim` szétbontva. Sötétben változatlan (fehér .2), világosban halvány
kékesszürke körvonal (rgba(30,45,90,.14)), mellette belül fehér fény (`Theme.rimLight`, `Glass.qml`).
Új beállítás: Gépház, Appearance, „Glass outline” (Off / Subtle / Normal / Strong, alap Normal;
`shell.json` `glassOutline`, `Theme.outlineScale` 0 / .5 / 1 / 1.7), élőben követi minden panel; a
keresőben is megvan, a magyar fordítás kész. Beágyazott KWinben (`tests/layout`) sötét és világos
módban, mind a négy értékkel sávon, dokkon, lebegő tálcán és vezérlőközponton kipróbálva. Nincs
kipróbálva: a többi felugró egyenként, valódi gépen és háttéren a látvány (a világos perem kék
háttéren kevés kontraszt), a „Strong” értéke a felhasználó szemének való. Következő lépés: a
felhasználó nézze meg valódi háttéren, és ha kell, hangolja az értékeket.

Előtte:
Legutóbb a liquid glass törése a shell paneljein: a glass plugin harmadik saját javítása
(`session/glass/region-refraction.patch`) a rétegablakoknál (sáv, kapszulák, dokk, tálca, felugrók,
lenyíló lejátszó, értesítések) a törést az elmosott régió széléhez számolja, panelenként, a
`design/glass.html` eltolástérképe szerint (törés 38, mélység .32, színszórás .12; a régióból pontos
távolságmező, a nagy kerek sarkokban is). A saját appok ablakának törése és a belső ablakok (Alt+Tab)
útja változatlan; a kijelző széléig érő oldal (teljes széles tálca, vékony sáv) nem tör. A perem
erősebb (`Theme.rim`: világosban .27, sötétben .2). Beágyazott KWinben csíkos és rácsos háttéren,
sötét és világos módban, előtte/utána képekkel kipróbálva (sáv, kapszulák, dokk, lebegő és teljes
tálca, vezérlőközpont, lenyíló lejátszó, Gépház-ablak, maximalizált ablak melletti vékony sáv);
a térképfüggvény ASan/UBSan alatt véletlen alakzatokkal is. Mérés (VM, szoftveres GL): a panel
rajzolása törés nélkül és töréssel egyformán kb. 0,5 ms; a térkép csak a régió változásakor készül
(1–5 ms, a dokk nagyításakor képkockánként kb. 1 ms). Nincs kipróbálva: valódi GPU-n és
4K/tört méretezésnél a sebesség és a kinézet, az Alt+Tab és a teljes képernyős ablak (a kódút nem
változott), valódi háttérképpel. A tiszta sáv olvashatósága a csíkos stresszháttéren gyenge pontokon
(sötétben fehér csík fölött 1,8:1, világosban kék fölött 2,7:1; átlagosan 4,4 és 5,2:1): ehhez nem
nyúltam, javaslat lent („Tervezett”). Következő lépés: `sudo session/install-glass.sh` (a plugin és a
`kwinrc` csak ezzel kerül a helyére), újra bejelentkezés, a felhasználó megnézi valódi háttéren.

Előtte:
Legutóbb az üveg anyagának újragondolása (`design/glass.html`, jóváhagyott értékek): a sötét
üveg „Aero”-hatása eltűnt (nincs felülről derengés, a perem egyenletes, nagyon halvány 1 px), új a
belső fény és árnyék a perem mentén és a háttérkép színével színezett kettős árnyék; világosban
ugyanígy. Két sűrűség: a sáv, a dokk és a kapszulák tiszták (tónus .16, kisebb elmosás:
`DockBlurStrength` 3), a szöveges panelek sűrűk (`BlurStrength` 5; a tónus sötétben .62, mert a terv
.36-a fehér ablak fölött olvashatatlan lenne). A glass törése bekapcsolva (Snell, 10 px), de csak a
saját appok ablakán látszik: a plugin a törést az ablak keretéhez számolja, a shell paneljei pedig
nagyobb rétegablakban ülnek (lásd lent, „Tervezett”). A próbapad most a repó glass-beállítását
olvassa (a telepített zárolta az értékeket), és tud háttérképet és színsémát váltani. Beágyazott
KWinben csíkos háttéren, sötét és világos módban, előtte/utána képekkel kipróbálva; valódi gépen és
valódi háttérképpel nem. Következő lépés: `sudo session/install-glass.sh` (a `kwinrc` csak ezzel kerül
a helyére), újra bejelentkezés, a felhasználó megnézi; utána dönteni a glass bővítéséről.

Előtte:
Legutóbb négy csiszolás az elrendezés-csomaghoz: (1) a kész elrendezések elsőre teljesen beállnak (a
`Config.setLayout()` egyetlen írással ment, a `shell.json` írása szinkron, így a figyelő nem tölt vissza
félkész fájlt; bizonyítva a `tests/layout`-tal: javítás előtt az első hívás után a `taskbarCenter` a
régi maradt); (2) az `Icon.qml` éles: páros alapméret (18), a vonal egész eszközpixel, a kép a
pixelrácsra igazítva (tört méretezésnél is a `Screen.devicePixelRatio` szerint, de valódi tört
méretezéssel nem próbáltam); (3) a zenevezérlő gombjai a borítóval és a szöveggel egy vonalban (kapszula,
tálca, dokk); (4) a Gépház oldalsávjának csempéiben az ikon középen és éles (az `IconChip` páros méretet
használ). Következő lépés: a felhasználó kipróbálja valódi egérrel és kijelzőn.

Előtte:
Legutóbb az elrendezés-csomag (`design/layout.html`, jóváhagyva 2026-12-17) megvalósítása, öt
szakaszban, mind kész: 1. beállítások (`shell.json` új kulcsai, `Layout.qml`) és a Gépház
„Asztal és elrendezés” oldala kész elrendezésekkel; 2. dokk balra, alul, jobbra, az indítópult gombja
elöl/a végén/sehol, futó appok jelölése; 3. tálca a dokk helyett, mind a négy oldalon, teljes szélesen
vagy lebegve, névvel, középre igazítva, állítható vastagsággal; 4. a felső sáv kikapcsolható, a gombjai
a tálcára vagy egy sarokkapszulába kerülnek, a felugrók a gombjuk mellett nyílnak; 5. zenevezérlő a
felső sávban, a tálcán, a dokkon vagy az asztalon (húzható lejátszó), méret és tartalom kapcsolókkal,
a lenyíló kompakt (alap), álló, nagy vagy nincs, tekerősáv és borítószín kapcsolható. Az
alapelrendezés a régi, a meglévő beállítások megmaradnak. Beágyazott virtuális KWinben
(`tests/layout/run.sh`), libei-egérrel és hamis lejátszóval kipróbálva; valódi programokkal, valódi
egérrel és két kijelzőn nem. Következő lépés: a felhasználó kipróbálja (a shell a repóból fut, telepítés
nem kell), és élesben eldől, melyik legyen az alapelrendezés.

Előtte:
Legutóbb az akcentszín a háttérképből: alapból a háttér színéből jön (kis Rust-segéd, `tools/accent`,
`aevum-accent`, OKLab-alapú árnyalat-számlálás, függőség nélkül), és úgy van beállítva, hogy a fehér
szöveg rajta legalább 4,5:1 kontrasztú legyen; szürke háttérnél az alap kék. A Gépház Megjelenés
oldalán választható: Automatikus (alap), a terv öt színe, a háttér további színei, egyéni szín.
Háttérváltáskor a szín 700 ms alatt áttűnik. Új a `Theme.accentSoft` (kijelölés) és a
`Theme.accentInk` (akcent szövegként, sötét módban is olvasható). Beágyazott KWinben, generált
(sötét, világos, élénk, szürke, egyszínű) és beépített hátterekkel, valódi kattintással kipróbálva;
a zárképernyő, az Alt+Tab és valódi fényképek nem. Következő lépés: `sudo session/install-dev.sh`
(enélkül a segéd nincs fent, és a szín az alap kék marad), a felhasználó kipróbálja.

Előtte:
Legutóbb a zenevezérlő (MPRIS): ha egy program zenét vagy videót játszik, a felső sáv közepén kis
kapszula jelenik meg (borító, cím – előadó, előző/lejátszás-szünet/következő), kattintásra lenyíló
üvegkártya nagy borítóval, tekerhető csúszkával és idővel. A kártya és a mini nézet önálló
(`shell/MediaCard.qml`, `MediaMini.qml`, `MediaArt.qml`, `MediaButton.qml`), a sáv csak elhelyezi és
átadja a lejátszót, így a sáv átterveznél könnyen átvihető. Az aktív lejátszó a `Players.active`.
Beágyazott KWinben saját hamis lejátszóval (`tests/media`) és valódi egérkattintással kipróbálva;
valódi Firefoxszal, Chromiummal és Spotifyjal nem. Következő lépés: a felhasználó kipróbálja
(`sudo session/install-dev.sh` nem kell, a shell a repóból fut).

Előtte:
Legutóbb a betöltőképernyő (belépés után) csiszolása: mindig sötétből indul (világos módban is), a
háttér sötétből úszik be, kilépéskor előbb a logó, aztán a háttér megy el egyben, a shell kész
háttere fölött (nincs világos köd; a shell csak a kép beúszása után jelzi a készt, `Backdrop.settled`).
A logó lágyan beúszik, „lélegzik” (méret és fény), `Theme.ease`-zel tűnik el. A fekete rés ellen az
`aevum-session` a KWin Wayland-socketjének megjelenésekor azonnal indítja a betöltőt (nem várja meg
az `--inner` hívást). Időmérés: `touch $XDG_RUNTIME_DIR/aevum-boot-trace`, belépés után
`$XDG_RUNTIME_DIR/aevum-boot.log` (script-start, before-kwin, splash-early-launch, inner-start,
splash-first-frame…). Beágyazott KWinben (`session/splash-proba.sh`) kipróbálva; valódi belépéssel
nem, ezért az 1,3 s tényleges megoszlása és a nyereség még mérendő. Az átlagszínes kezdés nincs
(fix sötét kezdés). Következő lépés: `sudo session/install-dev.sh`, trace-fájllal belépés, a
naplót megnézni.

Előtte:
Legutóbb a háttérkép-rendszer: a Gépház Háttérkép oldala több saját képpel és mappával, nagy
előnézettel és két új beépített háttérrel; a zárképernyőn már nem villan fel előbb az alap háttér;
a bejelentkező a választott hátteret mutatja (a shell egy szűk segéddel másolja a
`/var/lib/aevum/login/`-ba, a home zárva marad); belépés után betöltőképernyő a fekete kép helyett.
Az akcentszín háttérből való kivonásának helye kész (`WallpaperPipeline.accentFrom`), maga a
kivonás nincs. Beágyazott KWinben, `kscreenlocker_greet --testing`-gel és SDDM `--preview`-val
kipróbálva; telepítve és valódi belépéssel még nem. Következő lépés: `sudo session/install-dev.sh`,
`install-lock.sh`, `install-login.sh`, újra bejelentkezés, a felhasználó kipróbálja. Később: a zár-
és a bejelentkező képernyő szerkesztője (óra helye, forma) látványterv alapján, külön lépésben.

Előtte a KDE-leltár 8. pontja: más programok (KIO: Dolphin, Kate, Ark…) másolás-, áthelyezés- és
törlésjelzője az Aevumban a KDE külön ablaka helyett a shell értesítése (`tools/jobs`, `aevum-jobs`,
`session/aevum-jobs.service`): haladás, Szünet/Folytatás, Megszakítás, a végén „(kész)” vagy
„(nem sikerült)”. Beágyazott KWinben valódi KIO-másolással és libei-kattintással kipróbálva;
telepítve, Dolphinnal és a Plasmában még nem. Következő lépés: `sudo session/install-dev.sh`,
újra bejelentkezés, a felhasználó kipróbálja; utána választás a KDE-leltárból.

Előtte a Terminálban: javítva a nyilak, Home, End (hiányzott a billentyűtábla), alapból zsh a mi
beállításainkkal (javaslat, színezés, Tab, egyszerű prompt), és „egy üveg” kinézet. A zsh csomagok
telepítéséhez `sudo session/install-dev.sh` kell. Következő lépés: a felhasználó kipróbálja.

A Terminál (KDE-leltár 11.) kész: saját ablak a QMLTermWidget-re építve, fülek, Windows Terminal-billentyűk,
kérdés bezárás és többsoros beillesztés előtt, „Megnyitás terminálban” a Fájlokban, és az Aevumban
kiváltja a Konsole-t. Beágyazott KWinben kipróbálva; telepítve és valódi egérrel még nem (CLAUDE.md,
„Valódi gépen még kipróbálandó”). Következő lépés: a felhasználó választ a KDE-leltárból.

1. **Saját fájlkezelő** (9. pont): az első (böngészés), a második (műveletek) és a harmadik
   szakasz (húzás, kijelölő keret, ZIP, a bezárt ablak után is futó munka értesítésként) kész.
   Beágyazott KWinben kipróbálva (a harmadik valódi egér- és billentyűeseménnyel); valódi gépen,
   USB-kulccsal és más programokkal nem. Hálózati helyek, telefonok és a részletek panel kész, és
   az Aevumban a Fájlok kiváltotta a Dolphint. A titkosított meghajtó (LUKS, BitLocker, saját
   jelszókérővel) kész, valódi kulccsal még nincs kipróbálva. A fülek, a gyorsnézet, a
   gyorsbillentyűk listája és a bélyegképek (freedesktop-tár, videó, PDF) is kész, beágyazott
   KWinben kipróbálva. A terv ezzel teljes; ami maradt, az a lenti „Fájlkezelő” listában van.

## Desktop & Layout egyszerűsítése
**Megvalósítva** a javaslat (1–6.) szerint; a felmérés az átrendezés *előtti* lapot írja le.

Felmérés (csak olvasás, a lap nem változott), a zenevezérlő kiköltöztetése után. A lap ma, fentről lefelé, 5 szakasz
és 22 kapcsoló. Az átlagfelhasználó szemével: ő azt akarja tudni, „hol legyen a programlistám, és legyen-e felső
sáv”; a dokk nagyítását vagy a tálca vastagságát ritkán állítja.

| Szakasz | Kapcsoló | Mitől függ / mikor értelmetlen |
|---|---|---|
| Ready-made layouts | négy kártya | Nincs függés. A kártya akkor „kiválasztott”, ha minden érintett kulcs egyezik (`Config.isLayout`), aki egy kapcsolót is átállít, egyik kártyát sem látja kijelölve. |
| App bar | Kind (Dock / Taskbar / None) | Ez dönti el, melyik következő szakasz látszik. |
| Dock (csak dokknál) | Launcher button | Mindig értelmes. Ha a felső sáv/kapszula nem kapja meg az indítópult gombját, ez az egyetlen gombja: „None” + dokk = nincs gomb, csak Meta. |
| | Dock position | Mindig. |
| | Dock size | Mindig. |
| | Magnification | Csak nagyobb ikonoknál látványos; „Always” elrejtésnél alig látszik. |
| | Hide the dock automatically | Mindig; a lap alján lévő megjegyzés a „Never”-től függ. |
| | Mark running apps | Mindig, de ritkán kell. |
| | Trash on the dock | Mindig, de ritkán kell. |
| Taskbar (csak tálcánál) | Taskbar position | Mindig. |
| | Windows (Icons only / Icons and names) | Oldalsó tálcán értelmetlen: szürkítve marad, a magyarázat a sor alatt. |
| | Icons (At the start / In the middle) | Oldalsó tálcán „középen” függőlegesen középre tesz, a név mégsem mondja meg. |
| | Shape (Full width / Floating) | Mindig. |
| | Thickness | Mindig; oldalt legalább 48 (a csúszka 40-től indul, tehát az alsó vége oldalt hatástalan). |
| Top bar | Show the top bar | Ez dönti el, hova kerülnek a sáv gombjai (tálca, sarokkapszula). |
| | Name of the active app | Csak felső sávval; különben szürkítve, de látszik. |
| | Tray icons | Felső sávval, tálcával és sarokkapszulával is hat, a neve nem mondja. |
| | Clock | Ugyanígy. |
| | Seconds on the clock | Csak ha az óra látszik (szürkítve). |
| Windows | Window button side | Csak saját ablakkerettel (`buttonsAvailable`), különben nem látszik. Nem „elrendezés”, hanem ablakstílus; Appearance-hez illene. |
| Pinned applications | lista | Dokknál és tálcánál is a rögzítettek; az „None” (nincs sáv) mellett is látszik, de akkor nincs hatása. |

Ami feleslegesen látszik:
- A „Windows” szakasz címe kétszer szerepel: a szakasz (ablakgombok oldala) és a tálca „Windows” sora (ikon vagy
  név is). A másodikat „Show names” vagy hasonló néven érthetőbb.
- „None” app bar mellett is látszik a Pinned applications (hatástalan); a Top bar szakasz pedig mindig mind az
  öt sorával.
- A szürkített sorok (Name of the active app, Seconds on the clock, Windows oldalsó tálcán) helyet foglalnak és
  kérdéseket vetnek fel; jobb elrejteni őket, és a miértet egy mondatban a szakasz jegyzetébe írni.
- Az „Icons” és „Shape” soroknak a szakaszon belül nincs külön magyarázata.

Javaslat (szerkezet; csak az átlagfelhasználó szemével):
1. **Elöl az elrendezések**: a négy kész elrendezés (Ready-made layouts) és közvetlenül alatta az App bar „Kind”
   (Dock / Taskbar / None). Ez a lap lényege; a legtöbb ember itt be is fejezi.
2. **Alatta csak a választott dolog fő beállításai**, egy szakaszban, a választott névvel („Dock” vagy „Taskbar”):
   - dokk: Dock position, Dock size, Hide the dock automatically;
   - tálca: Taskbar position, Show names (csak alsó és felső tálcán látszik), Shape;
   - None: egy mondat, hogy az indítópult a Meta-ra nyílik, és Alt+Tab vált; nincs szakasz.
3. **Top bar** külön, rövid szakasz: „Show the top bar”, mellette „Show seconds” (csak ha az óra látszik). Az állapot
   következménye (hova kerülnek a gombjai) egy mondatban.
4. **„More options” összecsukható** a végén (alapból zárva), benne a ritkák: Launcher button, Magnification, Mark
   running apps, Trash on the dock, Icons (At the start / In the middle), Thickness, Name of the active app, Tray
   icons, Clock. Az összecsukott fejléc felirata mondja meg, mi van benne („Magnification, trash, clock…”).
5. **Pinned applications** marad külön szakasz a végén (csak ha van sáv), a Window button side pedig az
   Appearance oldalra költözik (ablakstílus mellé).
6. Keresés: az összes mostani cél (`targets`) megmarad; az összecsukott szakasz a keresőből nyíljon ki és
   villogjon (`page.show`), különben a találat egy zárt dobozba mutatna.

## Rendezett terv
A sorrend: A → F. Minden elemnél a javasolt modell: **Opus** (vizuális mérés, tervezés, nehéz hibakeresés) vagy
**Sonnet** (egyszerű kódolás). A lenti „Tervezett”, „Ötletek” és KDE-leltár elemei megmaradnak, ide csak hivatkozunk.

### A. Rendbetétel
- [x] Gépház főoldal: a „128 cores” hibás volt. Ok (mérve): `ComputerName.qml` `nproc --all`-t hívott, ami a
  kernel *lehetséges* CPU-it adja (`/sys/devices/system/cpu/possible` = 0-127), a VM-ben online 4 van
  (`nproc`, `lscpu`, `/proc/cpuinfo`, `present`, `online`). Most `getconf _NPROCESSORS_ONLN`. *Kész.*
- [x] Gépház főoldal: a „Suggested settings” helyén „Quick settings” (Dark Mode, Night Light csak ha elérhető, Do
  Not Disturb), a meglévő `Theme.toggleDark`, `NightLight`, `Config.dnd` logikával. *Kész.*
- [x] Music player külön Gépház-oldal (`MusicPage.qml`, a Desktop & Layout után): a zenevezérlő minden beállítása
  ide költözött, a `shell.json` kulcsai és a viselkedés változatlan; főoldali csempe, keresőindex, `SettingsApp.open("music")`. *Kész.*
- [x] Desktop & Layout egyszerűsítése (lásd „Desktop & Layout egyszerűsítése”): a négy kész elrendezés elöl,
  alatta csak a választott dolog (dokk vagy tálca) opciói, a ritkák az összecsukott „More options” mögött,
  az ablakgombok oldala a Megjelenés oldalon. *Kész.*
- [x] Alt+Tab hiba (kész, `session/switcher-proba.sh`): nyitáskor egy egész képernyős áttetsző téglalap nő ki a közepéről és sötétíti a hátteret,
  zárásnál visszafelé újra felvillan. Gyanú: a váltó teljes képernyős ablakának elmosása vagy üvege skálázódik a
  nyitó effekttel (lásd „Ismert buktatók”, a nagyított ablak mögötti blur). A kártyán az ablak előnézete fekete:
  ellenőrizni, hogy az élő előnézet működik-e. Vizuális mérés: `session/anim-proba.sh`. *Opus.*
- [x] Címsor pereme, Plasma-téma SVG (`theme/plasma/generate.py` `RIM`) és ablakkeret (`theme/decoration`)
  igazítása az új üvegperemhez (a régi fehér vonal); az Alt+Tab-bal együtt. *Kész* (`tests/layout/rim.sh`).

- [x] Friss felhasználónál kék volt a címsor: a BreezeLight fejlécszínei a `session/defaults/kdeglobals`-ban. *Kész.*

- [ ] Fejlesztés közben a gép ne aludjon el magától: virtuális gépen az alapérték legyen „soha”, vagy a hosszan futó munka
  tiltsa az alvást. Most 20 perc tétlenség után alszik el (`session/defaults/powerdevilrc`, `AutoSuspendAction`), és ez
  2026-12-23-án egy futó próbát megszakított. A `systemd-inhibit` a fejlesztői munkamenetből jelszót kért, ezért a
  virtuális gépes alapérték tűnik egyszerűbbnek. *Sonnet.*

### B. Shell csiszolás
- [x] Tálca olvashatósága zsúfolt háttéren: helyi szövegszín és udvar (`tests/layout/readability.sh`). *Kész.*
- [x] Rendszerhangok: `ocean` készlet (`shell/Sounds.qml`, `theme/sounds/`, kapcsoló a Sound oldalon). *Kész.*
- [x] Választható hangcsomag a Sound oldalon: telepített hangtémák, meghallgatás, saját csomag hozzáadása és törlése.
  *Kész.*
- [x] Saját háttérképek a rendszerhez: Üvegspirál (világos/sötét, az alap) és Üveggyűrűk. *Kész.*
- [x] Asztali ikonok: „Show desktop icons”, nagy/közepes/kis ikon, rácshoz igazítás, automatikus rendezés. *Kész.*
- [ ] Asztali ikonok, későbbre hagyva. *Sonnet.*
  - ikonok a második (és további) kijelzőn;
  - Kuka és meghajtó ikon az asztalon;
  - ZIP és kicsomagolási lehetőségek az asztali ikon menüjében (most csak a „Kicsomagolás ide” van az archívumon);
  - az asztali zenelejátszó eltakarhat ikonokat (az ikonok kerüljék ki, vagy a lejátszó őket);
  - ismert korlátok: a hosszú másolás kártyáját eltakarhatják az ablakok; a shell újraindulása megszakítja az
    asztalról indított másolást; ha több az ikon, mint a hely, az utolsók egymásra kerülnek; nyilakkal még nem
    lehet lépkedni az ikonok között.

### C. Új appok és szerkesztők
- [x] Zárkép- és bejelentkező-szerkesztő (`design/lockeditor.html`, C változat). A felhasználó kipróbálta. *Kész.*
- [ ] „Mivel nyissam meg?” ablak cseréje a KDE-programokban (KDE-leltár 7.). *Opus* (kutatás a portálról).
- [x] Szövegszerkesztő (KWrite kiváltása, KDE-leltár 12.; `design/editor.html`). *Kész.*
- [x] Terminál: keresés a kimenetben (KDE-leltár 11.). *Kész.*
- [x] Terminál: Starship-prompt a mi beállításunkkal. *Kész.*
- [x] Terminál: beállítások (betűméret, betűtípus, színek, előzmény; KDE-leltár 11.). *Kész.*
- [x] Terminál új megjelenése (`design/terminal.html`): lapok az oldalsávon, keresés, állapotsor, keskeny ablakban
  lapsor. *Kész.*
- [ ] Natív splash (alacsony prioritás, lásd „Ötletek”). *Opus* (Wayland/EGL).

### D. Megvalósítatlan, de eldöntött
- [ ] Áruház (`design/store.html`, A változat). Jóváhagyott terv: `session/aruhaz.md`.
  - [x] 1. Alapok: Flatpak, Flathub, ikon- és kurzortéma a homokozónak is. *Kész.*
  - [x] 2. `aevum-store` segéd: katalógus, keresés, telepítés. *Opus.*
  - [x] 3. Az ablak. *Sonnet.* A felhasználó kipróbálta.
  - [x] 4. Beépülés: értesítés, automatikus frissítés, Gépház, dokk, kereső. *Sonnet.*
  - [ ] 5. Rendszercsomagok (pacman). **Előfeltétele a Gépház rendszerfrissítő oldala** (lásd lent). *Opus.*
  - [x] 6. Végső próba. *Kész.*
- [ ] **Következik:** frissítés, Btrfs-mentés és visszaállítás, a `session/mentes.md` szakaszai szerint:
  - [x] 0. Új VM (a szkriptek készek; `session/uj-vm.md`). A felhasználó átállt. *Kész.*
  - [x] 1. Mentés (`session/install-backup.sh`). *Kész.*
  - [x] 2. Visszaállítás (`tools/restore`). A felhasználó kipróbálta. *Kész.*
  - [x] 3. Indulás mentésből (GRUB, `shell/BackupStart.qml`). A felhasználó próbája hátravan. *Kész.*
  - [ ] Valódi gépes próba a másik SSD-n, már ezzel a felosztással (részletek: „Az első nyilvános ISO”). *Felhasználó.*
  - [x] 4. Frissítő segéd (`tools/update`). A felhasználó kipróbálta. *Kész.*
  - [x] 5. Frissítés oldal (A változat). *Kész.*
  - [x] 6. Beépülés. *Kész*, a felhasználó próbája hátravan.
  - [x] 7. Saját csomagtároló, rögtön ezután. Az oldal csak ezzel együtt adható ki. Jóváhagyott terv:
    `session/csomagtarolo.md`, 7a–7e. *Opus*, a 7e *Sonnet.* A 7. szakasz kész.
- [ ] **A csomagtároló után: három saját app.** Mindegyikhez előbb látványterv. *Opus* (terv), utána *Sonnet.*
  - [ ] **Feladatkezelő:** futó programok, processzor, memória, lemez, hálózat; lefagyott program bezárása (KDE-leltár 16.).
  - [ ] **Számológép.**
  - [ ] **Képnézegető:** a Fájlok gyorsnézetére (`shell/files/QuickLook.qml`) épülhet; léptetés, forgatás, vágás.
- [ ] **Az első nyilvános ISO** (a hiányzó appok előtt). Sorrendben:
  - [ ] **A főkulcs tárolása:** két olcsó, külön pendrive csak a főkulcsnak, és átgondolni, hol legyenek és hol legyen a jelszó
    (két külön hely; mi történik, ha az egyik elveszik vagy elromlik). *Felhasználó.*
  - [ ] Valódi gépes teszt a másik SSD-n, a mentés 3. szakasza után, még az ISO előtt: `session/install-arch.sh` (ugyanaz a
    Btrfs-felosztás, mint a VM-ben), a kész csomagokból (`--packages`), lépések: `session/valodi-gep.md`; utána a
    „Valódi gépen még kipróbálandó” lista (`docs/valodi-gep-proba.md`) végigjárása. *Felhasználó, Sonnet segít a hibák javításában.*
  - [ ] **További nyelvek:** német, spanyol, francia, lengyel, brazil portugál, gépi fordítással (`po/README.md` „Új nyelv”).
    *Opus* (nyelvenként egy menet), a kód *Sonnet.*
    - Nyelvválasztó bővítése: `LocaleSettings.qml`, az első indítás varázsló (`Wizard.qml`, most csak angol és magyar között
      választ), `tools/system-locale` (rögzített lista), `session/aevum-setup` (a nyelvek legenerálása), helyesírás-ellenőrzés
      (`hunspell-*`, `shell/editor/editor.js`).
    - Ami nem a `po/`-ban van: a `.desktop`, a polkit- és a `metadata.json` fájlok nevei; a kereső és az Áruház kulcsszavai.
    - A többes számok ellenőrzése (a lengyelben három alak van), a dátum- és időformátumok nyelvenként.
    - **Hosszú feliratok:** minden oldal és felugró képernyőképen, nyelvenként, keskeny ablakban is (a német a leghosszabb).
    - **Weblate** a közösségi javításokhoz: a nyílt projekteknek ingyenes csomagra jelentkezni kell (`weblate.org/hosting`), a
      feltételeit akkor ellenőrizni. A jelentkezés a felhasználóé.
    - A README sorolja fel a nyelveket, és **jelezze, melyik fordítás gépi**; ha valaki végignézte, a jelölés lekerül.
  - [ ] Telepítő (saját, `docs/terv-telepito.md`; lásd „Tervezett”: automatikus belépés és KWallet). *Opus.*
  - [ ] **Illesztőprogramok maguktól, a telepítőben.** Minden hardvert ismerjen fel, és a hozzá való drivert vagy firmware-t
    telepítse (videókártya, hang, Wi-Fi, Bluetooth); a felhasználónak semmit ne kelljen keresgélnie. *Opus.*
    - Nvidia: az újabb kártyák `nvidia-open`-t kapjanak, a GTX 10-es és régebbiek a régi drivert a saját
      csomagtárolónkból (ezért a D. rész 7. pontja az előfeltétele).
    - Hibrid laptop (beépített és külön videókártya) is működjön.
    - Tervezéskor ellenőrizni: melyik kártyához melyik régi driverág való (nem egy van), és mi legyen azokkal, amelyekhez
      már egyik sem jó; a Wi-Fi firmware-e legyen rajta az ISO-n, mert nélküle letölteni sem lehet.
  - [ ] ISO (archiso). *Opus.*
  - [ ] Részletes, képes README az első ISO-val együtt (most csak rövid van). *Sonnet.*
- [ ] **Ami egy átlagember gépéről még hiányzik**, az első ISO után, ebben a sorrendben. Saját készül belőlük, mindegyikhez
  előbb terv. *Opus* (terv), utána *Sonnet.*
  - [ ] 1. **PDF-megtekintő:** a Fájlok gyorsnézete már mutat PDF-et, erre épülhet.
  - [ ] 2. **Videó- és zenelejátszó:** ennek is megvan az alapja a gyorsnézetben (`shell/files/QuickLookMedia.qml`).
  - [ ] 3. **Nyomtatás és szkennelés** a Gépházban (CUPS; a `print-manager` nem kerül az ISO-ba).
  - [ ] 4. **Pendrive formázása** a Fájlokban.
  - [ ] 5. **Saját fájlok mentése** külső meghajtóra (a mostani mentés csak a rendszert védi).
  - [ ] 6. **Képernyővideó** a képernyőkép-eszközbe (KDE-leltár 10.).
  - [ ] 7. **Emojiválasztó** billentyűparancsra, kis felugróként.
  - [ ] 8. **VPN és tűzfal** oldal a Gépházban.
  - [ ] 9. **Óra:** ébresztő, időzítő, stopper. Kicsi, ráér.
- [ ] **Amihez nem kell saját, elég egy kész app az Áruházból** (eldönteni, melyik legyen eleve telepítve vagy ajánlva az első
  indításkor): böngésző: Firefox (telepítve van); iroda: LibreOffice vagy ONLYOFFICE; levelezés: Thunderbird; kamera: GNOME
  Snapshot; jelszókezelő: Bitwarden; képszerkesztő: GIMP vagy Krita. *Sonnet.*
- [x] **Az indítópult átalakítása** (kitűzött appok, „All apps” lista, „New” jelölés; `docs/shell.md`). *Kész.*
- [ ] Rendszerfrissítő oldal a Gépházban: teljes `pacman -Syu` saját segéddel, terv: `session/mentes.md` („A Frissítés
  oldal”). Az Áruház 5. szakaszának előfeltétele. Elkészültekor az Áruház Frissítések lapjára visszakerül a „Gépház
  megnyitása” kártya. *Opus.*
- [x] Első indítás varázsló (`design/welcome.html`, B változat). A felhasználó kipróbálta. *Kész.*

### E. Új tervezett
- [ ] **A bejelentkező jelszómezőjének helye legyen testreszabható** (a zár- és bejelentkező-szerkesztőben, mint az óráé). *Sonnet.*
- [x] **Saját, átlagembernek érthető GRUB:** Windows nélkül a menü rejtve; Windows mellett csak az „Aevum” és a „Windows” látszik; a
  haladó pontok és a mentések („Saved states”) el vannak rejtve, de elérhetők. *Opus.* Terv, jóváhagyva: `docs/terv-bejelentkezo-grub.md`. Leírás: `docs/inditomenu.md`. *Kész.*
- [x] **Új logó.** Gyöngyfehér csempe sötét „A”-val (az „A” alakja a régi); leírás: `docs/kinezet.md`. *Kész.*
- [ ] Hozzáférhetőség: képernyőolvasó, nagy kurzor, nagy kontraszt. *Opus* (terv és mérés).
- [x] A bejelentkező billentyűzetjelzője az első leütésig **US**-t mutatott Xorgon, akkor is, ha a rendszeré `hu`
  (`docs/zar-bejelentkezo.md`, „Kiosztás az első pillanattól”). *Kész.*
- [ ] A telepítőben a lemez titkosítása választható. *Opus.*
- [ ] Aevum-verziószám a Névjegy oldalon (`/etc/aevum-release`). *Sonnet.*
- [ ] Kiadási mód: gördülő frissítés a saját csomagtárolóból, ISO-pillanatképek. *Opus* (terv).

### F. Disztribúció
A telepítő, az ISO és ami eléjük kell: D. rész, „Az első nyilvános ISO”.
- [ ] **GPU-csere észrevétele.** Ha a gépbe más videókártya kerül, a rendszer vegye észre, és ajánlja fel a hozzá való
  driver telepítését, előtte mentéssel. A fenti felismerésre épül. *Opus.*
  - Tervezéskor ellenőrizni: az asztal az új kártyával a driver telepítése előtt is induljon el, különben nincs hol
    felajánlani.
- [ ] Saját csomagtároló: előrehozva, a D. rész 7. pontja (`session/csomagtarolo.md`).

## KDE-leltár (javasolt javítási sorrend)

A telepített csomagokból, futó szolgáltatásokból és beállításokból állt össze (2026-12-13).
Az 1–4. pont (Ctrl+Alt+Del, ablakmenü, kded-értesítések, áttekintő nézetek), az 5. (KWallet), a 6. (fájlválasztó),
a 7. („Mivel nyissam meg?”) és a 8. (folyamatjelző) elkészült; a 7.-ből a KDE-programok saját útvonala maradt.
Az ablakok nem voltak egyenként kiváltva; a „valószínű” pontokat próbával kell megerősíteni.

### Gyakran előjön
5. **KWallet:** kész a `kwallet-pam`-mal és a `tools/wallet` segéddel (`session/kwallet.md`). A tároló
   a belépési jelszóval nyílik, automatikus belépésnél a Fiókok oldal választása szerint. Maradt:
   a jelszót kérő ablak a KDE-é (automatikus belépés „egyszer kéri” módjában, és ha a jelszót
   terminálban változtatták), lásd Tervezett.
7. **„Mivel nyissam meg?” KDE-programokból** (Dolphin, próbával megerősítve): ismeretlen fájlra és
   a „Megnyitás ezzel → Egyéb” pontra a KDE ablaka jön. A KDE a `desktop.kde` portált hívja
   névre szólóan, ezért a saját fájlkezelővel tűnik el.
8. **Másolás, áthelyezés folyamatjelzője:** kész (`aevum-jobs`): próbával megerősítve, hogy a
   `JobViewServer` nélkül a KIO saját ablaka jött; most a shell értesítése. Maradt: a KIO
   hibakérdése („Újra / Mégsem”) és a névütközés-ablaka a programé (KDE-s), ez a folyamatjelzőtől
   független.

### Alapappok (saját eszköz váltja ki, lásd Döntések)
9. **Fájlkezelő (Dolphin):** kész, az Aevumban a Fájlok váltja ki (indítópult, mappák, dokk Kukája,
   Tárhely „Átnézés”, „Mutasd a mappában”, Meta+E). A Dolphin a meglévő gépeken telepítve marad a Plasmának (új `--packages` telepítés nem teszi fel); a KDE-s
   programok saját „Megnyitás ezzel” ablaka (lásd Fájlválasztó) még hiányzik. A titkosított meghajtó kész.
10. **Képernyőkép (Spectacle):** kész (`shell/Screenshot.qml`). A felhasználónak a „Screenshot” app
    (`org.aevum.screenshot-tool.desktop`, a választót nyitja) látszik az indítópultban és a keresőben; a
    dokkra vagy tálcára rögzített Spectacle-t a shell erre cseréli (`Config.dolphinToFiles`). Maradt:
    rajzolás és jelölés a képen, időzítő, képernyővideó (a Spectacle felvétel-billentyűi az Aevumban le
    vannak véve). Utak, amin a Spectacle még előjöhet:
    - a képernyőkép-portál (`org.freedesktop.impl.portal.Screenshot`, a `kde` háttér): ha egy program
      (Flatpak, GTK, böngésző) kérdezve kér képet, az `xdg-desktop-portal-kde` saját ablaka jön; saját
      háttér kellene a `tools/portal`-ba (a választóval);
    - D-Bus-aktiválás: `org.kde.Spectacle` / `org.kde.spectacle` (`/usr/share/dbus-1/services/`), ha egy
      program név szerint hívja;
    - közvetlen `spectacle` parancs más programból vagy szkriptből, és a Spectacle `.desktop` akciói
      (FullScreenScreenShot, RecordRegion…), ha egy program (pl. egy Plasma-maradék menü) ezeket indítja;
      a mi indítópultunk és keresőnk nem mutatja őket.
11. **Terminál (Konsole):** kész, az Aevumban a Terminál váltja ki (indítópult, dokk, rendszermenü, Ctrl+Alt+T,
    KDE- és GTK-programok terminálja). A beállítások (betű, színek, előzmény hossza) és a
    betűméret megjegyzése kész. Maradt: kattintható linkek; a Fájlok hosszú menüje alacsony ablakban kilóg.
12. **Szövegszerkesztő (KWrite):** az ablaka és a párbeszédei.
13. **KDE-beállítóablakok az appok menüiből** (`kcmshell6`): értesítések, billentyűparancsok,
    fájltípusok. A `systemsettings` telepítve van, az indítópultból csak el van rejtve.

### Ritka
14. **Többi portálablak:** engedélykérés, nyomtatás, és a **képernyőmegosztás**: ha egy app (Discord, OBS, böngésző)
    képernyőt oszt meg, az `xdg-desktop-portal-kde` kérdez, mit lásson. Flatpak-appokkal (Áruház) gyakoribb lesz. Saját
    `ScreenCast` háttér kellene a `tools/portal`-ba, a képernyőkép választójához hasonló ablakkal.
15. **Titkosított külső meghajtó jelszava** (`soliduiserver`): a Fájlokban saját jelszókérő, a KDE
    automatikus csatolója ki van kapcsolva. Maradt: a Dolphin (Plasmában) és más KDE-programok a
    Solidon át a KDE ablakát hozzák.
16. **Lefagyott program bezárása:** a KWin kérdező ablaka (`kwin_killer_helper`).
17. **Tartalék felületek,** ha a sajátunk elromlik: KDE jelszókérő, zárképernyő, Breeze címsor.
    Ezek maradjanak, legfeljebb témázva.

### Ne kerüljön az ISO-ba
`drkonqi`, `discover`, `print-manager`, `kwalletmanager`, `filelight` (most sincsenek telepítve).
Ára: egy összeomló program most szó nélkül tűnik el.

## Döntések
- **A kiadásban nem lesz Plasma, csak Aevum.** A felületen ezért nem hivatkozunk a Plasma munkamenetre. A fejlesztői gépeken a
  Plasma egyelőre tartaléknak marad; a lebontása (telepítő, zárolt KDE-beállítások, csomagfüggőségek) külön feladat.
- **Saját fájlkezelő, terminál és képernyőkép-eszköz** lesz, nem témázott KDE-app.

## Tervezett
- **Saját jelszókérő ablak a mentett jelszavakhoz** (később): a KWallet jelszóablaka helyett a
  mi stílusunkban. Ki kell deríteni, hogy a `ksecretd` ablakai leválaszthatók-e, vagy a démont kell
  cserélni (pl. egy másik Secret Service-megvalósítás PAM-mal).
- **Telepítő:** ha telepítéskor automatikus belépést választanak, a mentett jelszavak
  tárolóját is létre kell hozni (`aevum-wallet protect`), különben az első kérésnél a KDE GPG-s
  varázslója jön elő.
- **Indítópult:** a névre és a profilképre kattintva kis menü nyíljon (a tartalma még
  eldöntendő).

## Elrendezés és testreszabás (kész, 2026-12-17)
Összefüggő ötletek, ezért együtt tervezzük és együtt valósítjuk meg:
- **Dokk testreszabása** (méret, hely, ikonok, viselkedés).
- **Dokk helyett tálca** (választható), és a tálca testreszabása.
- **Felső sáv testreszabása és kikapcsolása.**
- **Ha a felső sáv ki van kapcsolva**, a benne lévő dolgok (óra, rendszertálca, zenevezérlő,
  értesítések, vezérlőközpont) a tálcára kerülnek.
- **Zenevezérlő testreszabása:** méret, tájolás, hely.

**Látványterv kész és jóváhagyva:** `design/layout.html`. Döntések:
- Dokk és tálca egyszerre nem lehet: dokk, tálca vagy egyik sem.
- A tálca mind a négy oldalra tehető; csak ikon vagy ikon és cím a felhasználó beállítása szerint.
- A zenevezérlő testreszabható (hely, méret, borító, cím, előadó, gombok); a lenyíló ablak alapból
  kompakt (a mostani nagy helyett), választható álló, nagy vagy nincs. Asztali lejátszó is kell.
- Az alapelrendezés egyelőre a mostani (felső sáv és dokk); élesben próbálva dől el.

## Fájlkezelő (a jóváhagyott terv részei)
- **Alapok** (kész: ablak, oldalsáv, útvonal, rács és lista, rendezés, kijelölés, menük, rejtett
  fájlok, gépelésre ugrás, műveletsáv, átnevezés, új mappa és fájl). A bélyegképek (képek, videók, PDF) a freedesktop bélyegkép-tárból jönnek, és oda kerülnek.
- **Műveletek** (kész: vágólap, Kuka, visszaállítás, ürítés, végleges törlés, névütközés,
  visszavonás, folyamatkártya megszakítással). Kicsomagolás kész (ZIP, tar). Maradt: szünet gomb a folyamatkártyán, új fájl
  sablonokból (dokumentum, táblázat), jelszavas ZIP kicsomagolása, 7z és RAR.
- **Húzás** (kész: mappára, oldalsávra, Kukára, útvonalgombra, ablakok és programok között,
  kinyíló mappa). Maradt: a Shift (áthelyezés) nem ismerhető fel a Qt-ból.
- **Fülek, gyorsnézet, gyorsbillentyűk listája** (Ctrl+?, F1), **részletek panel**: kész. Maradt: a
  lapok megjegyzése bezárás után, gyorsnézetben PDF lapozása (most csak az első oldal) és a
  szöveg kódolása (most UTF-8); a részletek panelben videó hossza, zene adatai, több elem
  jogainak együttes állítása, ACL.
- **Keresés** az aktuális mappában és almappáiban, ékezet nélkül is.
- **Meghajtók:** csatolás, biztonságos eltávolítás és titkosított meghajtó (LUKS, BitLocker) kész.
  A jelszó megjegyezhető. Maradt: VeraCrypt.
- **Hálózati helyek és telefonok** (kész: smb, sftp, webdav, Android-telefon MTP-vel, kio-fuse-zal;
  saját jelszó- és gépkulcs-ablak). Maradt: iPhone (afc, `usbmuxd` kell), fényképezőgép PTP-vel
  (ha a libmtp nem ismeri), FTP, bélyegképek a telefon képeihez (most semmi távolit nem tölt le
  ehhez), a mentett hely leválasztása (a kio-fuse nem tud ilyet).
- **Folyamatjelző bezárt ablaknál** (kész, értesítésként). Más programok folyamatjelzője is a
  miénk (`aevum-jobs`, KDE-leltár 8.).
- **Gépház:** kapcsoló a 30 napnál régebbi Kuka-elemek automatikus törlésére.
- **Később:** keresés a fájlok tartalmában, csak ha a gépet nem lassítja.
- A dokk Kukája, a Tárhely „Átnézés” gombja, a `org.freedesktop.FileManager1` és az
  alapértelmezett mappakezelő a saját appra álljon át; ekkor a `.desktop` `NoDisplay` sora
  kikerül, és a Dolphin helyére lép az indítópulton és a dokkon.

## Ötletek
- (Alacsony prioritás) Natív, QML nélküli betöltőképernyő: a mérések szerint a betöltő első képe a
  script indulása után 0,96 s-mal jön, ebből kb. 0,7 s a Quickshell QML betöltése. Egy kis natív
  program (pl. Rust + Wayland layer-shell, vagy közvetlenül framebufferbe/EGL-be rajzoló) a fix
  sötét színt és a logót azonnal kirajzolná, a Quickshell-es `splash.qml` helyett vagy előtte.
- A zárképernyő legyen testreszabható a Gépházból: az óra helye, megjelenése, betűtípusa.
- Terminál színsémája és az akcentszín (döntés kell): most az `AevumLight`/`AevumDark` fix. Javaslat:
  ne a teljes séma kövesse (a kódszínek olvashatósága ne függjön a háttértől), csak a kurzor és a
  kijelölés színe legyen `Theme.accent`, kapcsolóval a Gépházban. A QMLTermWidget a sémát fájlból
  olvassa, ezért ehhez sémafájlt kellene írni futás közben (vagy a kurzort QML-ből rajzolni).
