# Terv: telepítő és az első nyilvános ISO

**Állapot: jóváhagyva (2026-12-25), mind az öt javasolt válasszal és egy feltétellel (lásd „Döntések”).** Látványterv: `design/installer.html`. A mostani, kipróbált alap a
`session/install-arch.sh` (`docs/telepites-mentes.md`). Ez a terv váltotta le a korábbi „Telepítő: Calamares” döntést.

## 1. Calamares vagy saját?

**Javaslat: saját.** Egy ablak (QML, a többi saját app elemeiből) és egy rendszergazdai segéd (Rust, `tools/installer`).

| | Calamares | Saját |
| --- | --- | --- |
| Lemezválasztás | bármelyik lemezt felajánlja törlésre, és a Windows partícióját kisebbíti; a mi tiltásainkhoz a C++ partíciómoduljába kellene nyúlni | csak azt tudja, amit megengedünk |
| A mai felosztás, óra, mentés, GRUB, csomaglisták | alkötetet és csatolást tud, a többi saját modul lenne | az `install-arch.sh`-ban megvan, emulált gépen próbálva |
| Kinézet | saját stílus csak részben | ugyanaz, mint az üdvözlő |
| Karbantartás | nincs az Arch tárolóiban (csak AUR): nekünk kell fordítani, és Qt- vagy KPMcore-váltásnál újra | a saját csomagjainkkal együtt készül |
| Kiforrottság | **sok disztró használja, sok furcsa gépet látott** | **ezt nekünk kell próbákkal pótolni** |
| Titkosítás, RAID, LVM, BIOS, kézi felosztás | tud ilyet | az elsőben nincs |

A Calamares él és karbantartott (3.4.3, 2026 szeptember), nem ezért marad ki. A döntő ok a lemezválasztás: a legveszélyesebb rész az
övé lenne, és éppen azt kellene átírni. A saját megoldás ára, hogy a hibája is a miénk, ezért szándékosan keveset tud:

- csak UEFI és GPT;
- két mód: **egész lemez**, vagy **meglévő üres hely** a Windows mellett;
- nincs partíció-átméretezés, kézi felosztás, BIOS-os indítás.

## 2. A lépések

| # | Lépés | Megjegyzés |
| --- | --- | --- |
| 0 | A pendrive menüje | „Aevum telepítése” és „Biztonságos grafika” |
| 1 | Nyelv és időzóna | az időzóna a nyelvből jön, helymeghatározó szolgáltatást nem kérdez |
| 2 | Billentyűzet | a jelszó előtt kell |
| 3 | Internet | kábelnél kimarad; ha nincs driver a Wi-Fihez: telefon USB-n |
| 4 | Hely | lásd 3. rész; nincs előre kiválasztva semmi |
| 5 | Eszközök | lásd 4. rész; csak tájékoztat |
| 6 | Fiók | név, jelszó, gépnév, belépés jelszó nélkül (alapból ki) |
| 7 | Ellenőrzés | mi változik, mi marad; **csak innen indul írás** |
| 8 | Telepítés | az internet, a kulcs, a csomaglisták és a hely ellenőrzése még az első írás előtt |
| 9 | Kész | a Windows és a többi lemez változatlanságának ellenőrzése után |

- Az üdvözlő (`Wizard.qml`) a telepítő után a nyelvet, a billentyűzetet és a Wi-Fit kihagyja, ezek átkerülnek. A nyelvhez és a billentyűzethez az üdvözlőben ez
  már megvan: a telepítőnek a `/etc/aevum/installer.conf`-ot kell megírnia (`docs/nyelv-elso-inditas.md`).
- Belépés jelszó nélkül: a mentett jelszavak tárolóját is létre kell hozni (`aevum-wallet protect`), lásd `TODO.md` „Tervezett”.
- Két változat a látványtervben: **A, csak a telepítő (javasolt)**; B, kipróbálható asztal, benne a telepítő. A B később ráépíthető.

## 3. Lemezválasztás, hogy semmi ne törlődhessen véletlenül

### Mit ajánl fel

| Mit talál | Mit tehet a felhasználó |
| --- | --- |
| Üres lemez | választható |
| Lemez fájlokkal vagy másik Linuxszal | választható, de megmutatja, mi van rajta, és be kell írni: `TÖRLÖM A FÁJLOKAT` |
| Lemez, amin Windows, annak indítója, helyreállítója, BitLocker vagy nem olvasható windowsos partíció van | **egészben nem választható, felülbírálás nincs** |
| Ugyanilyen lemezen legalább 30 GB egybefüggő, partíció nélküli hely (60 GB ajánlott) | az üres hely választható, törlés nélkül |
| Windows lemeze üres hely nélkül | zárolt; leírja, hogyan kell a Windowsban helyet csinálni |
| Külső (USB) meghajtó | rejtve, külön kapcsolóval jön elő |
| A telepítő pendrive, csatolt vagy írásvédett lemez | nem jelenik meg |
| RAID, LVM, dinamikus lemez, Storage Spaces, MBR-es Windows | zárolt, az okkal együtt |

**A Windows partícióját a telepítő soha nem kisebbíti.** A Windows a sajátját BitLocker mellett is tudja zsugorítani (Disk Management →
Shrink Volume), a Linux a titkosítottat nem. Friss Windows 11-en a titkosítás gyakran magától be van kapcsolva.

### Egy lemezen a Windowszal
Az üres helyre két **új** partíció kerül: egy saját 1 GB-os EFI és az Aevum (Btrfs, a mostani alkötetekkel). A Windows EFI-partíciójához nem
nyúl: az gyakran csak 100 MB, és a mi menünk, illetve a tartalék indítófájl (`EFI/BOOT`) ott a Windowsét írná felül. Így egy mondatban
ellenőrizhető a szabály: **egyetlen meglévő partíció sem változik.**

### Biztosítékok
1. **Vizsgálat írás nélkül:** a mostani módszer (`blockdev --setro`, csak olvasható csatolás, naplólejátszás nélkül).
2. **Azonosítás** gyártó, méret, sorozatszám és a partíciós tábla lenyomata alapján, nem `sda` névvel. Indítás előtt újra összeveti; ha
   bármi más (például közben kihúztak valamit), megáll.
3. **Az ablak nem adhat meg útvonalat.** A segéd maga állítja össze a választható helyeket, az ablak csak ezek egyikének a sorszámát küldi
   vissza, és a segéd a tiltásokat az írás előtt újra ellenőrzi.
4. **Írásvédelem telepítés közben:** minden más lemez, és ugyanazon a lemezen minden meglévő partíció. Mérve hat csatolón (NVMe, SATA, virtio, SCSI,
   USB, SD-kártya): a kernel betartja, de magán a lemezen át a védett partíció is írható. Ezért a védelem nem erre az egyre épül.
5. **Partíciós tábla:** másolat a memóriába és a naplóba, csak hozzáfűzés, utána összevetés. Ha egy régi sor is változott, visszaírja és megáll.
6. **Régi, törölt partíció nyoma az üres helyen:** ha fájlrendszer kezdődik ott, figyelmeztet, és a szöveget is be kell írni.
7. **A gomb megnevezi a helyet** („Telepítés: Kingston A400, 240 GB”), Enterre nem indul.
8. **A végén ellenőrzés:** a tábla régi sorai és a Windows indítófájljai ugyanolyanok-e.

### Indítás és óra
- A firmware listájában az Aevum lesz az első, a Windows sora megmarad. Néhány gép ezt felülbírálja: a végén kiírja, melyik billentyűvel
  választható (`F12`, `F11`, `F8`).
- Két EFI-partíció egy lemezen szabályos, de **valódi gépeken még ki kell próbálni**, hogy a firmware-ek jól kezelik-e.
- Óra: a szkript most csak a **többi** lemezen keres Windowst; ezt a cél lemezére is ki kell terjeszteni.

### Secure Boot
Az első ISO csak **kikapcsolt** Secure Boottal indul. Ezt a telepítő nem tudja megmondani, mert el sem indul: a letöltési oldalra és a README-be
kell, elöl, a BitLocker-kulcs mentésével együtt. A bekapcsolt Secure Boothoz a Microsoft által aláírt indító (shim) és annak bírálata kell, ez
külön feladat.

## 4. Illesztőprogramok

A gép eszközeit a PCI- és USB-azonosítójuk alapján ismeri fel, nem a nevükből.

### Videókártya

| Kártya | Mit kap |
| --- | --- |
| Intel | a kernelben lévő driver, Mesa, `vulkan-intel`, videógyorsítás |
| AMD | a kernelben lévő driver, Mesa, `vulkan-radeon` |
| NVIDIA GTX 16, RTX 20 és újabb | `nvidia-open`, `nvidia-utils` (most 620-as ág, kb. 650 MB letöltés) |
| NVIDIA GTX 750, 900, 10 és Volta | 580-as ág a **saját csomagtárolónkból** (`nvidia-580xx-dkms`) |
| NVIDIA GTX 600, 700 (Kepler) és régebbi | marad a nyílt `nouveau`, és ezt előre megmondja |
| Laptop két kártyával | mindkét driver és `nvidia-prime`; az asztal a beépítettet használja |
| Virtuális gép | a hozzá való kiegészítő |

- **Melyik kártya melyik ágé:** a határ nem a név (a GTX 750 Maxwell, a többi 700-as Kepler), ezért az NVIDIA saját, gépi listájából készül a
  táblázat, és a próba ellenőrzi.
- **Kepler és régebbi:** a 470-es és korábbi driver nem tudja azt (GBM), amire a KWinnek szüksége van, és az NVIDIA már nem támogatja.
- **580-as ág:** az Arch kivette, az AUR-ban karbantartják (580.196, 2026-12-19). Nálunk a recept kerül a repóba, a driver nem. DKMS-sel a
  gépen fordul minden kernelhez. Hogy egy új kernel ne vigye el a képet, a kiadás próbája az új kernelhez is fordítsa le, és hiba esetén ne
  menjen ki. A licenc: lásd lent.
- **Az NVIDIA licence (megnézve az 580.196.11-es csomag saját `LICENSE` fájljában, 2026-12-25): terjeszthető**, az 1.1 d) pont szerint nyílt
  forráskódú kernelhez, ha a bináris fájlok változatlanok (a kicsomagolás megengedett), és minden címzett megkapja a licencet. Ezért a csomagban:
  - benne van a teljes `LICENSE`, és a csomag licencmezője nem GPL;
  - binárist nem javítunk (2.3); a kernelmodul forrásként kapott része javítható, a módosított fájlokban jelezni kell (2.5);
  - módosított fejlécfájl nem mehet ki (2.4).
  - Az engedély visszavonható, és nem jogász nézte meg. Kiadáskor az akkori verzió licencét újra össze kell vetni. A nem szabad csomagot a README is jelezze.
- **Ha a driver mégsem jó:** az első mentés a driver telepítése **előtt** készül, így a „Mentett állapotok” a nyílt driverrel indul.
- Ismert gond: a wiki szerint egyes RTX 30-as laptopokon a nyílt modul összeomolhat. Tartalék rájuk is az 580-as ág.

### Minden más
- **Wi-Fi, Bluetooth:** a teljes `linux-firmware` rajta van az ISO-n és a gépen. Néhány régi Broadcom-kártyához `broadcom-wl` kell: legyen az ISO-n is.
- **Hang:** `sof-firmware`, `alsa-ucm-conf`. **Processzor:** `intel-ucode` vagy `amd-ucode`.
- **Amihez nincs driver:** a képernyőn név szerint kiírja. „Minden hardver” nem ígérhető, az igen, hogy telepítés előtt kiderül.
- A felismerés külön modul legyen, mert a későbbi „GPU-csere észrevétele” (`TODO.md`, F. rész) is erre épül.

## 5. Az ISO

- `archiso`, a mi csomagtárolónkkal; KWin és a telepítő ablaka, bejelentkező nélkül.
- **Telepítés internetről (javasolt):** kb. 1,4 GB letöltés (mérve: 670 csomag, NVIDIA nélkül), rögtön a legfrissebb rendszer. A saját listáink
  miatt régi ISO-ról is összeillő csomagok jönnek. Internet nélkül viszont nem telepíthető.
- **Méret:** a GitHub egy fájlra 2 GiB-ot enged. A mostani Arch ISO 1,24 GiB, erre jön a KWin, a Qt és a shell. Ezért sem fér rá a
  rendszer még egyszer, csomagokban; az ISO méretét a készítő szkript ellenőrizze.
- Kiadás `--latest=false`-szal, különben minden gép frissítése leáll. Aláírás és ellenőrzőösszeg mellé.
- A Plasma munkamenet a döntés szerint nem kerül bele; ma az `install-arch.sh` még felteszi (`plasma-desktop`, `konsole`, `kate`), ki kell venni.

## 6. Szakaszok

1. **Segéd, csak olvasás** (*Opus*): lemezek és eszközök felismerése, a választható helyek listája. Nincs benne lemezre író kód. Leírás:
   `docs/telepito.md`.
2. **Segéd, írás** (*Opus*): egész lemez, majd az üres hely; a rendszer telepítése az `install-arch.sh` lépéseivel. Csak emulált gépen. **Kész**
   (2026-12-26), leírás és próbák: `docs/telepito.md`.
3. **NVIDIA-csomagok és driverek** (*Opus*).
4. **Az ablak** a jóváhagyott látványterv szerint (*Sonnet*), az üdvözlő rövidítése.
5. **ISO** és a kiadás útja (*Opus*).
6. **Próba valódi gépeken**, README képekkel (*felhasználó, Sonnet*).

### Próbák
- A `tests/install/run.sh disks` bővítése: a nem választott lemezek és a meglévő partíciók **egyetlen bitje sem változhat**, siker és hiba után sem.
- Külön esetek: két egyforma lemez, közben felcserélődő nevek, áramszünet a tábla írásakor, BitLocker, 100 MB-os EFI, törölt partíció nyoma,
  üres hely több darabban, tele GPT.
- A driverválasztás hamis PCI-listákkal. Valódi NVIDIA-kártyát, firmware-t és Windowst csak valódi gépen lehet.

### Ami az első nyilvános ISO előtt még nyitott (`TODO.md`)
A főkulcs tárolása, a mostani telepítő próbája a másik SSD-n és a további nyelvek. Az 1–5. szakasz mellettük is haladhat, a kiadás nem.

## 7. Az elsőből kimarad
Lemeztitkosítás, a Windows kisebbítése, Secure Boot, kézi felosztás, BIOS-os gépek, internet nélküli telepítés, meglévő Aevum javítása.

## 8. Döntések
**A felhasználó mind az ötöt a javasolt válasszal hagyta jóvá (2026-12-25).**

**Feltétel: a Windows melletti, egylemezes telepítés nem kerülhet nyilvános ISO-ba, amíg valódi gépen ki nem próbáltuk.** Ezért a segédben a
`beside` fordítási kapcsoló mögött van, alapból ki: nélküle az üres hely zárolt (`not-tried`). A próba-ISO bekapcsolva készül, a nyilvánosat
készítő szkript (5. szakasz) ellenőrizze, hogy ki van kapcsolva. Alapértelmezetté csak a felhasználó sikeres próbája és külön jóváhagyása után válhat.

1. Saját telepítő a Calamares helyett? (javasolt: igen)
2. A (csak a telepítő, javasolt) vagy B (kipróbálható asztal)?
3. Windows mellé egy lemezre már az elsőben, csak meglévő üres helyre? (javasolt: igen; a legtöbb laptopban egy lemez van)
4. Internetről települjön? (javasolt: igen)
5. Fájlokat tartalmazó adatlemez a szöveg beírásával törölhető legyen, vagy az is teljesen tiltott? (javasolt: törölhető, különben használt
   lemezre nem lehetne telepíteni)

## Források
[Arch: NVIDIA 590](https://archlinux.org/news/nvidia-590-driver-drops-pascal-support-main-packages-switch-to-open-kernel-modules/),
[Arch wiki: NVIDIA](https://wiki.archlinux.org/title/NVIDIA), [Calamares](https://codeberg.org/Calamares/calamares),
[GitHub: Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases),
[Windows 11 24H2 és BitLocker](https://www.tomshardware.com/software/windows/windows-11-24h2-will-enable-bitlocker-encryption-for-everyone-happens-on-both-clean-installs-and-reinstalls).
A csomagok mérete és verziója 2026-12-25-i.
