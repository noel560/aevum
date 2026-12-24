# Új VM lépésről lépésre

Fejlesztéshez, az Aevumot a repóból fordítva. Valódi gépre, a kész csomagokból: `valodi-gep.md`.

Az üres VM-től addig, hogy az Aevum fut rajta, a repó ott van, a `git push` megy, és a Claude Code használható.
A miértek: `mentes.md`. A szürke dobozok parancsok: soronként gépeld be, és a sor végén nyomj Entert.

**A régi VM-et ne töröld.** Tartalék marad, és a telepítőszkriptet is onnan másoljuk át.

## 1. Mit ments át a régi VM-ből?

A repóban minden Aevum-kód benne van. Ami **nincs** benne (2026-12-23-i állapot):

| Mi | Hol | Kell? |
|---|---|---|
| Négy háttérkép | `~/kepek` (27 MB) | igen, a 7. lépés átmásolja |
| Az Aevum beállításaid (rögzített appok, elrendezés, színek) | `~/.config/aevum` | ajánlott, a 7. lépés átmásolja |
| A Claude Code korábbi beszélgetései | `~/.claude/projects` (kb. 920 MB) | ha folytatni akarsz régit, a 7. lépés |
| A Codex beszélgetései | `~/.codex/sessions` (13 MB) | ha használod, a 7. lépés |
| Félretett git-változtatás („codex”, dec. 16.) | a repó `git stash`-e | nézd meg: lent |
| Egy régi elrendezésterv | `~/codex-layout.html` | valószínűleg nem, a végleges a `design/layout.html` |
| Firefox: könyvjelzők, mentett jelszavak | a Firefox profilja | ha fontos: Firefox → Settings → Sync a régi VM-ben |
| Mentett jelszavak (KWallet), GitHub- és Claude-belépés | – | nem, az újon újra be kell lépni |
| Discord és más Flatpak-appok, Spotify, VS Code | – | az újon újratelepíthetők, újra be kell lépni |
| Letöltések, Kuka, képernyőképek | `~/Downloads`, a Kukában egy 4 GB-os próbafájl | nem |

A **félretett változtatás** hat fájlt érint (benne az elrendezésterv egy korábbi változatát); azóta mindegyik továbbfejlődött a
repóban. Valószínűleg nem kell, de csak a régi VM-ben létezik. Megnézni ott: `git stash show -p`.

## 2. A régi VM előkészítése

A régi VM **fusson** a telepítés elején és a 7. lépésnél. Ha a gazdagép memóriája kevés a kettőhöz (kb. 24 GB alatt), a régit
állítsd le, és adj neki csak 4 GB-ot: **VM → Settings → Hardware → Memory**.

A régi VM-ben nyiss egy terminált:

```
ip -4 -br addr
```

A `192.168.` kezdetű szám (a `/` előtti rész) a **régi VM címe**. Írd fel; lent `RÉGICÍM` áll a helyén.

## 3. Az új VM a VMware-ben

1. Töltsd le a gazdagépre az Arch telepítőlemezét: <https://archlinux.org/download/>, az `archlinux-…-x86_64.iso` fájl.
2. **File → New Virtual Machine → Typical → Next**.
3. **Installer disc image file (iso)**: válaszd ki a letöltött fájlt, **Next**.
4. Guest operating system: **Linux**, Version: **Other Linux 6.x kernel 64-bit** (vagy a legújabb „Other Linux”), **Next**.
5. Név, például `Aevum`, **Next**.
6. Maximum disk size: **80 GB**, **Store virtual disk as a single file**, **Next**.
7. **Customize Hardware**: Memory **8192 MB**, Processors összesen **4** mag, Network Adapter **NAT**, Display alatt
   **Accelerate 3D graphics** bepipálva. **Close**, majd **Finish**. Ha a VM magától elindul, állítsd le.
8. **VM → Settings → Options → Advanced → Firmware type: UEFI**, az **Enable secure boot** maradjon üresen, **OK**. Ezt
   telepítés **előtt** kell beállítani.

## 4. Az alaprendszer telepítése

1. **Power on**, a menüben az első sor (Arch Linux install medium). Fekete képernyő jön, a végén `root@archiso ~ #`. A
   billentyűzet itt amerikai kiosztású. Magyar billentyűzetnél írd be elsőnek: `loadkeys hu` (az `y` itt még a Z billentyűn van).
2. Másold át a szkriptet a régi VM-ből (a `RÉGICÍM` helyére a felírt szám):

   ```
   scp aevum@RÉGICÍM:aevum/session/install-arch.sh .
   ```

   Az első kérdésre: `yes`. A jelszó a **régi** VM-beli jelszavad, gépelés közben nem látszik.
3. Indítsd el:

   ```
   bash install-arch.sh --base
   ```

4. Válaszolj a kérdésekre. Lemez: a nevét írd be (`sda` vagy `nvme0n1`, a szkript kiírja). Billentyűzet, nyelv.
   Felhasználónév: maradjon **`aevum`** (Enter), így a régi beállítások útvonalai is jók lesznek. Jelszó kétszer.
5. A végén megmutatja, melyik lemezt írja felül. **Új VM-nél ez áll ott: „A lemez üres.”** Ekkor írd be a lemez nevét. Ha
   azt írja, hogy a lemez **NEM ÜRES**, és nem számítottál rá, nyomj Entert: semmi nem változik, és nézd meg, jó VM-ben vagy-e.
6. Várd meg a „Kész.” feliratot, aztán:

   ```
   reboot
   ```

   Ha megint a telepítőlemez indulna: **VM → Settings → CD/DVD**, a **Connect at power on** pipát vedd ki, és indítsd újra a VM-et.
7. A bejelentkezőn a jelszavaddal lépj be a **Plasma** munkamenetbe. Ez még a KDE, az Aevum most jön.

## 5. GitHub és a repó

Az új VM-ben nyiss egy terminált (bal alul a menü → **Konsole**). Innentől a vágólap is megy a gazdagépről: a Konsole-ban
a beillesztés Ctrl+Shift+V.

```
gh auth login
```

A válaszok: **GitHub.com** → **HTTPS** → Authenticate Git with your GitHub credentials: **Yes** → **Login with a web browser**.
Írd fel a kapott kódot, nyomj Entert, a megnyíló Firefoxban lépj be, és írd be a kódot. Utána:

```
gh auth setup-git
git config --global user.name noel560
git config --global user.email "A GITHUB-FIÓKOD CÍME"
gh repo clone noel560/aevum ~/aevum
cd ~/aevum
```

Az e-mail-cím ugyanaz legyen, mint a régi VM-ben; ott ez írja ki: `git config --global user.email`.

A push próbája (üres próba, semmit nem küld fel):

```
git push --dry-run
```

Ha azt írja, `Everything up-to-date`, a push működik.

## 6. Az Aevum telepítése

```
session/setup-dev.sh
```

Elején a jelszavadat kéri, közben néha újra. Mindent lefordít, ez a gép erejétől függően hosszú lehet. Ha pirossal kiírja, hogy
„Itt állt meg”, a fölötte lévő sorokat küldd el nekem; javítás után ugyanez a parancs folytatja. A „Minden kész.” után:

```
reboot
```

A bejelentkezőn a jobb felső sarokban válaszd az **Aevum** munkamenetet, és lépj be.

**Ezután készíts pillanatképet a VMware-ben:** állítsd le a VM-et, **VM → Snapshot → Take Snapshot**, név: „Friss Aevum”.
A következő szakaszok próbái előtt erre lehet majd visszaállni.

## 7. A régi dolgok átmásolása

A régi VM fusson. Az új VM-ben, terminálban (a jelszó mindig a régi VM-é):

```
scp -r aevum@RÉGICÍM:kepek ~/
ssh aevum@RÉGICÍM "tar -C .config/aevum --exclude='kglobalshortcutsrc*' -c ." | tar -C ~/.config/aevum -x
```

A billentyűparancsok fájlja szándékosan marad ki: a munkamenet be- és kilépéskor cserélgeti, futás közben nem szabad felülírni.

Csak ha a régi beszélgetések is kellenek (a másodiknak előbb telepítve kell lennie a Codexnek):

```
mkdir -p ~/.claude
scp -r aevum@RÉGICÍM:.claude/projects ~/.claude/
scp -r aevum@RÉGICÍM:.codex/sessions ~/.codex/
```

Jelentkezz ki, majd vissza, hogy a beállítások életbe lépjenek.

## 8. Claude Code

```
curl -fsSL https://claude.ai/install.sh | bash
```

Nyiss új terminálablakot, majd:

```
cd ~/aevum
claude
```

A böngészőben lépj be. Régi beszélgetés folytatása (ha átmásoltad): `claude --resume`. Ha a `claude` parancsot a Konsole nem
találja: `echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc`, és új ablak; az Aevum Termináljában ez nem kell.

A Codex, ha használod: `sudo pacman -S openai-codex`, aztán `codex`.

## 9. Minden jó?

| Parancs az új VM-ben | Ezt kell látni |
|---|---|
| `ls /sys/firmware/efi` | fájlok listája, nem hibaüzenet |
| `findmnt -no FSTYPE,OPTIONS /` | `btrfs` és `subvol=/@` |
| `findmnt -no TARGET /boot` | semmi (nem külön partíció) |
| `git -C ~/aevum push --dry-run` | `Everything up-to-date` |

Ha mind jó, írd meg nekem az új VM-ben, a Claude Code-ban: „Az új VM kész, jöhet az 1. szakasz.”
