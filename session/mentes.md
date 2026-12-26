# Frissítés, mentés és visszaállítás – terv

**Jóváhagyva** (2026-12-23), a szakaszok szerint készül: lásd „Szakaszok” és „Kockázatok”. A döntések a fájl végén
vannak. Az új VM lépései kezdőknek: `uj-vm.md`.

## Cél

- Minden frissítés előtt automatikus mentés készül.
- Ha valami elromlik, egy kattintással vissza lehet állni, akkor is, ha az asztal nem indul el.
- A saját fájlokhoz a visszaállítás soha nem nyúl.

## Ami most hiányzik hozzá

A fejlesztői VM gyökere **ext4**, BIOS-os indítással. Pillanatkép csak Btrfs-en készíthető,
ezért a fejlesztéshez új VM (vagy újratelepítés) kell Btrfs-sel. Nem Btrfs-es gépen a
Frissítés oldal ne is jelenjen meg.

## Lemezfelosztás (a telepítő állítja be)

| Alkötet      | Helye                   | Visszaáll? |
|--------------|-------------------------|------------|
| `@`          | `/` (benne a `/boot`)   | igen       |
| `@home`      | `/home`                 | nem        |
| `@log`       | `/var/log`              | nem        |
| `@pkg`       | `/var/cache/pacman/pkg` | nem        |
| `@flatpak`   | `/var/lib/flatpak`      | nem        |
| `@snapshots` | `/.snapshots`           | –          |

A **`/boot` az `@`-on belül van** (UEFI-n az ESP az `/efi`-be kerül). Ha a kernel külön FAT
partíción lenne, visszaállítás után az új kernel a régi modulokkal indulna, vagyis nem indulna.
A `/var/lib/pacman` is az `@`-ban marad, hogy a csomaglista mindig egyezzen a fájlokkal.

## Mentés

**Snapper**, a `snap-pac` pacman hookjaival, saját felület nélküli eszközök.

- `snap-pac`: minden pacman-művelet előtt és után pillanatkép készül, a terminálból indítottaknál is.
- Megtartás: a rendszert érintő frissítések mentése `important` jelölést kap (`snap-pac`
  `important_packages`: kernel, systemd, KWin, Qt, a saját csomagjaink), ezekből a legutóbbi kettő
  marad. A sima appműveletek nem szorítják ki őket. A keret egyes mentéseket számol, és minden művelet kettőt készít
  (előtte, utána), ezért a két frissítéshez `NUMBER_LIMIT_IMPORTANT=4` kell; 2-vel csak az utolsó maradna meg (kipróbálva).
  A `NUMBER_LIMIT=6` a legutóbbi három bármilyen művelet. Egy óránál frissebb mentést a takarítás nem töröl.
- Takarítás: `snapper-cleanup.timer`. Időzített (óránkénti) mentés nincs.
- A beállításfájlt a telepítő írja ki; a `snapper create-config` saját `.snapshots` alkötetet hozna
  létre a `@snapshots` helyett.
- A lista a Gépházban jelszó nélkül olvasható (a segéd `list` parancsával, lásd „Javítások”).
- Ha kevés a szabad hely, a Frissítés oldal el sem indítja a frissítést.

## Visszaállítás

A mentést a Snapper készíti és tartja nyilván, a visszaállítást viszont **nem a `snapper
rollback`** végzi: az az alapértelmezett alkötet átállítására épít (openSUSE-felosztás), nálunk
viszont az `fstab` és a GRUB `subvol=@`-ot ad meg, ezért a váltás hatástalan maradhat. Egy kis
saját segéd (`tools/restore`, `aevum-restore list`, `restore <sorszám>`, `undo`; útvonalat nem fogad) a futó
rendszer alól végzi el:

1. A Btrfs gyökerét (`subvolid=5`) csak a saját folyamata által látott mappába csatolja.
2. Megnézi, hogy a mentésből elindulna-e a gép: megvan-e a kernel, a hozzá tartozó modulok, az initramfs, a pacman
   adatbázisa, minden fájl, amit a GRUB első menüpontja betölt, és nincs-e `subvolid=` az `fstab`-ban.
3. Írható másolat készül `@uj` néven. Ebben törlődik a pacman zárolása, a meglévő fiókok (azonos név és azonosító) a
   mostani jelszavukat kapják, a beágyazott alkötetek pedig a mostani tartalmukat (a mentésben csak üres helyük van).
4. A régi `@elozo` félreáll (`@torlendo`), az `@uj` neve `@elozo` lesz, majd **az `@elozo` és az `@` egy lépésben helyet
   cserél** (`renameat2`, `RENAME_EXCHANGE`). Csak ez a lépés számít, `@` nélkül egy pillanatig sincs a gép.
5. A `@torlendo` törlődik. Az újraindítás a felhasználóé (a Frissítés oldal kéri majd).

Az `@elozo` a következő visszaállításig megmarad, tehát a visszaállítás is visszavonható: `undo`, ugyanaz a csere
visszafelé (még egyszer kiadva újra előre). Újraindítás előtt is kiadható, akkor a futó rendszer marad. Új
visszaállítás viszont újraindításig nem indul.

A mentésből a mentéskori `aevum-restore` jön vissza; ha abban még nem volt, a visszavonás a lefordított példánnyal
megy (a `/home`-ban van, megmarad): `sudo ~/.cache/aevum/tools/release/aevum-restore undo`.

### Ha a visszaállítás után a gép nem indul el

Az Arch telepítőlemezéről (ISO) indítva a két név kézzel cserélhető vissza. A `sda2` helyére az `lsblk -f` szerinti
btrfs partíció kerül:

```
mount -o subvolid=5 /dev/sda2 /mnt
ls /mnt                      # itt van a @ és az @elozo
mv /mnt/@ /mnt/@hibas
mv /mnt/@elozo /mnt/@
umount /mnt
reboot
```

Az `@hibas` később törölhető: ugyanígy csatolva `btrfs subvolume delete --recursive /mnt/@hibas`.

**Amire a megerősítő figyelmeztet:** a mentés óta telepített programok, rendszerbeállítások,
új fiókok, jelszócserék és mentett Wi-Fi-hálózatok is visszaállnak. A saját fájlok maradnak.

## Ha az asztal el sem indul

A gép mentésből is el tud indulni: a GRUB menüjének utolsó sora („Mentett állapotok”, angol rendszeren „Saved states”) a
`grub-btrfs`-é. A mentés írásvédett, ezért a `grub-btrfs-overlayfs` initramfs-hook a memóriába írja a változásokat: a
rendszeré újraindításkor elvesznek, a `/home` viszont a valódi, ott minden megmarad.

### Lépések

(Az alábbi 1. és 2. lépés a GRUB szokásos menüjére szól. Az Aevum saját indítómenüjében, ami magától bekapcsol, egyszerűbb: a **Mentett állapotok** magától ott van a hibás indulás után, és a
mentésekhez egy Enter elég: `docs/inditomenu.md`. A 3. lépéstől ugyanaz.)

1. Kapcsold be a gépet. A GRUB menüjében a nyilakkal válaszd a **Mentett állapotok** sort, Enter.
2. A lista legfelső sora csak fejléc, alatta a legújabb mentés az első. A `pre` egy csomagművelet előtti, a `post` az
   utána készült mentés. Ha egy frissítés rontotta el a gépet, annak a `pre` sora kell: rálépsz, Enter. A következő
   képernyőn megint a második sor kell (`vmlinuz-linux & initramfs-linux.img`): le nyíl, Enter.
3. Jelentkezz be. A jelszó az, ami a mentés készítésekor volt.
4. Az asztal felajánlja a végleges visszaállítást: **Restore**, rendszergazda jelszava, **Restart**. Újraindításkor a
   GRUB első sora kell, ami magától is elindul.

Ha a mentésben sem jön be az asztal, konzolról (Ctrl+Alt+F3, bejelentkezés után) ugyanez:

```
sudo aevum-restore list          # a „started” sor: melyik mentésből indult a gép
sudo aevum-restore restore 12    # ennek a száma
sudo reboot
```

Visszavonni a szokásos módon lehet: `sudo aevum-restore undo`, újraindítás.

### Ahogy működik

- Csak az a mentés van a menüben, amelyikben már benne van a `backup-start.conf` (az `/etc/mkinitcpio.conf.d/` alatt): a
  régebbiek initramfs-e nem tudna írásvédett rendszert indítani. Visszaállítani azokat is lehet. Az `aevum-restore` saját
  alkötetei (`@elozo`, `@uj`, `@torlendo`) nincsenek a menüben.
- A listát az `aevum-backup-menu` frissíti, minden pacman-művelet és minden óránkénti takarítás után. Nem a `grub-btrfsd`:
  az a menü írása közben (legalább 5 másodperc) készült mentést nem veszi észre, így egy rövid művelet `post` mentése
  kimaradna. Kézzel készített mentés (`snapper create`) a következő ilyen alkalommal kerül be.
- Mentésből futva a takarítás és a menü frissítése nem fut, így a futó mentést semmi nem törli.
- Ott az `aevum-restore` a kernel parancssorából tudja, melyik mentésből indult a gép (`started <sorszám>`), és a
  `/run/aevum-restore.exchanged` fájlból, hogy volt-e már csere: a futó rendszer ilyenkor se nem az `@`, se nem az `@elozo`.
- Induláskor egy piros `Failed to start Remount Root and Kernel File Systems` sor látszik: ártalmatlan, az `fstab` Btrfs-
  beállításai nem illenek a memóriás rétegre.
- A visszavonás (`undo`) a nem induló régi rendszert mentésből futva is visszautasítja.
- A shellben: `shell/BackupStart.qml`. „Not Now” után egy értesítésből hívható vissza.

## A frissítő segéd

`aevum-update` (`tools/update`, az `install-backup.sh` telepíti). Parancsok: `check` (mi frissülne; sima felhasználóként),
`status` (hol tart vagy hogyan végződött), `install`, `download`, `cancel`. A kimenet sorai tabbal tagoltak, a formátum a
`main.rs` elején. Csomagnevet, útvonalat, kapcsolót nem fogad.

A telepítés menete (`aevum-update@install.service`):

1. A csomaglisták egy **saját másolatba** töltődnek (`/var/cache/aevum-update`). A rendszer listája csak a telepítéskor
   cserélődik: új lista és régi csomagok mellett egyetlen app telepítése is elronthatna másokat.
2. Ha van új `archlinux-keyring`, az külön, előre települ (mentés nélkül: csak a csomagolók kulcsai vannak benne).
3. **Főpróba** a másolaton: a pacman nem kap választ, így minden kérdése kiderül. Ha a folytatáson kívül bármit kérdezne
   (csere, ütközés, választás), megáll (`question`), és a kérdést kiírja.
4. Helyellenőrzés: letöltés + a csomagok teljes mérete + 1 GiB (a régi fájlokat a mentés őrzi). Utána letöltés.
5. Mentés (`pre`; `important`, ha a `snap-pac.ini` listájából frissül valami), majd `pacman -Su`, a végén a `post` mentés és
   a GRUB menüje. Mentés nélkül nincs telepítés. Ha a pacman még a változtatás előtt megáll (például útban lévő fájl), a
   listák visszaállnak, és a fölösleges mentés törlődik.

Az 5. lépésig leállítható (`cancel`), onnan végigmegy: a leállítást és az altatást `systemd-inhibit` tiltja, kényszerített
leállításkor pedig a systemd legfeljebb egy óráig megvárja.

**Félbeszakadt telepítés** (áramszünet): a `/var/lib/aevum-update/interrupted` jelöli, a `status` ezt írja: `interrupted
<mentés sorszáma>`. Két út van: `aevum-restore restore <sorszám>`, vagy újra `install`. Az utóbbi a frissítés összes csomagját
újratelepíti (különben az initramfs és a többi utólagos lépés elmaradna), és előbb eltávolítja a pacman adatbázisából a
kibontás közben félbemaradt csomag csonka bejegyzését, ami miatt a pacman semmit nem csinálna. A jelölés egyik mentésben
sincs benne. Ha a gép nem indul: GRUB „Mentett állapotok”.

Hibafajták (`error`): `layout`, `busy`, `network`, `space`, `question`, `dependencies`, `files`, `signature`, `backup`,
`interrupted`, `failed`; a `detail` sorok a pacman szavai. A felület a fajtát fordítja le. Napló: `/var/log/aevum-update/`.

Próba: `tests/update/run.sh` (valódi pacman eldobható gyökérben, helyi próbatárolóval).

## A Frissítés oldal

Kész (`shell/settings/UpdatePage.qml`, a látványterv A változata). Csak akkor látszik, ha a két segéd telepítve van és
a `/` a Btrfs-felosztáson áll (`@`, vagy mentésből indulva). Ezt egy helyen dönti el a `shell/SystemUpdate.qml`
(mentésből indulva a `/` `overlay`, ott a kernel parancssora mondja meg). A válasz késve jön: a frissen induló Gépház a
kért `update` vagy `backups` oldalt addig megjegyzi.

- **Állapot:** `UpdateData.qml` olvassa (`aevum-update status` és `check`, `aevum-restore list`), a `view` egyetlen
  szóban mondja meg, mit ír a kártya. Keresés az oldal első megnyitásakor és a „Check Now” gombbal, rendszerjog nélkül.
- **Telepítés:** megerősítés, majd `pkexec aevum-update install`; a Gépház bezárása nem szakítja félbe. „Mégse” csak a
  letöltés végéig van.
- **„Mi változik?” ablak:** a kiadási naplóból (`csomagtarolo.md`, „Kiadási napló”) legfeljebb 5 sor, alatta a többi app
  (pl. Firefox) a verziójával, a rendszerösszetevők száma, az „All Changes” link a legújabb GitHub-kiadásra, és a haladóknak a
  teljes csomaglista. A saját `aevum-*` csomagok nem appok: az `aevum-shell` hozza a Fájlokat is, ezért jelent meg korábban a
  shell frissítése „Files” néven. Ha nincs új sor, egy mondat mondja meg, hogy csak a rendszer újul, vagy az Aevum is.
- **Mentések:** külön nézet („Go back to an earlier state”), csak a művelet előtti, ép mentések; a nevük a Snapper
  leírásából jön (`UpdateTexts.backupName`). Visszaállítás megerősítéssel, a „Megmarad / Visszaáll” két dobozával.
  Hogy melyik állapotra állt vissza a gép, azt a segéd listája nem mondja meg: a `~/.local/state/aevum-update.json` őrzi.
- **Döntést kérő frissítés** (csere, ütközés): a döntést a saját csomagtároló próbája hozza meg kiadás előtt
  (`csomagtarolo.md`), így ez csak akkor jön elő, ha a gépen olyan csomag van, amire a próba nem számíthat. Az oldal annyit ír,
  hogy nem telepíthető magától, a gép addig is működik, és ha napokig így marad, a „Details” tartalmát mutassa meg
  valakinek; ott van a pacman kérdése és a terminálos út.
- **Régóta nincs új lista** (a `check` `old <nap>` sora): a „naprakész” helyett ezt írja a kártya, a „Check Now” gombbal.
- **Magától letöltés** (`shell/Updates.qml`, `shell.json` `autoDownload`, alapból be): a shell indulása után 10 perccel,
  aztán 4 óránként; csak rendszergazdának (neki nem kell jelszó), mért kapcsolaton soha. Ha 14 napja nem jött új lista, hetente egyszer szól. A letöltött frissítésről egyszer
  szól (`~/.local/state/aevum-update-told`). Belépés után szól a félbeszakadt frissítésről is.
- **Kikapcsolás frissítés közben:** a `SessionActions` a gomb helyett értesítést ad, amíg mentés vagy telepítés megy.
- **Újraindítás** csak gombra; a `rebuild` sorokra (Qt, KWin új verziója) figyelmeztet az oldal, ha az újrafordított részünk nem
  ugyanabban a frissítésben jön. A saját csomagtárolóval mindig ugyanabban jön.
- **Szövegek:** átlagembernek szólnak, technikai szavak nélkül. Kivétel a „Details” mögötti rendszerüzenet és a „What
  Changes?” haladó listája. A GRUB nem „start menu” (az Windowson a Start menü), hanem „the menu that appears first”.

**Beépülés** (ugyanazzal a feltétellel):

- Áruház, Frissítések oldal: alul „A rendszer” kártya, **Gépház megnyitása** gombbal (frissíthető appok nélkül is,
  eltérve a tervtől: a rendszerfrissítést kereső ilyenkor is idejut).
- Kereső (Meta+Space): „Rendszerfrissítés” és „Visszatérés egy korábbi állapotra” parancs (`shell/Commands.qml`).
- A Gépház saját keresője az 5. szakasz óta megtalálja a beállításokat.

Próba rendszermódosítás nélkül: `tests/update-page/run.sh [helyzet]` (hamis segédek; az „Restart” gomb itt is valódi).

## Előfeltétel: a lefordított részeink (teljesült)

A glass, a telítettség-effekt, az ablakkeret (és Qt-frissítés után a Quickshell) a KWin, illetve a Qt adott verziójához
fordul, ezért egy sima `pacman -Syu` elronthatná a kinézetet vagy az asztalt. Mióta a gépek a saját csomagtárolónkból
frissítenek (`csomagtarolo.md`), a KWin és a Qt csak a hozzájuk fordított csomagjainkkal együtt érkezik. A mentés a
védőháló, nem a megoldás.

## A mostani VM (mérve, 2026-12-23): nem alkalmas

| Ami kell | Ami van |
|---|---|
| Btrfs gyökér | ext4 (`/dev/sda2`, 48 GB, 14 GB szabad) |
| UEFI | BIOS (nincs `/sys/firmware/efi`), a GRUB `i386-pc` |
| `/boot` az `@`-on belül | külön FAT partíció, ezért visszaállításkor a kernel nem menne vissza |
| `snapper`, `snap-pac`, `grub-btrfs`, `btrfs-progs`, `pacman-contrib` | egyik sincs telepítve (mind elérhető a hivatalos tárolókban) |

A kernel tudja a Btrfs-t, de ez kevés. Helyben átalakítani (`btrfs-convert`, BIOS → UEFI) nem érdemes: kockázatos,
és nem azt a felosztást adná, amit a telepítő fog. Beágyazott próba-VM sem jó helyette: nincs `/dev/kvm`.
**Új VM kell**, a régi megmarad tartaléknak.

## Szakaszok

0. **Új VM** (*a szkriptek készek, a felhasználó telepít*: `install-arch.sh`, `setup-dev.sh`, útmutató: `uj-vm.md`). A felhasználó létrehozza (UEFI, Secure Boot nélkül, 80 GB lemez, 8 GB memória). A felosztást és az
   alaprendszert egy kis telepítőszkript végzi az Arch ISO-ból: csak a megnevezett, üres lemezre, megerősítéssel. Ez lesz a
   saját telepítő mintája is. Az `archinstall` alapfelosztása nem jó, mert a `/boot`-ot az ESP-re teszi. Utána
   `git clone`, `install-dev.sh` és a többi telepítő: ez egyben az első tiszta telepítési próba. *Opus.*
1. **Mentés** (*kész*: `install-backup.sh`, beállítások: `backup/`). Snapper-beállítás, `snap-pac`, takarítás, külön telepítő (nem Btrfs-en nem csinál semmit). Próba: mentés
   készül, a megtartási szabályok működnek. *Opus.*
2. **Visszaállítás** (*kész*: `tools/restore`, az `install-backup.sh` telepíti; a valódi VM-ben a visszaállítás és a visszavonás is működött). `aevum-restore`: `list` és `restore <sorszám>`. Egységtesztek, majd valódi próba az új VM-ben:
   mentés, szándékos elrontás, visszaállítás, a visszaállítás visszavonása. *Opus.*
3. **Ha az asztal nem indul** (*kész*: az `install-backup.sh` telepíti, `shell/BackupStart.qml`; a felhasználó próbája sikerült). `grub-btrfs`, indulás mentésből, a shell felajánlja a végleges visszaállítást, leírás TTY-hoz.
   Próba elrontott kernellel és elrontott KWinnel. *Opus.*
4. **Frissítő segéd** (*kész*: `tools/update`, az `install-backup.sh` telepíti; a felhasználó próbája a valódi VM-ben sikerült). `aevum-update`: ellenőrzés, letöltés, telepítés külön rendszeregységben, haladás, napló, érthető
   hibák. Próba helyi próbatárolóval (ütközés, megszakadt hálózat, kevés hely, félbeszakítás). *Opus.*
5. **Frissítés oldal** (*kész*: `shell/settings/Update*.qml`, `BackupsPage.qml`, `shell/Updates.qml`; a felhasználó
   próbája sikerült). Látványterv: `design/update.html`, az A változat. *Sonnet.*
6. **Beépülés** (*kész*, a felhasználó próbája hátravan; lásd „A Frissítés oldal”). A „Gépház megnyitása” kártya az Áruházba, kereső, dokumentáció. *Sonnet.* Ezután jöhet az Áruház 5. szakasza.
7. **Saját csomagtároló** a KWinhez és a Qt-hoz kötött részeknek. Fejlesztéshez nem kell előtte, de az oldal csak ezzel
   együtt adható átlagembernek. Jóváhagyott terv: `csomagtarolo.md`. (*kész*) *Opus.*

A felosztás a saját telepítővel együtt jön.

## Javítások a fenti tervhez (jóváhagyva)

- **Az `fstab`-ban nincs `subvolid=`** (a `genfstab` beírná): a visszaállított `@` más azonosítót kap, és a gép nem indulna.
- **`udev`-es initramfs-hookok** (nem az Arch új, systemd-s alapértéke): a `grub-btrfs-overlayfs` csak azokkal megy.
- **A GRUB saját mappája az ESP-re** (`/efi/grub`, `grub-install --boot-directory=/efi`), a kernel marad az `@`-ban. Ha a
  modulok az `@`-ban lennének, visszaállítás után régi modulok kerülnének az ESP-n maradt új GRUB mellé, és a gép el sem
  jutna a menüig. A `grub-btrfs` helye állítható (`GRUB_BTRFS_GRUB_DIRNAME`).
- **Nem `ALLOW_GROUPS`:** az nemcsak olvasást, hanem a mentések kezelését is engedi („allowed to operate with the config”), így
  bármelyik program jelszó nélkül törölhetné őket. A listát a segéd `list` parancsa adja.
- **Mentés nélkül nincs frissítés:** nem hagyatkozunk arra, hogy a `snap-pac` megállítja a pacmant. A segéd maga készít
  mentést, és hiba esetén el sem indul. A `snap-pac` a terminálos műveletekre marad.
- **Beágyazott alkötetek:** a systemd a `/var/lib/machines` és a `/var/lib/portables` helyén maga hoz létre alkötetet (a próbagépen mindkettő létrejött az első induláskor). Ezek
  nincsenek a mentésben, és miattuk az `@elozo` sima törlése nem sikerül; a segédnek kezelnie kell.
- **A listából csak ép mentés** választható (megvan benne a kernel, az initramfs és a pacman adatbázisa).

## Kockázatok

| Kockázat | Mit teszünk |
|---|---|
| **Hibás visszaállítás: nem induló gép** | az átnevezés az utolsó lépés; `@elozo` megmarad; minden valódi próba előtt VMware-pillanatkép |
| Áramszünet a két átnevezés között: nincs `@` | megoldva: a csere egy lépés (`renameat2` `EXCHANGE`, Btrfs-alköteteken kipróbálva); leírás az Arch ISO-hoz fent |
| **Félbeszakadt frissítés** (kilépés, leállítás) | külön rendszeregység, leállítás tiltása közben, előtte minden letöltve; a következő induláskor jelzés |
| **Qt-frissítés után a Quickshell nem indul** | a glass, a telítettség és a keret eltérő verziónál magától kikapcsol, a Quickshellre nincs ilyen védelem: a frissítés előtt figyelmeztetés, végleges megoldás a 7. szakasz |
| Futó asztal alatt cserélődő KWin és Qt: újonnan indított ablak hibázhat | a végén határozott újraindítás-kérés |
| A pacman kérdez vagy kézi lépés kell (Arch-hírek) | megáll, semmit nem dönt el maga, kiírja az okot |
| **Régi jelszó jön vissza**, a mentett jelszavak tárolója (`/home`) viszont az újjal nyílik | a meglévő fiókok mostani jelszava marad (lásd Döntések) |
| Betelő lemez: a mentések a régi csomagfájlokat is őrzik | kevés mentés, helyellenőrzés a frissítés előtt; a Tárhely oldal is mutassa |
| A mentésből induló rendszer változásai elvesznek | egyértelmű üzenet a shellben; a `/home` ilyenkor is a valódi |
| Titkosított telepítés: a `/boot` is titkosított, a GRUB kéri a jelszót | a telepítő tervében kell eldönteni és kipróbálni |
| A saját segéd rendszergazdaként fut | rögzített parancsok, útvonal és kapcsoló nélkül, mint a többi segédnél |

## Döntések

- Fejlesztés új, **UEFI + Btrfs** VM-ben.
- Indítóprogram: **GRUB + grub-btrfs**.
- Mentés: **Snapper** (`snap-pac`-kal), a visszaállítás kis saját segéddel.
- **Jelszó frissítéskor:** a gépnél ülő rendszergazdától nem kér, mástól igen; visszaállításnál mindig kér.
- **A frissítés a futó asztal alatt** települ, a végén újraindítást kér. Leállításkori telepítés később ráépíthető.
- **Visszaállításkor a meglévő fiókok mostani jelszava marad,** hogy a mentett jelszavak tárolója is nyíljon vele.
- **Saját csomagtároló** (kész); a Frissítés oldal csak vele együtt adható átlagember kezébe.
