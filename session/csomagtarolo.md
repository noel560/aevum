# Saját csomagtároló – terv

**Jóváhagyva** (2026-12-23). A `mentes.md` 7. szakasza. Minden szakasza (7a–7e) kész.

## Döntések

- Az egész Aevum **nyílt forráskódú** (GPL-3.0-or-later). Egyetlen nyilvános repó van (`noel560/aevum`), a csomagok ennek a
  **Releases** részében. Külön `aevum-repo` nincs.
- A fordítás ugyanitt, GitHub Actionsben fut (nyilvános repónál ingyenes).
- **Kézi jóváhagyás** kell minden KWin-, Qt-, Plasma- és saját kiadás előtt. A többi sikeres próba után magától kimegy.
- **A kulcsot a felhasználó hozza létre** a saját termináljában, szkripttel. A jelszavát az ügynök nem kéri, a titkos
  kulcsot nem olvassa.

## Hogyan jut el egy frissítés a gépre

A gépek a csomaglistákat (`core`, `extra`, `multilib` és a sajátunk) **tőlünk** kapják, magukat az Arch-csomagokat az Arch
tükreiről. Így új KWint vagy Qt-t csak a hozzá fordított csomagjainkkal együtt látnak meg.

```
[extra]
SigLevel = PackageRequired DatabaseNever
CacheServer = <Arch-tükör>/$repo/os/$arch                            # csak csomag, lista soha
CacheServer = https://archive.archlinux.org/packages/.all             # amit a tükrök már töröltek
Server = https://github.com/noel560/aevum/releases/latest/download    # a lista, a mi kiadásunkból
```

A teljes beállítás a `packaging/repositories.conf`: ezt használja a próba, és ezt telepíti az átállás (lásd „Átállás a csomagokra”).

1. Napi időzített futás: változott-e az Arch.
2. A KWinhez és a Qt-hoz kötött részek újrafordítása.
3. Próba üres rendszeren: kérdés nélkül települ-e az előző kiadásról, elindul-e a shell, betöltődnek-e az effektek.
4. Aláírás, majd **új kiadás** az összes saját csomaggal és a listákkal: a `latest` egyszerre vált át mindent.
5. Hiba esetén nincs kiadás, a gépek a régi állapotnál maradnak.

Második védelem: a csomagjaink pontos KWin-, kdecoration- és Qt-verziótól függnek. A csere- és ütközéskérdéseket a 3.
lépés találja meg; itt döntjük el őket előre.

Kipróbálva eldobható pacman-gyökérben (pacman 7.1): lista a GitHub `releases/latest/download` címéről; régebbi listával a
tükrökről már törölt KWin az archívumból. Az aláírt saját listák és csomagok letöltése az éles kiadásból is működik.
A fenti három sor együtt is, egy hónappal korábbi listával.

Az archívum azért `CacheServer`, mert egy `Server`-t a pacman három hiányzó fájl után a frissítés végéig kihagy: ha a tükrökről
eltűnt csomagokat a GitHubon is keresné, a saját csomagjaink sem jönnének le. A `CacheServer`-nél a hiányzó fájl nem számít hibának.

**Az ISO-k is a Releases-be kerülnek:** azokat mindig `--latest=false`-szal kell kiadni, különben a `latest` az ISO-ra
mutatna, és minden gép frissítése leállna.

**Kiadást törölni nem szabad:** a pacman a gépen lévőnél régebbi listát nem tölt le, az aláírását viszont igen, így a kettő nem
egyezne, és a gép a következő újabb kiadásig nem frissülne. Rossz kiadás után újat kell kiadni.

## Csomagok

| Csomag | Tartalma |
|---|---|
| `aevum-shell` | shell, segédek, munkamenet, fordítások |
| `aevum-effects` | glass, telítettség, ablakkeret |
| `quickshell` | a mostani Qt-hoz fordítva |
| `aevum-theme` | ikonok, kurzor, zárképernyő, bejelentkező |
| `aevum-backup` | mentés, visszaállítás, frissítő segéd, indítómenü (GRUB) |
| `aevum-keyring` | a nyilvános kulcs |
| `aevum-desktop` | behúzza az összes többit |

### Hogyan készülnek

- **Egy fájllista van:** `session/files.sh`. Ebből telepít a fejlesztői telepítő (`/usr/local`) és ebből készül a csomag
  (`/usr`). Új fájlt csak ide kell felvenni; a futáshoz kellő csomagokat a `needs_shell` és a `needs_backup` listába.
- A forrásban minden útvonal `/usr/local`; a csomagoláskor a `packaging/common.sh` írja át őket a másolatban (QML-ben,
  Rustban, szkriptben is). Ha maradna fejlesztői útvonal, a csomagolás megáll.
- **Építés:** `packaging/build.sh [csomag…]`, jog nélkül. Kimenet: `~/.cache/aevum/packages/repo` (csomagok és egy aláíratlan
  tároló). A verzió a commitok számából jön (`0.1.r221`), az `aevum-effects`-é a KWinéből is (`0.1.r221.6.8.4.3`).
- Kiadott verziószámmal nem készülhet még egyszer más tartalmú csomag: a gépek gyorsítótárában lévő régi fájl ellenőrzőösszege
  nem egyezne, és a pacman „corrupted” hibával megállna. Commit nélküli újraépítésnél (új KWin-kiadás) a `pkgrel` nő.
- A `quickshell` az Arch csomagja újrafordítva; a kiadásszáma a Qt verziójából jön (`1.6120100` = 6.12.1).
  A forrás tarballját az upstream szerver kérésre állítja elő, és 2026-12-25-én másképp kezdte csomagolni (ugyanazok a
  fájlok, más felső mappanév és jogok), ezért az Arch összege nem egyezett. Ilyenkor a `session/build-quickshell.sh` a kiadás
  git tagjéből készíti el (`git archive --prefix=quickshell/`), ami bájtra a régi fájl. Az Arch összegét nem írjuk át.
- **Egyszer kell gépenként** (a csomag nem teszi meg magától): `/usr/lib/aevum/aevum-setup` (szolgáltatások, nyelvek, Flathub)
  és `/usr/lib/aevum/aevum-backup-setup` (mentés; Btrfs-felosztás nélkül nem csinál semmit). Később a telepítő futtatja őket.
- A bejelentkezőt az `aevum-desktop` kapcsolja be (`/usr/lib/sddm/sddm.conf.d/zz-aevum.conf`; a `default.conf` után kell
  következnie, mert az üresre állítja a témát).

### Fejlesztői mód

- A `sudo session/install-dev.sh` a csomagok mellett is használható: a `/usr/local` megelőzi a `/usr`-t. Közös helyen csak az
  ikonok, a kurzor, a bejelentkező témája és két `/etc`-fájl van, ezeket felülírja.
- A telepített fájlok listája a `/usr/local/share/aevum-dev/` mappában van. `sudo session/remove-dev.sh`: mindet kiveszi.
- Ha a gépen fejlesztői telepítés van, a csomagok **első** telepítése előtt ki kell venni, különben a pacman ütközést jelez.
  Ezt az átállító szkript megteszi.
- Ha az `aevum-backup` csomag fent van, az `install-dev.sh` a mentés és a frissítés segédeit is felteszi: a repóból futó shell
  mindent a `/usr/local` alatt keres. A polkit az azonos nevű szabályfájlból a `/usr/local` alattit használja.
- Az üveget, a telítettséget és a keretet csak akkor kell kézzel telepíteni, ha épp rajtuk dolgozunk. Ha a `/usr/local` alatti
  nem a mostani KWinhez készült, vagy nincs ott, a munkamenet a csomagét használja (`session/aevum-session`, `built_for`);
  ugyanígy a zárképernyőt.

## Kiadási napló

- A `CHANGES.txt` a felhasználóknak írt napló, bejegyzésenként egy `en:` és egy `hu:` sor, felül a legújabb.
- A verziót nem kell beírni: a `packaging/changes.sh` a `git blame` alapján adja, annak a commitnak a sorszámát, amelyik az `en:`
  sort hozta (ugyanaz a szám, mint a csomagok `0.1.r…` verziójában). Ezért a régi bejegyzést átírni nem szabad: újként jelenne meg.
- A `build.sh` ebből `aevum-changes.tsv`-t ír (`szám⇥angol⇥magyar`), a kiadás ezt is viszi. Ha nem épül saját csomag, a kiadott
  fájl megy tovább (`assemble.sh`).
- A gépen az `aevum-update check` tölti le az `[aevum]` tároló címéről, és a telepített és az új `aevum-shell` verzió közötti
  sorokat adja tovább (`change` sorok). A fájl nincs aláírva: csak szöveg, sima szövegként jelenik meg. Ha nem jön le, a
  keresés ugyanúgy sikerül, csak az ablak általános mondatot ír.
- A GitHub-kiadás szövege angolul ugyanebből készül (`packaging/notes.sh`): „What's new” az előző kiadás óta, alatta
  „Earlier changes” (legfeljebb 30 sor), így az ablak „All Changes” linkje mindig talál listát.

## Aláírás

- **Főkulcs:** csak a felhasználónál, a gépen kívül, két pendrive-on, jelszóval zárva. „Aevum packages” név van benne, e-mail nincs.
  Ujjlenyomat: `1F1F60D6019B211AA1B3F070836650248CF62E7B`.
- **Aláírókulcs** (alkulcs): GitHub-titok (`AEVUM_SIGNING_KEY`) a jóváhagyáshoz kötött `signing` környezetben, csak a `main`
  ágról. Csak az aláíró lépés látja, a fordító nem, és idegen pull request sem.
- A csomagok és a saját listánk alá vannak írva. A `core`, `extra`, `multilib` listából az megy ki, amelyikkel a csomagok készültek,
  aláírás nélkül (lásd „Napi figyelés”).
- **Egyik kulcs sem jár le:** a lejárt kulcs egyszerre állítaná meg minden gép frissítését. Kiszivárgásnál visszavonás van.

### A kulcs elkészítése (egyszer, a felhasználó)

`packaging/make-key.sh <pendrive 1> <pendrive 2>`; argumentum nélkül kiírja a csatlakoztatott meghajtókat. A kulcsok közben
csak memóriában vannak. A jelszót a gpg saját ablaka kéri. Beállítja a jóváhagyást, feltölti az aláírókulcsot, és a nyilvános
kulcsot a `packaging/aevum-keyring/` mappába teszi: ezt a három fájlt (`aevum.gpg`, `aevum-trusted`, `aevum-revoked`) kell
commitolni. Második kulcsot nem enged csinálni, mert a meglévő gépek nem fogadnák el.

### Fordítás és kiadás

Naponta magától fut (`.github/workflows/packages.yml`, 04:17 UTC). Kézzel: GitHub → Actions → **Packages** → **Run workflow**.

- **what:** `own` = saját kiadás abból, ami a repóban van; `watch` = ugyanaz, mint a napi futás.
- **Publish** nélkül csak fordít és próbál; az eredmény a futás oldalán, az **Artifacts** alatt letölthető. Kiadni csak a
  `main` ágról lehet, próbálni bármelyikről.
- A lépések: `look` (mi változott) → `build` (ha kell) → `test` → `publish-small`, vagy `ask` és `publish` (jóváhagyással) →
  `tell` (hibajegy). Az elutasított jóváhagyás is hibajegyet nyit, és a következő napi futás újra megkérdezi.
- A jóváhagyás: **Review deployments** → `signing` → **Approve and deploy**.
- A fordító gép üres Arch: ami a fordításhoz kell, annak a csomag `makedepends` sorában kell lennie
  (`packaging/build.sh --needs` írja ki).
- Amelyik csomag az előző kiadásban ugyanilyen verzióval már kiment, abból a régi fájl megy tovább.
- A kiadás vázlatként készül, és csak akkor lesz a legújabb, amikor minden fájlja fent van.
- A futtató gépen nincs videókártya: a `vgem` kernelmodul ad egy szoftverest, a KWin ezen fut.
- Aláírás után minden fájlt ellenőriz a repóban lévő nyilvános kulccsal, így rossz kulccsal nem mehet ki semmi.

Nyitott: az aláírókulcs cseréjéhez (visszavonás a főkulccsal) még nincs szkript.

## Napi figyelés (7c)

**Jóváhagyva** (2026-12-24).

| Mi változott | Mi történik |
|---|---|
| KWin, bármelyik `qt6-*` vagy a `plasma` csoport csomagja | újrafordítás, ha kell; próba; jóváhagyás |
| Más miatt kell újrafordítani saját csomagot (könyvtár új változata) | újrafordítás, próba, jóváhagyás |
| Saját kiadás | a felhasználó indítja; próba, jóváhagyás |
| Minden más | próba, utána magától kimegy |
| A pacman kérdezne, vagy a próba hibás | nem megy ki, értesítés |

- Az automatikus újrafordítás az **utoljára kiadott** kódból készül, nem a `main` elejéről: félkész munka nem mehet ki.
- Amíg egy frissítés jóváhagyásra vár, minden más is vár: a listák csak egyben adhatók ki. Az újabb futás leváltja a várakozót.
- **A `core`, `extra`, `multilib` listát nem írjuk alá** (az Arch sem teszi; a csomagjait igen). Így a kis frissítéshez nem kell
  az aláírókulcs: a saját csomagok és az `aevum.db` a régi aláírásukkal mennek tovább, a kulcs a jóváhagyás mögött marad.
  Jóváhagyás nélküli második kulcs azért nem jó, mert a pacman nem tud egy kulcsot a listákra korlátozni.
- Ára: aki a GitHub-fiókot feltöri, visszatarthatja a frissítéseket, vagy régi, az Arch által aláírt csomagot kínálhat.
- **Az `[aevum]` lista aláírása a gépeken kötelező** (`DatabaseRequired`); aláíratlan lista csak a másik háromnál fogadható el.
- A másik háromnál `DatabaseNever` kell, **nem `DatabaseOptional`**: azzal a pacman 7.1 egy korábbi, aláírt listáról a gépen
  maradt `.sig` miatt minden új, aláíratlan listát visszautasít, és `-Syy` sem segít. Semmit nem veszítünk vele: aki a listát
  ki tudná cserélni, az aláírást el is hagyhatná. Próba: `tests/release/signatures.sh`.
- Ha ugyanaz a kód újra készül, a `pkgrel` nő (`AEVUM_PKGREL`, a `packaging/look.sh` számolja).
- Műcommit és önmagát újraengedélyező időzítés nincs (a GitHub 60 nap tétlenség után állítja le). 45 nap commit nélkül
  hibajegy szól; a 7d-ben a gép is szóljon, ha régóta nem jött új lista.

### A szkriptek

| Fájl (`packaging/`) | Mit csinál |
|---|---|
| `look.sh` | letölti az utolsó kiadást és az Arch mostani listáit, megnézi, vár-e valami jóváhagyásra |
| `changes.py`, `libraries.sh` | mi változott, kell-e jóváhagyás, mit kell újrafordítani |
| `assemble.sh` | összerakja a következő kiadást: új listák, friss és változatlan csomagok |
| `verify.sh`, `sign.sh`, `release.sh` | ellenőrzés, aláírás, kiadás; kulcs nélkül csak teljesen aláírt mappát ad ki |
| `notify.sh` | hibajegyek: jóváhagyásra vár, elromlott, 45 napja nincs commit |

- A kiadás leírásának „Built from …” sora mondja meg, melyik kódból készült; a címke csak név.
- Kiadás csak akkor megy ki, ha azóta, amiből a próba indult, nem jelent meg másik.

### Próbák (`tests/release/`)

- `run.sh <régi kiadás> <új kiadás> <kimenet>`: üres rendszerbe teszi a régit, frissít az újra, és mindkettőnek elindítja a
  munkamenetét virtuális kijelzőn (effektek, keret, Fájlok, Terminál, Gépház, naplók, képernyőképek). Jog nélkül is fut.
- `signatures.sh`: mit fogad el a pacman a gépek beállításával. `scripts.sh`: a kiadó szkriptek hamis `gh`-val.
  `test_changes.py`: a döntés.
- `swap.sh <aevum-shell csomag> <kimenet>`: a futó asztal és a nyitott ablakok alatt cseréli ki a csomagot; semmi nem tölthet újra és
  nem állhat le, a fejlesztői shellnek viszont mentéskor újra kell töltenie. Az Aevumot futtató gép másolatában fut.
- Nem látja: valódi videókártya, indulás új kernellel, Btrfs-mentés, bejelentkezés, hang, wifi, alvás.

## Átállás a csomagokra (7d)

`sudo session/switch-to-packages.sh`, konzolról, az Aevumból kijelentkezve. Egy gépen egyszer kell.

1. **Felkészülés:** kulcs, listák, főpróba, helyellenőrzés, letöltés, mind egy másolaton (`/var/cache/aevum-switch`). A kulcs
   ujjlenyomatát egyezteti az ebben a fájlban lévővel.
2. **Mentés** (`Aevum packages`), és a GRUB listájának frissítése.
3. **Pacman:** a kulcs; a `[core]`, `[extra]`, `[multilib]` helyére `Include = /etc/pacman.d/aevum-repositories.conf` kerül, a többi
   beállítás marad (a régi fájl: `/etc/pacman.conf.before-aevum`). A régi listákat törli, a frissítő segéd másolatait is: a
   pacman csak a sajátjánál újabb listát fogad el, és az Archtól kapott újabb lehet a miénknél.
4. **A fejlesztői telepítés ki** (`remove-dev.sh`), 5. **a csomagok be**, 6. **beállítások és ellenőrzés**, `post` mentés.

- A 3. lépéstől a `/var/lib/aevum-switch` jelöli, hol tart. Újra elindítva onnan folytatja, internet nélkül is. Ha megáll,
  kiírja, mi van fent, mi nincs, és mit kell tenni; az `aevum-restore` egy példánya ott van a mappában arra az időre, amíg
  más nincs. Napló: `/var/log/aevum-switch.log`.
- Vissza: `sudo aevum-restore restore <sorszám>`; ez a pacman beállításait és a kulcsokat is visszaállítja.
- Próba: `tests/switch/run.sh` (egy hónappal korábbi Arch a fejlesztői telepítéssel, eldobható rendszerben). Valódi asztalon, régi
  KWinről: `tests/switch/old-machine.sh`, csak eldobható VM-állapotban, mert eldobható kulcsban is megbízik utána a gép.

### A frissítő segéd a mi listáinkkal

- **Régi lista:** ha a legfrissebb lista 14 napnál régebbi, a `check` egy `old <nap>` sort is ír, akkor is, ha a kiszolgáló nem
  érhető el; a shell hetente egyszer értesítést ad (`shell/Updates.qml`). Csak akkor, ha a magától letöltés be van kapcsolva, mert
  csak akkor néz utána valami a háttérben.
- **Közben megjelent új kiadás:** letöltési vagy aláírási hibánál egyszer magától újrakezdi, friss listákkal.
- **A csomag cseréje a futó shell alatt:** a `/usr/share`-ből futó shell nem figyeli a fájljait (`shell/shell.qml`), a régi kód fut
  tovább, ezért az `aevum-shell` is újraindítást kér (`tools/update/src/plan.rs`). Új belépési pont (`shell/*.qml`) is kapcsolja ki:
  `Quickshell.watchFiles = false`.
- A `rebuild effects` sor elmarad, ha az `aevum-effects` ugyanabban a frissítésben jön.

## Szakaszok

- [x] **7a.** *(kész, a felhasználó próbája sikerült)* Csomagok: a fájlok a `/usr/local` és a repó helyett a `/usr` alá, a fejlesztői mód megmarad. *Opus.*
- [x] **7b.** *(kész, az első kiadás ellenőrizve)* Kulcskészítő szkript, `aevum-keyring`, fordítás és aláírás Actionsben. *Opus.*
- [x] **7c.** *(kész, az első éles kiadás az új úton még hátravan)* Napi figyelés, automatikus próba, jóváhagyás. *Opus.*
- [x] **7d.** *(kész, a felhasználó VM-je átállt, a régi KWines próba sikerült)* A frissítő segéd és a VM átállítása; próba egy szándékosan régi KWinről. A `pacman.conf`-ban a `[core]`,
  `[extra]`, `[multilib]` alatt `SigLevel = PackageRequired DatabaseNever` (a régi `.sig` miatt nem `DatabaseOptional`), az `[aevum]` alatt
  `SigLevel = PackageRequired DatabaseRequired`; a kész fájl: `packaging/repositories.conf`. A gép szóljon, ha régóta nem jött új lista. *Opus.*
- [x] **7e.** *(kész, a felhasználó próbája hátravan)* A Frissítés oldal szövegei, dokumentáció. *Sonnet.*

## Kockázatok

| Kockázat | Mit teszünk |
|---|---|
| A glass nem fordul az új KWinnel, közben a biztonsági frissítések is várnak | vészkiadás glass nélkül |
| A próbagépen nincs valódi videókártya | a kinézetet a felhasználó nézi meg a jóváhagyás előtt |
| 60 nap tétlenség után a GitHub leállítja az időzített futást | 45 nap commit nélkül hibajegy; a 7d-ben a gép is szól |
| Nem elérhető GitHub vagy Arch-archívum | csak a frissítés késik; a tároló átköltöztethető |
| Ellopott GitHub-fiók | kétlépcsős belépés; az aláírókulcs a főkulccsal visszavonható |
