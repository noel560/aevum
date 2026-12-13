# Frissítés, mentés és visszaállítás – terv

Ez még csak terv, semmi nincs belőle megvalósítva.

## Cél

- Minden frissítés előtt automatikus mentés készül.
- Ha valami elromlik, egy kattintással vissza lehet állni, akkor is, ha az asztal nem indul el.
- A saját fájlokhoz a visszaállítás soha nem nyúl.

## Ami most hiányzik hozzá

A fejlesztői VM gyökere **ext4**, BIOS-os indítással. Pillanatkép csak Btrfs-en készíthető,
ezért a fejlesztéshez új VM (vagy újratelepítés) kell Btrfs-sel. Nem Btrfs-es gépen a
Frissítés oldal ne is jelenjen meg.

## Lemezfelosztás (a Calamares állítja be)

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

Saját, kis Rust segéd (`tools/snapshot`), rögzített parancsokkal: `create`, `list`,
`restore <azonosító>`, `delete <azonosító>`. Útvonalat nem fogad.

- Pacman hook (`PreTransaction`) hívja, így a terminálból indított frissítés és az
  alkalmazás-eltávolítás előtt is készül mentés. Rövid időn belüli műveletek egy mentést kapnak,
  hogy sok apró telepítés ne szorítsa ki a jó állapotot.
- Írásvédett pillanatkép az `@`-ról, mellette egy kis leíró (dátum, ok, frissített csomagok).
- A legutóbbi kettő marad meg, és külön a visszaállítás előtti állapot.
- Ha kevés a szabad hely, a frissítés el sem indul.

Snapper vagy Timeshift helyett saját segéd: a feladat kicsi, a Timeshift saját felületet hoz,
a Snapper visszaállítása pedig más felosztást vár.

## Visszaállítás

A futó rendszer alól is elvégezhető, a végén újraindítás kell:

1. A Btrfs gyökerét (`subvolid=5`) ideiglenes mappába csatolja.
2. A mentésből írható pillanatkép készül `@uj` néven, benne a `/var/lib/pacman/db.lck`
   törlődik (a hook a zárolt állapotot menti).
3. `@` → `@elozo`, majd `@uj` → `@`. A két átnevezés az utolsó lépés, addig semmi nem változik.
4. Újraindítás.

Az `@elozo` a következő mentésig megmarad, tehát a visszaállítás is visszavonható.

**Amire a megerősítő figyelmeztet:** a mentés óta telepített programok, rendszerbeállítások,
új fiókok, jelszócserék és mentett Wi-Fi-hálózatok is visszaállnak. A saját fájlok maradnak.

## Ha az asztal el sem indul

- GRUB + `grub-btrfs`: az indítómenüben „Mentett állapot” almenü a pillanatképekkel.
- Az írásvédett pillanatkép a `grub-btrfs-overlayfs` initramfs hookkal indul el.
- Ilyenkor a shell észreveszi, hogy mentésből indult, és felajánlja a végleges visszaállítást.
- A lépések TTY-ból is leírva ide kerülnek (mint a `bejelentkezo.md`).

## A Frissítés oldal

- **Keresés:** `checkupdates` (`pacman-contrib`), rendszerjog nélkül.
- **Telepítés:** megerősítés, majd a segéd külön systemd egységben futtatja a `pacman -Syu`-t,
  hogy a Gépház bezárása ne szakítsa félbe. Először az `archlinux-keyring` frissül. Ha a pacman
  kérdezne (ütközés, csere), nem találgat: megáll, és ezt kiírja.
- **Automatikus frissítés:** időzítő `checkupdates -d`-vel csak letölt, a telepítés előtt
  értesítést küld.
- **Ha valami elromlott:** a mentések listája, visszaállítás megerősítéssel.
- Újraindítást kér, ha a kernel, a systemd, a KWin vagy a Qt frissült.

## Előfeltétel: a lefordított részeink

A glass, a telítettség-effekt, az ablakkeret (és Qt-frissítés után a Quickshell) a KWin, illetve
a Qt adott verziójához fordul. Egy sima `pacman -Syu` ezért most elronthatja a kinézetet vagy az
asztalt. Mielőtt a Frissítés oldalt átlagember kezébe adjuk, ezek **pacman csomagok** legyenek
egy saját Aevum tárolóban, és a KWin/Qt frissítés csak a hozzájuk újrafordított csomagokkal
együtt érkezzen (saját, időzített tükör). A mentés a védőháló, nem a megoldás.

## Megvalósítás sorrendje

1. Btrfs-es VM a fenti felosztással.
2. `tools/snapshot` egységtesztekkel, pacman hook; próba: mentés, elrontás, visszaállítás.
3. GRUB-menü és indulás pillanatképből.
4. Frissítés oldal.
5. Saját tároló a lefordított részekhez.
6. Ugyanez a felosztás a Calamares beállításában.

## Eldöntendő

1. Új Btrfs-es VM a fejlesztéshez (UEFI-vel, ahogy a legtöbb mai gép indul) – rendben?
2. Indítóprogram: **GRUB + grub-btrfs** (javasolt, a mostani VM is GRUB-os) vagy Limine.
3. Mentés: **saját segéd** (javasolt) vagy Snapper.
4. A saját tároló a Frissítés oldal előtt készüljön el, vagy elég, ha a kiadás előtt?
   Javaslat: az oldal elkészülhet előbb, de kiadni csak a tárolóval együtt.
