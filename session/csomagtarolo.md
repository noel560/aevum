# Saját csomagtároló – terv

**Jóváhagyva** (2026-12-23). A `mentes.md` 7. szakasza. A 7a, a 7b és a 7c szakasz kész, az első kiadás kint van.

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
Server = https://github.com/noel560/aevum/releases/latest/download    # a lista, a mi kiadásunkból
Server = https://archive.archlinux.org/packages/.all                  # amit a tükrök már töröltek
```

A teljes beállítás a `packaging/repositories.conf`: ezt használja a próba, és ezt telepíti majd a 7d.

1. Napi időzített futás: változott-e az Arch.
2. A KWinhez és a Qt-hoz kötött részek újrafordítása.
3. Próba üres rendszeren: kérdés nélkül települ-e az előző kiadásról, elindul-e a shell, betöltődnek-e az effektek.
4. Aláírás, majd **új kiadás** az összes saját csomaggal és a listákkal: a `latest` egyszerre vált át mindent.
5. Hiba esetén nincs kiadás, a gépek a régi állapotnál maradnak.

Második védelem: a csomagjaink pontos KWin-, kdecoration- és Qt-verziótól függnek. A csere- és ütközéskérdéseket a 3.
lépés találja meg; itt döntjük el őket előre.

Kipróbálva eldobható pacman-gyökérben (pacman 7.1): lista a GitHub `releases/latest/download` címéről; régebbi listával a
tükrökről már törölt KWin az archívumból. Az aláírt saját listák és csomagok letöltése az éles kiadásból is működik.
Nincs kipróbálva: a fenti három sor együtt.

**Az ISO-k is a Releases-be kerülnek:** azokat mindig `--latest=false`-szal kell kiadni, különben a `latest` az ISO-ra
mutatna, és minden gép frissítése leállna.

## Csomagok

| Csomag | Tartalma |
|---|---|
| `aevum-shell` | shell, segédek, munkamenet, fordítások |
| `aevum-effects` | glass, telítettség, ablakkeret |
| `quickshell` | a mostani Qt-hoz fordítva |
| `aevum-theme` | ikonok, kurzor, zárképernyő, bejelentkező |
| `aevum-backup` | mentés, visszaállítás, frissítő segéd |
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
- **Egyszer kell gépenként** (a csomag nem teszi meg magától): `/usr/lib/aevum/aevum-setup` (szolgáltatások, nyelvek, Flathub)
  és `/usr/lib/aevum/aevum-backup-setup` (mentés; Btrfs-felosztás nélkül nem csinál semmit). Később a telepítő futtatja őket.
- A bejelentkezőt az `aevum-desktop` kapcsolja be (`/usr/lib/sddm/sddm.conf.d/zz-aevum.conf`; a `default.conf` után kell
  következnie, mert az üresre állítja a témát).

### Fejlesztői mód

- A `sudo session/install-dev.sh` a csomagok mellett is használható: a `/usr/local` megelőzi a `/usr`-t. Közös helyen csak az
  ikonok, a kurzor, a bejelentkező témája és két `/etc`-fájl van, ezeket felülírja.
- A telepített fájlok listája a `/usr/local/share/aevum-dev/` mappában van. `sudo session/remove-dev.sh`: mindet kiveszi.
- Ha a gépen fejlesztői telepítés van, a csomagok **első** telepítése előtt ki kell venni, különben a pacman ütközést jelez.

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
- Nem látja: valódi videókártya, indulás új kernellel, Btrfs-mentés, bejelentkezés, hang, wifi, alvás.

## Szakaszok

- [x] **7a.** *(kész, a felhasználó próbája sikerült)* Csomagok: a fájlok a `/usr/local` és a repó helyett a `/usr` alá, a fejlesztői mód megmarad. *Opus.*
- [x] **7b.** *(kész, az első kiadás ellenőrizve)* Kulcskészítő szkript, `aevum-keyring`, fordítás és aláírás Actionsben. *Opus.*
- [x] **7c.** *(kész, az első éles kiadás az új úton még hátravan)* Napi figyelés, automatikus próba, jóváhagyás. *Opus.*
- [ ] **7d.** A frissítő segéd és a VM átállítása; próba egy szándékosan régi KWinről. A `pacman.conf`-ban a `[core]`,
  `[extra]`, `[multilib]` alatt `SigLevel = PackageRequired DatabaseNever` (a régi `.sig` miatt nem `DatabaseOptional`), az `[aevum]` alatt
  `SigLevel = PackageRequired DatabaseRequired`; a kész fájl: `packaging/repositories.conf`. A gép szóljon, ha régóta nem jött új lista. *Opus.*
- [ ] **7e.** A Frissítés oldal szövegei, dokumentáció. *Sonnet.*

## Kockázatok

| Kockázat | Mit teszünk |
|---|---|
| A glass nem fordul az új KWinnel, közben a biztonsági frissítések is várnak | vészkiadás glass nélkül |
| A próbagépen nincs valódi videókártya | a kinézetet a felhasználó nézi meg a jóváhagyás előtt |
| 60 nap tétlenség után a GitHub leállítja az időzített futást | 45 nap commit nélkül hibajegy; a 7d-ben a gép is szól |
| Nem elérhető GitHub vagy Arch-archívum | csak a frissítés késik; a tároló átköltöztethető |
| Ellopott GitHub-fiók | kétlépcsős belépés; az aláírókulcs a főkulccsal visszavonható |
