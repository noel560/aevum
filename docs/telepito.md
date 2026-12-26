# A telepítő segédje (`tools/installer`)

Terv, szakaszok és feltételek: `docs/terv-telepito.md`. Az 1. (olvasás) és a 2. szakasz (írás) kész, az ablak még nincs meg. Egyelőre egyik
csomagba sem kerül bele (`packaging/aevum-shell/PKGBUILD` kihagyja).

- `aevum-installer disks` (rendszergazda): a lemezek, és hová kerülhet az Aevum. `aevum-installer devices`: az eszközök és a drivereik.
- `--lines`: ugyanez a telepítő ablakának, tabbal tagolva; a formátum a `main.rs` elején.
- `aevum-installer install` (rendszergazda): telepít. **Csak telepítőlemezről indított gépen fut** (`/run/archiso`), máshol azonnal megáll. A kérés a
  bemenetén jön (`request.rs`), útvonal és lemeznév nincs benne: csak a hely sorszáma és a megmutatott lista lenyomata (`seen`).

## Hogyan dönt
| Fájl | Mire való |
| --- | --- |
| `disks.rs` | lemezek a `/sys/block`-ból, `blkid -p` közvetlenül a lemezről (nem a udev régi adata), csak olvasható csatolás írásvédett eszközről, saját csatolási névtérben |
| `gpt.rs` | saját GPT-olvasó: üres helyek, és hogy a két példány ép és egyforma-e |
| `judge.rs` | **a szabályok, külön a beolvasástól**; semmit nem olvas, ezért minden eset egységteszttel próbálható |
| `hardware.rs` | PCI- és USB-azonosítók, driver és csomag |
| `request.rs` | a kérés ellenőrzése; a rossz felhasználónév (a foglalt is) még az írás előtt kiderül |
| `install.rs` | a telepítés sorrendje, és mi történik hiba után |
| `write.rs` | **minden, ami lemezre ír**: írásvédelem, partíciós tábla, visszaírás, ellenőrzés a végén |
| `system.rs` | csomagok, beállítások, GRUB, első mentés: az `install-arch.sh` lépései. A két csomaglista egyezését egységteszt nézi |
| `nvidia-580.txt` | az 580-as ághoz tartozó kártyák, az NVIDIA `supported-gpus.json` fájljából (szabadon felhasználható, a módosítást jelezni kell) |

- Egy hely állapota: `empty`, `emptied` (volt rajta valami, fájl nincs), `files` (szöveggel kell megerősíteni), `locked` (nincs felülbírálás).
- **Kétség esetén zárol:** nem olvasható NTFS vagy FAT, több fájlrendszer nyoma egy helyen, sérült GPT, vagy ha a kernel mást lát, mint a tábla.
- Használatban lévő lemezbe nem néz bele. Használatban van, ha csatolt, swap, összetett tároló része, egy futó Btrfs tagja, vagy nem nyitható meg
  kizárólagosan.
- Üres hely a partíciók mellett: a legnagyobb egybefüggő rész, ép GPT-n, legalább 30 GB. Csak a `beside` fordítási kapcsolóval választható.
- `mark`: a lemez lenyomata (csatlakozási hely, típus, sorozatszám, méret, az első és az utolsó 1 MiB). Telepítés előtt ezzel derül ki, ha közben más
  lett; a csatlakozási hely miatt két egyforma, felcserélődött nevű lemeznél is.

## Hogyan ír
1. Megnézi a lemezeket, és összeveti a kérés lenyomatával. Letölti a csomaglistákat, és ellenőrzi a kulcsot. **Utána újra megnéz mindent**, és csak
   akkor megy tovább, ha a lista bitre ugyanaz.
2. Minden más lemez, és az üres helyre telepítésnél a lemez minden meglévő partíciója írásvédett lesz a kernelben. Használatban lévő lemezhez nem nyúl.
3. A céllemezt lefoglalja (`O_EXCL` és `flock`, így a udev sem olvassa újra), és a lenyomatát a megnyitott lemezen újra ellenőrzi.
4. Partíciós tábla: saját GPT-író (`gpt.rs`). Üres hely mellett csak üres sorokat tölt ki, előbb a lemez végén lévő másolatban, utána az elején lévőben,
   így áramszünetkor az egyik mindig ép. A `Target::put` a tábla két példányán kívül máshová nem enged írni. A kernel csak a két új
   partíciót kapja meg (`addpart`): a tábla újraolvasása levenné a többiről az írásvédelmet.
   A zár alatt a udev adatai elavultak lehetnek, ezért a `mount` mindig megkapja a fájlrendszer típusát (nélküle egy volt NTFS-lemezen elbukott).
5. A csatolások saját névtérben vannak, a gép többi része nem látja őket, és a segéddel együtt megszűnnek.
6. A végén ellenőrzi: a kernel számlálói szerint a védett lemezekre és partíciókra egy szektor sem ment, a tábla régi sorai ugyanazok, a Windows
   indítópartíciójának tartalma ugyanaz.

- **Hiba után** az üres helyre telepítésnél az új partíciókat elveszi, a régi táblát bitre visszaírja, és a firmware listájából is törli a sorát. Egész lemeznél a
  lemez üresen marad, újra lehet kezdeni. Ha a segédet közben megölik (vagy elmegy az áram), az új partíciók ott maradnak; a régiek sértetlenek.
- Leállítási kérésre (bezárt ablak) az írás megkezdése után nem hallgat: a félbehagyott rendszer rosszabb.
- Üres helynél a kernel `systemd.gpt_auto=0`-t kap, hogy a systemd ne kapcsolja be magától a mellette lévő Linux swap partícióját.
- Az Aevum kulcsa és a tárolók listája (`packaging/`) a programba fordítva van benne: kulcscserénél új ISO kell.
- Napló: `/run/aevum-install.log`, siker után `/var/log/aevum-install.log`. Benne van a régi partíciós tábla is; a jelszó nincs.
- **Nincs még benne** (későbbi szakaszok): NVIDIA- és Broadcom-driver (a `drivers` kihagyja), belépés jelszó nélkül, a Wi-Fi átvitele, a Plasma elhagyása a
  csomaglistából. A `grub-install` egy másik lemezen lévő Aevum azonos nevű firmware-sorát lecseréli.

## Driverek
- NVIDIA: `1e02`-től `nvidia-open`; a listában lévők 580-as ág; a többi `nouveau`. A határ a 620.85.02-es driver listájából jön.
- **A 3. szakaszban ellenőrizni:** mely Broadcom-kártyákhoz jó a `broadcom-wl`; régi Intel-kártyákhoz az `intel-media-driver` helyett más kell-e; nagyon régi
  AMD-kártyák Vulkan nélkül.

## Próbák
- `cargo test -p aevum-installer`, és ugyanez `--features beside`-dal (a `tools/` mappában).
- Írás, emulált gépen (`tests/install/run.sh`, előtte `prepare` és `layouts`). A `disks.rs`, `gpt.rs`, `judge.rs`, `write.rs` vagy `install.rs` módosítása
  után a `faults` kötelező. Egymás mellett is futhatnak:
  - `faults`: zárolt helyek, rossz lenyomat, nincs internet, két egyforma lemez felcserélt névvel, közben kihúzott lemez; hiba a tábla, a formázás
    és a csomagok közben (512 és 4096 bájtos szektorral is), leállítási kérés, `kill -9`, szándékos írás egy másik lemezre.
  - `whole`, `beside`: teljes telepítés egy üres lemezre, illetve egy BitLockeres Windows mellé, 100 MB-os EFI-partícióval; utána `boot whole`, `boot beside`.
  - `protect`: a kernel betartja-e az írásvédelmet NVMe, SATA, virtio, SCSI, USB és SD-kártya esetén.
  - `written.py`: a gazdagépen fut. A QEMU minden írást naplóz (`blklogwrites`), ebből nézi, hogy egyik sem esett-e tiltott helyre (azonos tartalommal
    sem; csak a lemez első és utolsó 1 MiB-jánál engedi meg, ahol a tábla van), és a tábla írásának minden lehetséges félbeszakadásánál megvan-e egy ép másolat a régi partíciókkal.
- `tests/install/run.sh look` (előtte `prepare`): emulált gép, az Arch ISO, 24 lemezkép, köztük valódi BitLocker-minták. Mindkét fordítással; a kernel
  számlálói szerint egyetlen szektor írás sem történhet, és a lemezképek bitre ugyanazok maradnak. A `disks.rs` vagy a `judge.rs` módosítása után kötelező.
