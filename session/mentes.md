# Frissítés, mentés és visszaállítás – terv

Ez még csak terv, semmi nincs belőle megvalósítva; a megvalósítás el van halasztva. A döntések a
fájl végén vannak.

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

**Snapper**, a `snap-pac` pacman hookjaival, saját felület nélküli eszközök.

- `snap-pac`: minden pacman-művelet előtt és után pillanatkép készül, a terminálból indítottaknál is.
- Megtartás: a rendszert érintő frissítések mentése `important` jelölést kap (`snap-pac`
  `important_packages`: kernel, systemd, KWin, Qt, a saját csomagjaink), ezekből a legutóbbi kettő
  marad (`NUMBER_LIMIT_IMPORTANT=2`). A sima appműveletek mentéseinek külön, kicsi kerete van, így
  nem szorítják ki a jó állapotot.
- Takarítás: `snapper-cleanup.timer`. Időzített (óránkénti) mentés nincs.
- A beállításfájlt a telepítő írja ki; a `snapper create-config` saját `.snapshots` alkötetet hozna
  létre a `@snapshots` helyett.
- A lista a Gépházban jelszó nélkül olvasható (`ALLOW_GROUPS`).
- Ha kevés a szabad hely, a Frissítés oldal el sem indítja a frissítést.

## Visszaállítás

A mentést a Snapper készíti és tartja nyilván, a visszaállítást viszont **nem a `snapper
rollback`** végzi: az az alapértelmezett alkötet átállítására épít (openSUSE-felosztás), nálunk
viszont az `fstab` és a GRUB `subvol=@`-ot ad meg, ezért a váltás hatástalan maradhat. Egy kis
saját segéd (`restore <sorszám>`, útvonalat nem fogad) a futó rendszer alól végzi el:

1. A Btrfs gyökerét (`subvolid=5`) ideiglenes mappába csatolja.
2. A Snapper-pillanatképből írható másolat készül `@uj` néven, benne a
   `/var/lib/pacman/db.lck` törlődik (a hook a zárolt állapotot menti).
3. `@` → `@elozo`, majd `@uj` → `@`. A két átnevezés az utolsó lépés, addig semmi nem változik.
4. Újraindítás.

Az `@elozo` a következő visszaállításig megmarad, tehát a visszaállítás is visszavonható.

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

1. Btrfs-es, UEFI-s VM a fenti felosztással.
2. Snapper és `snap-pac` beállítása, visszaállító segéd egységtesztekkel; próba: mentés, elrontás,
   visszaállítás.
3. GRUB-menü (`grub-btrfs`) és indulás pillanatképből.
4. Saját tároló a lefordított részekhez.
5. Frissítés oldal.
6. Ugyanez a felosztás a Calamares beállításában.

## Döntések

- Fejlesztés új, **UEFI + Btrfs** VM-ben.
- Indítóprogram: **GRUB + grub-btrfs**.
- Mentés: **Snapper** (`snap-pac`-kal), a visszaállítás kis saját segéddel.
- **Saját csomagtároló** lesz; a Frissítés oldal csak vele együtt kerül kiadásra.
