# Saját csomagtároló – terv

**Jóváhagyva** (2026-12-23). A `mentes.md` 7. szakasza. Még nincs belőle kész semmi.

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
CacheServer = <Arch-tükör>/$repo/os/$arch                            # csak csomag, lista soha
Server = https://github.com/noel560/aevum/releases/latest/download    # a mi, aláírt listánk
Server = https://archive.archlinux.org/packages/.all                  # amit a tükrök már töröltek
```

1. Napi időzített futás: változott-e az Arch.
2. A KWinhez és a Qt-hoz kötött részek újrafordítása.
3. Próba üres rendszeren: kérdés nélkül települ-e az előző kiadásról, elindul-e a shell, betöltődnek-e az effektek.
4. Aláírás, majd **új kiadás** az összes saját csomaggal és a listákkal: a `latest` egyszerre vált át mindent.
5. Hiba esetén nincs kiadás, a gépek a régi állapotnál maradnak.

Második védelem: a csomagjaink pontos KWin-, kdecoration- és Qt-verziótól függnek. A csere- és ütközéskérdéseket a 3.
lépés találja meg; itt döntjük el őket előre.

Kipróbálva eldobható pacman-gyökérben (pacman 7.1): lista a GitHub `releases/latest/download` címéről; régebbi listával a
tükrökről már törölt KWin az archívumból. Nincs kipróbálva: a saját listák aláírása és a fenti három sor együtt.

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

## Aláírás

- **Főkulcs:** csak a felhasználónál, a gépen kívül, két pendrive-on. „Aevum” név van benne.
- **Aláírókulcs** (alkulcs): GitHub-titokban, jóváhagyáshoz kötött környezetben (`environment`). Csak az aláíró lépés látja, a
  fordító nem, és idegen pull request sem.
- A csomagok és a listák is alá vannak írva.

## Szakaszok

- [ ] **7a.** Csomagok: a fájlok a `/usr/local` és a repó helyett a `/usr` alá, a fejlesztői mód megmarad. *Opus.*
- [ ] **7b.** Kulcskészítő szkript, `aevum-keyring`, fordítás és aláírás Actionsben. *Opus.*
- [ ] **7c.** Napi figyelés, automatikus próba, jóváhagyás. *Opus.*
- [ ] **7d.** A frissítő segéd és a VM átállítása; próba egy szándékosan régi KWinről. *Opus.*
- [ ] **7e.** A Frissítés oldal szövegei, dokumentáció. *Sonnet.*

## Kockázatok

| Kockázat | Mit teszünk |
|---|---|
| A glass nem fordul az új KWinnel, közben a biztonsági frissítések is várnak | vészkiadás glass nélkül |
| A próbagépen nincs valódi videókártya | a kinézetet a felhasználó nézi meg a jóváhagyás előtt |
| 60 nap tétlenség után a GitHub leállítja az időzített futást | a kiadás commitol is; a leállást figyelni kell |
| Nem elérhető GitHub vagy Arch-archívum | csak a frissítés késik; a tároló átköltöztethető |
| Ellopott GitHub-fiók | kétlépcsős belépés; az aláírókulcs a főkulccsal visszavonható |
