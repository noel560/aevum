# Az Aevum próbája valódi gépen, a Windows mellett

Az Aevum egy **külön SSD-re** kerül, a kész csomagokból. A többi lemezre a telepítő nem ír, **ha a megfelelőt választod ki**. A szürke dobozok parancsok:
soronként gépeld be, és a sor végén nyomj Entert. Fejlesztői VM-hez más útmutató van: `uj-vm.md`.

**A cél-SSD-ről minden törlődik.** Ami kell róla, előbb mentsd le.

## 1. Előkészület a Windowsban

1. **BitLocker-kulcs.** Nyisd meg: <https://account.microsoft.com/devices/recoverykey>. Ha van ott kulcs, írd fel papírra vagy
   mentsd a telefonodra. A Secure Boot kikapcsolása (3. lépés) után a Windows egyszer kérheti.
2. **Melyik SSD melyik?** Jobb kattintás a Start gombon → **Terminal (Admin)**:

   ```
   Get-Disk | Format-Table Number,FriendlyName,SerialNumber,BusType,Size,IsBoot,IsSystem
   ```

   - `IsBoot`: `True` ott, ahol a Windows van.
   - `IsSystem`: `True` ott, ahol a Windows **indítója** van. Ez néha a másik SSD.
   - `BusType`: hogyan csatlakozik (`SATA`, `NVMe`, `USB`). A Linuxban ez alapján is azonosítható.
   - A cél-SSD-nél **mindkettő `False`** legyen. Ha bármelyik `True`, állj meg, mert a törlése után a Windows nem indulna.

   Az adatlemeznél is mindkettő `False`, tehát ez a két oszlop nem különbözteti meg a céltól: a típus, a méret és a sorozatszám dönt.

   Fotózd le a telefonoddal, a telepítésnél ehhez hasonlítasz (a sorozatszám a Linuxban kicsit más alakú lehet).
3. **A pendrive.** Töltsd le az Arch telepítőlemezét (<https://archlinux.org/download/>, `archlinux-…-x86_64.iso`). Mindig friss
   ISO-t használj, régivel a csomagok aláírása hibát adhat.
   - **Ventoy-os pendrive-on:** csak másold rá az ISO fájlt, mást nem kell csinálni.
   - **Ventoy nélkül:** Rufus (<https://rufus.ie>): **Device** = a pendrive, **SELECT** = az ISO, **START**. Ha kérdezi: **Write in DD Image
     mode**. A pendrive törlődik.
4. **Teljes leállítás:** Start → a bekapcsológomb ikonja → a **Shift** nyomva tartásával **Shut down**.

## 2. A többi SSD védelme

A legbiztosabb: ami nincs a gépben, azt nem lehet letörölni. Ha megteheted, kapcsold ki a tápegységet, és vedd ki (vagy a BIOS-ban
kapcsold ki) azokat az SSD-ket, amikre nem telepítesz.

Ha bent maradnak:

- **A Windows lemezét a telepítő visszautasítja** (amin Windows, a Windows indítója, helyreállító partíció vagy BitLocker van), és
  nincs olyan válasz, amivel mégis törölné.
- **Az adatlemezt nem utasítja vissza, csak figyelmeztet**: megmutatja a méretét, a címkéjét, a foglalt helyet és néhány mappa nevét. Ha
  ott is továbbmész, **minden törlődik róla**, a rajta lévő mentés is. Amit nem bírsz elveszíteni, arról legyen másolat egy lecsatlakoztatott meghajtón.

## 3. BIOS

1. Bekapcsoláskor nyomkodd a **Del** vagy az **F2** billentyűt.
2. **Secure Boot → Disabled.** Az Arch telepítője és az Aevum nélküle indul csak el. A Windows is elindul így, de néhány csalásvédett
   játék nem.
3. Ha van benne **CSM** vagy **Legacy boot**: **Disabled**.
4. Mentés és kilépés (általában **F10**).
5. Bekapcsoláskor az indítómenü (**F12**, **F11** vagy **F8**), ott a pendrive **UEFI** kezdetű sora.
   - **Ventoy:** a listában válaszd ki az Arch ISO-t, Enter, majd **Boot in normal mode**. Ha így nem indul el, próbáld a
     **Boot in grub2 mode** sort.
6. Az Arch menüjében az első sor: **Arch Linux install medium**.

## 4. Telepítés

Fekete képernyő jön, a végén `root@archiso ~ #`. A legegyszerűbb a hálózati kábel. Wi-Fihez (a név és az eszköz neve lehet más):

```
iwctl station wlan0 connect "A HÁLÓZAT NEVE"
```

1. Magyar billentyűzet (az `y` itt még a Z billentyűn van), majd a telepítő letöltése és indítása:

   ```
   loadkeys hu
   curl -LO https://raw.githubusercontent.com/noel560/aevum/main/session/install-arch.sh
   bash install-arch.sh --packages
   ```

2. **A lemez.** Minden lemeznél kiírja a méretet, a típust, a csatlakozást (`sata`, `nvme`, `usb`) és a sorozatszámot. **Vesd össze a
   fotóval**, és csak azt a nevet írd be, amelyiknél mind egyezik. A SATA SSD neve `sd`-vel kezdődik (például `sda`), az NVMe SSD-é
   `nvme`-vel (például `nvme0n1`). A pendrive is szerepelhet a listában (`usb`): azt ne válaszd. A nevek indításonként
   felcserélődhetnek, ezért ne az előző alkalomra emlékezz. A méretet a Linux kisebb számmal írhatja ki (240 GB helyett körülbelül 224G).
3. Billentyűzet: `hu`, nyelv, felhasználónév, a gép neve, jelszó kétszer (gépelés közben nem látszik).
4. **Az utolsó ellenőrzés.** Megmutatja, melyik lemezt írja felül. Ha nem üres, azt is, mi van rajta. Windowsos adatpartíciónál a
   méretet, a címkét, a foglalt helyet és az első néhány mappa nevét is. **Abból, hogy mit kér, látszik, van-e rajta fájl:**
   - `TOROLD`: nem talált fájlt Windowsos partíción. Egy kiürített régi meghajtónál ez a várt, mellette ez áll: **üres (a Windows
     rejtett mappáin kívül nincs rajta semmi)**.
   - `TOROLD A FAJLOKAT`: **vannak rajta fájlok**, és felsorolja a neveket. Ha kiürített lemezt vártál, nyomj Entert: valószínűleg a másik
     lemezt választottad. Csak akkor írd be, ha a felsorolt nevek mindegyikéről tudod, hogy nem kell.

   Eddig semmi nem változott: **ha bármiben bizonytalan vagy, nyomj Entert**, és kezdd újra.
5. A lemez nevének beírása után indul a telepítés. Várd meg a „Kész.” feliratot, írd be: `reboot`, és húzd ki a pendrive-ot.

Ha „A telepítés megállt” feliratot látod, fotózd le a képernyőt.

## 5. Első indulás

1. Az indítómenüben az **Aevum** sor indítja, magától is elindul (a részletek: `docs/inditomenu.md`). Ha a gép egyenesen a Windowst indítja, az indítómenüben (F12, F11 vagy F8)
   válaszd az **Aevum** sort. Amit kivettél, az az első belépésig maradjon kint.
2. A bejelentkezőn a jobb felső sarokban az **Aevum** legyen kiválasztva, és lépj be. A mellette lévő
   billentyűzetjelző az első leütésig **US**-t mutathat, attól még a választott kiosztás él. Az üdvözlő végigvezet a beállításokon.
3. A Wi-Fi a felső sáv jobb szélén, a vezérlőközpontban van.

Ha az asztal nem indul el, próbáld a bejelentkezőn a **Plasma** munkamenetet, és nézd meg a 7. lépést.

## 6. A Windows mellette

1. Ha kivettél SSD-t: kapcsold ki a gépet, húzd ki a tápkábelt, és tedd vissza.
2. Bekapcsoláskor az indítómenüben (F12, F11 vagy F8) választasz: **Windows Boot Manager** vagy **Aevum**. A telepítés után az
   alapértelmezett valószínűleg az Aevum lett. Ha a Windows legyen az, a BIOS **Boot** oldalán tedd a **Windows Boot Manager** sort az
   első helyre. Ha az Aevum telepítésekor a Windows lemeze is a gépben volt,
   az Aevum indítómenüjében is van **Windows** sor; ha nem volt, az Aevum egy sikeres indulása után, a következő induláskor jelenik meg.
3. Indítsd el a Windowst is. Ha a BitLocker kulcsát kéri, írd be a felírtat.
4. Az órát a telepítő intézi: ha a gépben Windowst talál, „Windowst találtam a gépen” sort ír ki, és az alaplapi óra helyi
   időben marad, ahogy a Windows várja. Ha a Windows órája mégis elcsúszik (például a lemeze ki volt véve a telepítéskor):
   Gépház → **Date & time** → **Windows is on this computer too**, utána egyszer állítsd be jól az órát a Windowsban.
5. A Fájlokban ne nyisd meg a Windows meghajtóit és az adatlemezt. Ha jelszót kér hozzá: **Cancel**.

## 7. Hogyan jutnak vissza a hibák és a naplók

**Ha az Aevum elindul** (ez a legjobb): Claude Code a valódi gépen, ott közvetlenül olvassa a naplókat. Terminálban:

```
gh auth login
gh auth setup-git
git config --global user.name noel560
git config --global user.email "A GITHUB-FIÓKOD CÍME"
gh repo clone noel560/aevum ~/aevum
curl -fsSL https://claude.ai/install.sh | bash
```

Új Terminál-ablakban `cd ~/aevum`, majd `claude`. Írd meg, mit csináltál, és mit láttál.

**A naplók egy fájlban:**

```
~/aevum/session/aevum-logs
```

A saját mappádba tesz egy `aevum-logs-….tar.gz` fájlt, és a képernyőre kiírja a legutóbbi hibákat. Semmit nem küld el. **Nyilvános helyre ne
töltsd fel** (GitHubra se): gépnév, felhasználónév és hálózatok neve is lehet benne.

**Ha csak az asztal nem indul:** a bejelentkezőnél Ctrl+Alt+F3, lépj be a neveddel és a jelszavaddal. Itt is megy a fenti parancs.

**Ha semmi nem indul:** előbb próbáld az indítómenüben a **Mentett állapotok** (**Saved states**) sort; hibás indulás után magától ott van.
A többi visszaút: `docs/inditomenu.md`. Ha az sem megy, indítsd el a
telepítő pendrive-ot, és internettel:

```
loadkeys hu
curl -LO https://raw.githubusercontent.com/noel560/aevum/main/session/aevum-logs
bash aevum-logs --disk .
```

A képernyőn látszó hibákat fotózd le. A fájlt egy **másik** pendrive-ra így másolhatod (az `lsblk` listájában keresd meg, például `sdb1`):

```
lsblk
mount /dev/sdb1 /mnt
cp aevum-logs-*.tar.gz /mnt/
umount /mnt
```

## 8. Mit próbálj ki?

A teljes lista: `docs/valodi-gep-proba.md`. Ahol `sudo session/install-….sh` áll, azt hagyd ki: a csomagokkal minden fent van. Először ezek:

1. Wi-Fi, Bluetooth, hang, mikrofon.
2. Üveghatás és sebesség: indítópult, vezérlőközpont, Alt+Tab, videó teljes képernyőn.
3. Kijelző: felbontás, képfrissítés, méretezés, fényerő, két monitor.
4. Alvás és ébredés, zárolás, bekapcsológomb, újraindítás.
5. Gépház → **Update**: talál-e frissítést, készül-e mentés.

## Ha mégsem kell

A BIOS-ban tedd a **Windows Boot Manager** sort az első helyre, és kapcsold vissza a Secure Bootot. A cél-SSD-t a Windows **Disk
Management** ablakában törölheted; előtte ellenőrizd a típusát és a méretét.
