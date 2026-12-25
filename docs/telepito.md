# A telepítő segédje (`tools/installer`)

Terv, szakaszok és feltételek: `docs/terv-telepito.md`. Most csak az 1. szakasz van kész: **megnézi a gépet, telepíteni nem tud, és nincs
benne lemezre író kód.** Egyelőre egyik csomagba sem kerül bele (`packaging/aevum-shell/PKGBUILD` kihagyja).

- `aevum-installer disks` (rendszergazda): a lemezek, és hová kerülhet az Aevum. `aevum-installer devices`: az eszközök és a drivereik.
- `--lines`: ugyanez a telepítő ablakának, tabbal tagolva; a formátum a `main.rs` elején.

## Hogyan dönt
| Fájl | Mire való |
| --- | --- |
| `disks.rs` | lemezek a `/sys/block`-ból, `blkid -p` közvetlenül a lemezről (nem a udev régi adata), csak olvasható csatolás írásvédett eszközről, saját csatolási névtérben |
| `gpt.rs` | saját GPT-olvasó: üres helyek, és hogy a két példány ép és egyforma-e |
| `judge.rs` | **a szabályok, külön a beolvasástól**; semmit nem olvas, ezért minden eset egységteszttel próbálható |
| `hardware.rs` | PCI- és USB-azonosítók, driver és csomag |
| `nvidia-580.txt` | az 580-as ághoz tartozó kártyák, az NVIDIA `supported-gpus.json` fájljából (szabadon felhasználható, a módosítást jelezni kell) |

- Egy hely állapota: `empty`, `emptied` (volt rajta valami, fájl nincs), `files` (szöveggel kell megerősíteni), `locked` (nincs felülbírálás).
- **Kétség esetén zárol:** nem olvasható NTFS vagy FAT, több fájlrendszer nyoma egy helyen, sérült GPT, vagy ha a kernel mást lát, mint a tábla.
- Használatban lévő lemezbe nem néz bele. Használatban van, ha csatolt, swap, összetett tároló része, egy futó Btrfs tagja, vagy nem nyitható meg
  kizárólagosan.
- Üres hely a partíciók mellett: a legnagyobb egybefüggő rész, ép GPT-n, legalább 30 GB. Csak a `beside` fordítási kapcsolóval választható.
- `mark`: a lemez lenyomata (típus, sorozatszám, méret, az első és az utolsó 1 MiB). Telepítés előtt ezzel derül ki, ha közben más lett.

## Driverek
- NVIDIA: `1e02`-től `nvidia-open`; a listában lévők 580-as ág; a többi `nouveau`. A határ a 620.85.02-es driver listájából jön.
- **A 3. szakaszban ellenőrizni:** mely Broadcom-kártyákhoz jó a `broadcom-wl`; régi Intel-kártyákhoz az `intel-media-driver` helyett más kell-e; nagyon régi
  AMD-kártyák Vulkan nélkül.

## Próbák
- `cargo test -p aevum-installer`, és ugyanez `--features beside`-dal (a `tools/` mappában).
- `tests/install/run.sh look` (előtte `prepare`): emulált gép, az Arch ISO, 24 lemezkép, köztük valódi BitLocker-minták. Mindkét fordítással; a kernel
  számlálói szerint egyetlen szektor írás sem történhet, és a lemezképek bitre ugyanazok maradnak. A `disks.rs` vagy a `judge.rs` módosítása után kötelező.
