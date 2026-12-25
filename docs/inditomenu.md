# Indítómenü (GRUB)

Az Aevum saját menüje a gép bekapcsolása után. A terv és a döntések: `docs/terv-bejelentkezo-grub.md`, a látványterv: `design/bootmenu.html`
(A változat). Az `aevum-backup` csomag része.

**Mikor kapcsol be magától:** friss telepítéskor (`aevum-backup-setup`), a már telepített gépen pedig az első olyan frissítés végén, ami
hozza (`aevum-backup-menu`, minden pacman-művelet után). Csak ott, ahol az Aevum mentése be van állítva, és a GRUB az `/efi/grub` mappában
van. Ha nem sikerül, a régi menü marad, és a következő pacman-művelet újra megpróbálja.

**Kikapcsolás:** `sudo aevum-boot-menu disable`. Ezután a frissítések sem teszik vissza (jele: `/efi/grub/aevum.off`). Újra be:
`sudo aevum-boot-menu enable`.

## Mit lát a felhasználó
| Helyzet | Mi történik |
| --- | --- |
| Nincs Windows, és már volt egy sikeres indulás | a menü rejtve, 3 másodperc után indul az Aevum; az **Esc** előhozza |
| Nincs Windows, a bekapcsolás utáni első indulás | a menü látszik, 5 másodperc |
| Van Windows | „Aevum”, „Windows”, „További lehetőségek”, 5 másodperc; magától az indul, amit legutóbb választottak |
| Az előző indulás nem jutott el az asztalig | a menü magától megjelenik, benne a „Mentett állapotok”, 30 másodperc |

„További lehetőségek”: Mentett állapotok, Windows közvetlen indítása, Részletes menü (a GRUB szokásos menüje), A gép beállításai (UEFI).
A nyelv a rendszeré (`/etc/locale.conf`): magyar vagy angol.

## Ha nem indul a gép
Fentről lefelé haladj, az első, ami segít, elég. A fájljaid egyikkel sem vesznek el, kivéve az utolsót: a pillanatkép a VM-et az akkori
állapotba teszi vissza.

### 1. A menü látszik, de az „Aevum” sor nem indul el
**More options** („További lehetőségek”), Enter, majd **Detailed menu** („Részletes menü”), Enter: ez a régi menü. Az első sora a szokásos
indulás. Ha az sem megy: **Saved states** („Mentett állapotok”), és egy korábbi mentés.

### 2. Menü helyett fekete képernyő jön, rajta `grub>`
A menü látszik, de a sorai rosszak? A **c** billentyű ugyanide visz. Írd be ezt az egy sort, aztán Enter:

    configfile $prefix/standard.cfg

A régi menü jön, abból indul a gép. A GRUB itt **amerikai kiosztást** használ, magyar billentyűzeten: a `$` a **Shift+4**, a `/` a
jobb oldali Shift melletti billentyű (magyarul a `-`). Ha ez nem segít, `standard.cfg` helyett `grub.cfg.regi` (a bekapcsolás előtti menü).

### 3. A gép el sem jut idáig: az Arch telepítőlemezéről
A Windows ilyenkor is elindítható: a gép firmware-ének indítómenüjéből (a billentyű alaplaponként más, gyakran F8, F11 vagy F12).
1. Legyen kéznél egy Arch ISO-t tartalmazó pendrive, és a próba előtt győződj meg róla, hogy a gép elindul róla.
2. Indulj el róla, várd meg a `root@archiso` sort, aztán `lsblk -f`. Windows mellett két `vfat` partíció van: az Aevumé a kb. 1 GB-os,
   `EFI` címkéjű, az `Aevum` címkéjű Btrfs-sel egy lemezen. A Windowsét (a kisebbet) ne bántsd, és semmit ne formázz.
3. `mount /dev/sdXN /mnt`, ahol `sdXN` az előbb megtalált partíció neve (a betű indulásonként változhat).
4. `ls /mnt/grub`: itt kell lennie a `standard.cfg`-nek és a `grub.cfg.regi`-nek. Ha nincsenek, rossz partíció: `umount /mnt`.
5. `cp /mnt/grub/grub.cfg.regi /mnt/grub/grub.cfg`
6. `rm /mnt/grub/aevum/enabled` és `touch /mnt/grub/aevum.off` (enélkül a következő indulás vagy frissítés visszatenné az új menüt)
7. `umount /mnt`, majd `reboot`

### Ha megint van asztal
`sudo aevum-boot-menu disable`: a GRUB szokásos menüje jön vissza, és a frissítések sem kapcsolják be az újat.

## Hogyan működik
| Fájl | Mire való |
| --- | --- |
| `session/boot/aevum-boot-menu` | `enable`, `disable`, `refresh`, `auto`: elkészíti, ellenőrzi és kicseréli a menüt |
| `session/boot/aevum-boot-ok` és a `.service` | a rendszerben fut; jelzi a menünek, hogy elindult az asztal, aztán frissíti a menüt |
| `session/build-boot-theme.sh` | a téma képei, ikonjai és betűi |
| `aevum-windows-boot entry` | a Windows száma a firmware-ben és a partíciója |
| `session/install-boot-menu.sh` | fejlesztéshez: a repó menüje a csomagé előtt (`--try`, `--off`), a csomagok fájljai nélkül |

Az ESP-n, az `/efi/grub` mappában: `grub.cfg` (a menü), `standard.cfg` (a `grub-mkconfig` menüje), `grub.cfg.elozo` (az eggyel korábbi),
`grub.cfg.regi` (a bekapcsolás előtti), `grub-btrfs.cfg` (a mentések listája, a régi helyén), és az `aevum/` mappa: `enabled`,
`env`, `saved.cfg`, `made-from`, `theme/`. Azért itt, hogy egy visszaállított régi rendszer mellett is működjön.

- **Csere:** új fájl, `grub-script-check`, a benne megnevezett kernel és initramfs létezik-e, és csak utána csere. Ha bármi nem jó, a régi
  marad. A `grub-install` nem fut.
- **A jelek** (`aevum/env`): a GRUB az Aevum indításakor `aevum_try=1`-et ír. Az `aevum-boot-ok` akkor teszi 0-ra, ha kész az asztal: Aevumban
  az `aevum-shell-ready` jel, más asztalnál fél perc futás. A bejelentkezőnél, belépés nélkül leállított gép nem hiba. Az `aevum_proof=1`
  azt jelenti, hogy ez egyszer oda-vissza működött; a menü csak ezután rejtőzhet el.
- **Mentésből indulva** semmi nem írja a jelet és a menüt: ott még semmi nincs megjavítva.
- **Mentések listája:** a `grub-btrfs` készíti, az `aevum-boot-menu` csak a feliratokat írja át. Ha a lista nem olyan, amilyennek ismeri,
  az eredeti marad.
- **Az első `linux` sor** a `grub.cfg`-ben a rendszeré kell legyen, betűre a `standard.cfg`-é: ebből tudja az `aevum-restore`, mi kell az
  induláshoz (`tools/restore/src/backup.rs`).
- **Windows:** `bootnext`, vagyis a firmware indítja (a BitLocker miatt), ha nem megy, `chainloader`. A sor akkor is látszik, ha a GRUB nem látja
  a lemezét, mert a siető firmware csak az indító lemezt készíti elő; magától viszont csak akkor indul, ha látszik.
- Ha valaki kézzel `grub-mkconfig`-ot futtat a `/boot/grub/grub.cfg`-re, a következő indulásnál a mi menünk visszajön, az új
  beállításokkal. Végleg kikapcsolni a `disable` tudja.

## Képként rajzolt feliratok
A soha nem változó szövegek (a főmenü és a „További lehetőségek” sorai, a cím, az alsó súgósor, a visszaszámlálás mondata) élsimított, átlátszó
PNG-k Inter betűvel, magyarul és angolul. A `session/build-boot-theme.sh` rajzolja őket, a szöveget az `aevum-boot-menu texts <hu|en>` adja.
- Egy sor képe az ikon és a felirat együtt: a GRUB 400 képpont széles „ikonként” rajzolja ki, a saját szövege
  olyan betűvel (`font-none.pf2`) marad ott, ami a sor alá kerül, ahol a GRUB levágja.
- Az `aevum-boot-menu` csak akkor használja a képeket, ha pontosan a mostani szövegekből készültek (`texts`); különben a PF2-betűs téma marad.
  A képes témák neve `drawn-…`, a régiek is ott vannak: félbeszakadt frissítésnél az új téma a régi `grub.cfg`-vel is jó, és fordítva.
- A GRUB szó nélkül üresen hagyja az olvashatatlan ikon sorát. Ezért az alsó sor `image` eleme előbb betölti az összes képet (több `file`, az utolsó
  látszik): ha egy hiányzik vagy csonka, a GRUB kiírja a hibát, billentyűre vagy magától továbbmegy, és szövegként adja a menüt.
- A visszaszámlálás mondata folyamatjelző képe, mert csak az tűnik el a számlálással együtt; a szám PF2.

## Eltérések a tervtől
- A változó szövegek (a mentések listája, a visszaszámlálás száma) betűje DejaVu Sans, nem Inter: a GRUB nem élsimít, és az Inter vonalai
  egyenetlenek, zajosak voltak. A többi felirat kép (lásd „Képként rajzolt feliratok”). Az alsó sorok világosabbak (`#d3ddfa`).
- A kijelölt sor felirata nem fehérebb a többinél: egy sorhoz egy kép tartozik.
- A Windows sora akkor is látszik, ha a GRUB nem látja a lemezét (lásd fent); a közvetlen indítás ilyenkor `connectefi disk`-et is hív.
- Az „Aevum” bejegyzésből és a mentésekéből kimaradnak az `echo` sorok; a betöltő sorok szó szerintiek.
- A jelek nem a `grubenv`-ben, hanem az `aevum/env`-ben vannak.

## Buktatók
- A betűk élsimítás nélküliek. A `grub-mkfont` csak a `FREETYPE_PROPERTIES=truetype:interpreter-version=35` környezeti változóval igazítja
  vízszintesen is képpontra a vonalakat, és ez csak beépített hintelésű betűnél segít. Az autohint (`-a`) alig javított.
- A betű belső nevében a méret is benne van (`Aevum19 Regular 19`): méretváltáskor a témát is át kell írni (`aevum-boot-menu`, `panel`).
- A csomag eltávolításakor a menüt is ki kell kapcsolni (`aevum-backup.install`, `pre_remove`), különben minden indulás hibásnak látszana.
- A szolgáltatás bekapcsolása `--force`-szal megy: a fejlesztői (`/usr/local`) és a csomagos (`/usr`) egység neve ugyanaz.
- Leálláskor a munkamenetek hatóköre és az `aevum-boot-ok` egyszerre záródik: hogy volt-e bejelentkező, azt futás közben kell megjegyezni.
- A `theme` változót a GRUB-ban üresen hagyni vagy üresen exportálni nem szabad: megáll, és hibát ír ki.
- A panel nem nő a listájával, ezért minden sorszámhoz külön témafájl van.

- Az átlátszó szövegszín (`#ffffff00`) nem minden képernyőmódban működik: 1920×1080-ban eltűnt a szöveg, 1024×768-ban fehéren látszott.
- Ahol a téma nem nevez meg betűt, a GRUB az utoljára betöltöttet veszi, és annak a magasságával számol (a folyamatjelzőnél is). Ezért a
  `font-none.pf2` az első, és a folyamatjelzőnek is van betűje.
- A GRUB minden témaelemet a képernyőn belülre húz (negatív vagy túl nagy helyet is), és egyik sem lehet kisebb a számított legkisebb méreténél
  (folyamatjelző: 28 magas; lista: ikon + köz + tíz betű), különben szó nélkül megnagyobbítja, a képet pedig nyújtja.
- Próba közben ritkán az emulált firmware akad el az újraindítás után, a logójánál (a képek előtti menüvel is, 52 indulásból egyszer), a `prompt`
  eset pedig terhelt gépen néha elbukik. Az érintett esetet egyedül kell újrafuttatni.

## Próbák
Rendszergazda nélkül, emulált gépen; előtte `tests/install/run.sh prepare`.
- `tests/boot/run.sh script`: a szkript hibás `grub-mkconfig`-gal, tele ESP-vel, csonka listával stb.
- `tests/boot/run.sh menu [eset]`: a menü valódi GRUB-ban, képek a `/var/tmp/aevum-boot-test/pictures` mappában.
- `tests/boot/run.sh system [lépés]`: valódi Arch mentésekkel, asztal helyett logind-munkamenettel: elrontott kernel, indulás mentésből,
  visszaállítás, visszavonás, régi rendszer az új menü mellett, áramszünet csere közben, visszaút, kikapcsolás.
- `tests/boot/run.sh system packages`: a kiadott `aevum-backup` frissítése az újra, indulás, majd az eltávolítása.
- `tests/boot/run.sh install`: az `install-boot-menu.sh`, ideiglenes mappákkal.

A felhasználó a VMware-ben kipróbálta (2026-12-25, a próbatelepítővel): első és rejtett indulás, Esc, hibás indulás utáni menü.
**Nincs kipróbálva:** valódi Windows és BitLocker, valódi alaplap (Fast Boot, USB-billentyűzet), teljes friss telepítés az új menüvel.
