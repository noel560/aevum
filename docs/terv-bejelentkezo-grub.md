# Terv: üveg a bejelentkezőn, saját GRUB-menü

**Állapot: jóváhagyva a javasolt válaszokkal. A bejelentkező és a zárképernyő kész
(`docs/zar-bejelentkezo.md`), a zárképernyő a felhasználó megnézésére vár. A GRUB-menü kész, a felhasználó a VM-ben
kipróbálta, az `aevum-backup` csomag része; hogyan működik és miben tér el a tervtől: `docs/inditomenu.md`.** Látványterv: `design/loginglass.html`, `design/bootmenu.html`.

## 1. Üveg a bejelentkezőn (*Opus*)

### Miért nem elég bekapcsolni a KWin-effektet
A KWin csak azt mossa el, ami egy ablak **mögött** van. A bejelentkező egyetlen ablak, a háttérkép is benne van, mögötte nincs semmi. Az
effekthez külön háttérablak kellene egy másik folyamatból, és a mezők régióját is be kellene jelenteni, amire az SDDM-témának nincs eszköze.
További hátrányok: a plugin egy adott KWin-verzióhoz van fordítva, a hibája a belépést vinné el; az Xorgos tartalékban és a zárképernyőn nem
lenne üveg.

### Megoldás
Az üveget a téma maga rajzolja a saját háttérképéből, ahogy az ablakon belüli párbeszédek (`shell/DialogSheet.qml`).

1. `theme/common/ScreenGlass.qml` és `screenglass.frag`: a `ScreenShade` kész képéből egyszer készül egy fél méretű, elmosott másolat,
   minden üvegelem ebből vesz mintát. A lencsesáv, a sarokfény és a körvonal a `liquid-material.patch` függvényei (GPL-3, a fejléccel).
2. `PasswordField`, `CircleButton`, `Pill` és a munkamenet-menü háttere erre cserélődik. Hely, méret, billentyűk, fókusz nem változik.
3. Tónus pontonként, legalább 4,5:1-ig, mint a `sheet.frag` `bound`-ja. Kell, mert a beépített világos háttérkép fényes részeit a
   `shade.frag` nem fogja vissza (`limit` csak saját képnél van).
4. Az egyszínű felület alatta marad, amíg az árnyaló be nem töltött (`ShaderEffect.status`), és szoftveres rajzolásnál végleg.
5. A zárképernyő ugyanezeket az elemeket használja, ezért vele együtt változik; a Gépház előnézete is kövesse.

### Kockázat
| Mi történhet | Mekkora | Mit teszünk |
| --- | --- | --- |
| Hibás QML: a téma nem töltődik be | súlyos, de nem zár ki | az SDDM a beépített bejelentkezőjét mutatja; konzolos visszaút: `session/bejelentkezo.md` |
| Az árnyaló egy videokártyán nem megy | közepes | a 4. pont: a mező és a szöveg az árnyaló nélkül is látszik |
| Ugyanez a **zárképernyőn** | súlyosabb: nyitott munka van mögötte | előbb a bejelentkező, a zárképernyő csak annak sikeres próbája után |
| Lassabb első kép gyenge gépen vagy VM-ben | kicsi | mérni előtte-utána; az elmosás egyszer készül, nem képkockánként |
| Nem pont olyan, mint az asztal üvege | biztos, kicsi | más rajzoló, ugyanazok a képletek; képpel összevetni |

### Próba
Előnézet és emulált gép valódi SDDM-mel: belépés, rossz jelszó, több felhasználó, menü, két kijelző, Xorgos tartalék, szándékosan elrontott
árnyaló, szoftveres rajzolás; kontrasztmérés négy háttéren. A zárképernyő: `session/lock-proba.sh`. Valódi videokártyán csak a felhasználó.

## 2. Saját GRUB-menü (*Opus*)

### Hogyan viselkedjen
- **Windows nélkül:** nincs menü, 3 másodperc sötét kép, aztán indul. Az Esc megnyitja.
- **Windows mellett:** „Aevum”, „Windows”, „További lehetőségek”, 5 másodperccel. A harmadik sor kell: a GRUB csak a listában lévő sort tudja
  elindítani, láthatatlan sor nincs. Ez eltér a `TODO.md` „csak az Aevum és a Windows látszik” mondatától.
- **Ha az előző indulás nem jutott el az asztalig:** a menü magától megjelenik, benne rögtön a „Mentett állapotok”, 30 másodperccel.
- **További lehetőségek:** Mentett állapotok, Windows közvetlen indítása, Részletes menü (a mai menü, változatlanul), a gép beállításai (UEFI).

### Felépítés
1. A mai `grub-mkconfig` kimenete külön fájlba kerül (`/efi/grub/standard.cfg`): ez a „Részletes menü”.
2. A saját `grub.cfg` rövid és állandó. Az első sora a `standard.cfg` „Aevum” bejegyzése **szó szerint**, mert az `aevum-restore` az első
   `linux` sorból tudja, milyen fájlok kellenek az induláshoz (`tools/restore/src/backup.rs`, `first_entry`).
3. **Mentett állapotok:** továbbra is a `grub-btrfs` készíti, az `aevum-backup-menu` csak a feliratokat írja át, és a kernel sorát emeli ki,
   hogy egy Enter elég legyen. Az indító sorok nem változnak (a shell és az `aevum-restore` ezekből ismeri fel a mentést). A fájl neve is marad
   (`grub-btrfs.cfg`): ha egy visszaállított régi rendszer írja újra, a régi formájú, de érvényes lista kerül oda.
4. **Windows:** `bootnext`, vagyis a firmware indítja közvetlenül, mint a „Restart to Windows”; így a BitLocker várhatóan nem kér kulcsot. A
   sor csak akkor látszik, ha a Windows indítófájlja megvan. Ha a `bootnext` hibázik, közvetlen indítás jön (`chainloader`).
   - A bejegyzés számát minden sikeres induláskor frissíteni kell (`tools/windows-boot` már megtalálja). Elavult számmal a gép visszatér a
     menübe vagy mást indít; erre való a „Windows közvetlen indítása”.
5. **Rejtés csak bizonyíték után:** a GRUB induláskor jelet ír a `grubenv`-be, a rendszer az asztal elkészültekor törli. Amíg ez egyszer oda-vissza
   nem működött, a menü látszik. Mentésből indulva a jel nem törlődik.
   - Kész az asztal: Aevumban az `aevum-shell-ready`, más munkamenetben fél perc futás. Belépés nélküli, szabályos leállítás nem hiba.
6. **Csere biztonságosan:** új fájl, `grub-script-check`, a régi megmarad (`grub.cfg.elozo`), csak utána csere. Visszaút egy paranccsal a mai
   menüre, és leírás az Arch ISO-ról is. A `grub-install` nem fut újra. Ha hiányzik az `efibootnext.mod` (régi GRUB az ESP-n), a Windows
   közvetlenül indul.
7. A téma képe, betűi (Inter) és ikonjai a csomagban készülnek. 1920×1080-at kér. A már telepített gépek a csomag frissítésekor kapják meg.

### Kockázat
| Mi történhet | Mekkora | Mit teszünk |
| --- | --- | --- |
| Hibás `grub.cfg`: a gép nem indul | **a legsúlyosabb**: az asztalról nem javítható, a mentés sem segít, mert a menü az ESP-n van | a 6. pont; a felhasználónál előbb VMware-pillanatkép, a valódi gépen kéznél az Arch ISO |
| Rejtett menü, és baj van | súlyos | a menü magától megjelenik; az Esc néhány gépen („Fast Boot”, USB-billentyűzet) nem ér el a GRUB-ig, ezért nem erre építünk |
| A mentett állapotok listája elromlik | súlyos | az eredeti lista marad a kiindulás; ha az átírás nem sikerül, az eredeti kerül ki; a „Részletes menü” is eléri |
| A Windows sora rossz számot indít | közepes, a Windows nem sérül | 4. pont; a Windows lemezére semmi nem ír, a BIOS indítómenüje is megmarad |
| A gép firmware-e nem engedi a GRUB-nak az írást | kicsi | 5. pont: ilyenkor a menü sosem rejtőzik el |
| Téves „nem indult el” (áramszünet) | kicsi | csak a menü látszik 30 másodpercig, aztán indul |
| Téma nem tölthető, furcsa felbontás | kicsi | szöveges menü, ugyanazokkal a sorokkal |

### Amit a prototípus már megmutatott
Eldobható prototípus, QEMU, OVMF, GRUB 2.16, hamis kernel és hamis Windows:
- a téma ékezetekkel megy 1920×1080-on és 1280×800-on; hiányzó témánál szöveges menü jön;
- a rejtett menü magától indul, az Esc előhozza; a `grubenv` írása FAT-on megy; a be nem fejezett indulás után a menü látszik;
- `bootnext` jó számmal a „Windowst” indítja, nem létező számmal a tartalék út indítja, más lemez számával visszajön a menü;
- hibás kiegészítő fájl (`source`) nem viszi el a menüt.

A többit a kész menün a `tests/boot` próbálja. **Nincs kipróbálva:** valódi Windows és BitLocker, valódi alaplap.

### Próba élesítés előtt
`tests/install/run.sh` rendszerén: Windows-sor megjelenik és eltűnik; elrontott kernel, indulás mentésből, visszaállítás, visszavonás; régi
rendszer visszaállítása az új menü mellett; áramszünet csere közben; `aevum-restore` tesztjei. Utána a felhasználó VM-je, végül a valódi gép.

## Sorrend
1. Bejelentkező (*Opus*), a felhasználó próbája. 2. Zárképernyő (*Opus*). 3. GRUB-menü téma nélkül, minden biztosítékkal (*Opus*). 4. GRUB-téma
(*Sonnet*). 5. Dokumentáció (*Sonnet*).

## Döntések (mindegyik a javasolt)
1. Bejelentkező: A (külön üvegek, javasolt) vagy B (üveglap)?
2. A zárképernyő is kapja meg? (javasolt: igen, második lépésben)
3. GRUB: A (elmosott háttér, javasolt) vagy B (sötét, logóval)?
4. Maradhat a harmadik sor, a „További lehetőségek”? (javasolt: igen)
5. Mi induljon magától Windows mellett: amit legutóbb választottak (javasolt, így a Windows a frissítései közben is magától folytatja), vagy
   mindig az Aevum?
