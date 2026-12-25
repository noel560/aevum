# Indítómenü (GRUB)

Az Aevum saját menüje a gép bekapcsolása után. A terv és a döntések: `docs/terv-bejelentkezo-grub.md`, a látványterv: `design/bootmenu.html`
(A változat). **Egyik csomagban és telepítőben sincs benne**; gépre csak a `session/install-boot-menu.sh --try` teszi.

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
jobb oldali Shift melletti billentyű (magyarul a `-`). Ha ez nem segít, `standard.cfg` helyett `grub.cfg.regi` (a próba előtti menü).

### 3. A gép el sem jut idáig: az Arch telepítőlemezéről
1. Indítsd a gépet az Arch ISO-ról (VMware-ben: **VM → Settings → CD/DVD**, pipa a **Connect at power on**-nál, majd **VM → Power →
   Power On to Firmware**, **Boot Manager**, és a CD/DVD sora), és várd meg a `root@archiso` sort.
2. `lsblk -f`: keresd meg a kb. 1 GB-os, `vfat` sort. A VM-ben ez a `sda1`, a valódi gépen a neve más. Windows mellett két `vfat` is lehet:
   az a jó, amelyikben a 4. lépés fájljai megvannak.
3. `mount /dev/sda1 /mnt`
4. `ls /mnt/grub`: itt kell lennie a `standard.cfg`-nek és a `grub.cfg.regi`-nek.
5. `cp /mnt/grub/grub.cfg.regi /mnt/grub/grub.cfg`
6. `rm /mnt/grub/aevum/enabled` (enélkül a következő sikeres indulás visszatenné az új menüt)
7. `umount /mnt`, majd `reboot`

### 4. VMware-ben: vissza a pillanatképre
**VM → Snapshot → Snapshot Manager**, a próba előtti pillanatkép, **Go To**. Minden visszaáll arra az időre, a fájljaid is.

### Ha megint van asztal
`sudo session/install-boot-menu.sh --off`: a GRUB szokásos menüje jön vissza, a próba minden fájlja törlődik.

## Hogyan működik
| Fájl | Mire való |
| --- | --- |
| `session/boot/aevum-boot-menu` | `enable`, `refresh`, `disable`: elkészíti, ellenőrzi és kicseréli a menüt |
| `session/boot/aevum-boot-ok` és a `.service` | a rendszerben fut; jelzi a menünek, hogy elindult az asztal, aztán frissíti a menüt |
| `session/build-boot-theme.sh` | a téma képei, ikonjai és betűi |
| `aevum-windows-boot entry` | a Windows száma a firmware-ben és a partíciója |
| `session/install-boot-menu.sh` | próba a csomagos gépen is, a csomagok fájljai nélkül |

Az ESP-n, az `/efi/grub` mappában: `grub.cfg` (a menü), `standard.cfg` (a `grub-mkconfig` menüje), `grub.cfg.elozo` (az eggyel korábbi),
`grub.cfg.regi` (a próba előtti, csak a `--try` készíti), `grub-btrfs.cfg` (a mentések listája, a régi helyén), és az `aevum/` mappa: `enabled`,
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

## Eltérések a tervtől
- A Windows sora akkor is látszik, ha a GRUB nem látja a lemezét (lásd fent); a közvetlen indítás ilyenkor `connectefi disk`-et is hív.
- Az „Aevum” bejegyzésből és a mentésekéből kimaradnak az `echo` sorok; a betöltő sorok szó szerintiek.
- A jelek nem a `grubenv`-ben, hanem az `aevum/env`-ben vannak.

## Buktatók
- Leálláskor a munkamenetek hatóköre és az `aevum-boot-ok` egyszerre záródik: hogy volt-e bejelentkező, azt futás közben kell megjegyezni.
- A `theme` változót a GRUB-ban üresen hagyni vagy üresen exportálni nem szabad: megáll, és hibát ír ki.
- A panel nem nő a listájával, ezért minden sorszámhoz külön témafájl van.

## Próbák
Rendszergazda nélkül, emulált gépen; előtte `tests/install/run.sh prepare`.
- `tests/boot/run.sh script`: a szkript hibás `grub-mkconfig`-gal, tele ESP-vel, csonka listával stb.
- `tests/boot/run.sh menu [eset]`: a menü valódi GRUB-ban, képek a `/var/tmp/aevum-boot-test/pictures` mappában.
- `tests/boot/run.sh system [lépés]`: valódi Arch mentésekkel, asztal helyett logind-munkamenettel: elrontott kernel, indulás mentésből,
  visszaállítás, visszavonás, régi rendszer az új menü mellett, áramszünet csere közben, visszaút, kikapcsolás.

**Nincs kipróbálva:** valódi Windows és BitLocker, valódi alaplap (Fast Boot, USB-billentyűzet), VMware.
