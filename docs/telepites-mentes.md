# Telepítő, ISO és mentés

## Döntések és leírás
- Telepítő: Calamares. ISO: archiso. Frissítés előtt Btrfs-mentés, egy kattintásos visszaállítás. Eldöntve: UEFI + Btrfs, GRUB + grub-btrfs, Snapper (a visszaállítás saját segéddel, nem `snapper rollback`), saját csomagtároló. Jóváhagyott terv és szakaszok: `session/mentes.md`.
  - Új gép: `session/install-arch.sh` (az Arch ISO-ból, egy egész lemezre; a felosztás a későbbi telepítő mintája), majd a repóból `session/setup-dev.sh` (minden telepítő sorban). Kezdőknek leírva: `session/uj-vm.md`. Az `fstab`-ban ne legyen `subvolid=`, a GRUB mappája az ESP-n van (`/efi/grub`, a `/boot/grub` ide mutató link), az initramfs `udev`-es.
  - Mentés: `sudo session/install-backup.sh` (a `setup-dev.sh` utolsó lépése is; `--remove` kikapcsolja). Snapper + `snap-pac`, a beállítások a `session/backup/` alatt: `snapper-root` (megtartás), `snap-pac.ini` (mely csomagok fontosak; új saját csomagot ide is fel kell venni). Más felosztású gépen nem csinál semmit. A lista csak rendszergazdának látszik: `sudo snapper list`. Egy művelet mentés nélkül: `sudo SNAP_PAC_SKIP=y pacman …`.
  - A mentésben benne van a pacman zárolása (`/var/lib/pacman/db.lck`): visszaállításkor törölni kell. A `snap-pac` hibánál nem állítja meg a pacmant.
  - Próba rendszergazdai jog nélkül: QEMU-csomagok kibontva egy ideiglenes mappába, a lemezkép `unshare --map-auto -r` alatt `pacman -r`-rel és `mkfs.btrfs --rootdir … --subvol`-lal (nincs `/dev/kvm`, ezért lassú; a kimenet külön soros portra menjen, mert a konzolt a bejelentkező elveszi).
