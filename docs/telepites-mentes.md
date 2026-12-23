# Telepítő, ISO és mentés

## Döntések és leírás
- Telepítő: Calamares. ISO: archiso. Frissítés előtt Btrfs-mentés, egy kattintásos visszaállítás. Eldöntve: UEFI + Btrfs, GRUB + grub-btrfs, Snapper (a visszaállítás saját segéddel, nem `snapper rollback`), saját csomagtároló. Jóváhagyott terv és szakaszok: `session/mentes.md`.
  - Új gép: `session/install-arch.sh` (az Arch ISO-ból, egy egész lemezre; a felosztás a későbbi telepítő mintája), majd a repóból `session/setup-dev.sh` (minden telepítő sorban). Kezdőknek leírva: `session/uj-vm.md`. Az `fstab`-ban ne legyen `subvolid=`, a GRUB mappája az ESP-n van (`/efi/grub`, a `/boot/grub` ide mutató link), az initramfs `udev`-es.
