#!/bin/bash
# The part of system.sh that runs on the emulated machine, at every start of it. Never run it by hand.
[ -e /home/aevum-boot-test ] || exit 1
exec >/dev/ttyS0 2>&1 </dev/null
step="$(cat /home/step)"
! grep -q 'aevum\.step=' /proc/cmdline || step="$(sed 's/.*aevum\.step=\([a-z]*\).*/\1/' /proc/cmdline)"
# "cut" never comes to its end: it is over after six.
if [ "$step" = cut ]; then
    echo x >>/home/cuts; sync
    [ "$(wc -l </home/cuts)" -le 6 ] || step=rescued
fi
cfg=/efi/grub/grub.cfg env=/efi/grub/aevum/env
check() { if eval "$2" >/tmp/check 2>&1; then echo "OK    $step: $1"; else echo "FAIL  $step: $1"; head -n 20 /tmp/check; fi; }
note() { grub-editenv $env list | grep -qx "$1"; }
menu() { /usr/local/bin/aevum-boot-menu "$@"; }
newest() { snapper -c root list --columns number | tail -n1 | tr -d ' '; }
settle() { for _ in $(seq 60); do [ "$(systemctl is-system-running)" != starting ] && break; sleep 2; done; }
# login: somebody logs in to Aevum (a stand-in for the desktop, in a real session of logind).
login() { systemctl start desk.service; for _ in $(seq 90); do [ -e /run/aevum-boot-ok ] && break; sleep 1; done; for _ in $(seq 90); do systemctl is-active -q aevum-boot-ok.service || break; sleep 1; done; }
end() { echo "$1" >/home/step; sync; echo "END $step"; systemctl poweroff; exit; }
echo; echo "== $step: $(cat /proc/cmdline)"

case "$step" in
setup)      # Started without GRUB. First Aevum as it was before this menu, with a backup of that.
    settle
    grub-install --target=x86_64-efi --efi-directory=/efi --boot-directory=/efi --bootloader-id=Aevum
    grub-install --target=x86_64-efi --efi-directory=/efi --boot-directory=/efi --removable
    ln -sfn /efi/grub /boot/grub
    grub-mkconfig -o $cfg
    check "the backups are set up, with the old files" '/usr/local/lib/aevum/aevum-backup-setup'
    snapper -c root create --description "old"; newest >/home/old
    tar -C / -xf /home/new.tar; systemctl daemon-reload
    cp $cfg /home/usual.cfg
    check "after the update that brings it the menu switches itself on" '/usr/local/lib/aevum/aevum-backup-menu && head -n1 $cfg | grep "Aevum start menu" && systemctl is-enabled aevum-boot-ok.service'
    check "the menu before it is kept" 'cmp /efi/grub/grub.cfg.regi /home/usual.cfg'
    check "disabled" 'menu disable && head -n 5 $cfg | grep "DO NOT EDIT"'
    check "it stays disabled" '/usr/local/lib/aevum/aevum-backup-menu && /usr/local/lib/aevum/aevum-backup-setup && ! head -n1 $cfg | grep "Aevum start menu"'
    check "the firmware has its Windows" 'aevum=$(/usr/local/lib/aevum/aevum-windows-boot entry) && [[ "$aevum" == 0* ]]'
    check "enable" 'menu enable'
    check "the menu is ours, with Windows" 'grep -q "^# Aevum start menu" $cfg && grep -q "^	if bootnext 0" $cfg'
    check "aevum-restore finds the kernel in it" 'aevum-restore list | grep -P "^backup\t.*\tok\t"'
    aevum-restore list
    end first ;;
first)      # From the new menu. The desktop comes, an app is installed, Windows is removed.
    settle
    check "started by our menu" 'note aevum_try=1 && [ "$(findmnt -nro FSROOT /)" = /@ ]'
    check "waits for a login" 'sleep 20; systemctl is-active aevum-boot-ok.service && note aevum_try=1'
    login
    check "the desktop is reported" 'note aevum_try=0 && note aevum_proof=1'
    check "an app is installed" 'pacman -U --noconfirm /home/app.pkg.tar.zst'
    check "its backups are in the menu" 'grep -c "^menuentry .*\(before\|after\) an installation" /efi/grub/grub-btrfs.cfg | grep -x 2'
    efibootmgr | sed -n 's/^Boot\([0-9A-F]*\)\** Windows.*/\1/p' | while read -r n; do efibootmgr -q -B -b "$n"; done
    check "Windows is gone from the menu too" 'menu refresh && ! grep -q "^	if bootnext" $cfg'
    snapper -c root create --description good; newest >/home/good; /usr/local/lib/aevum/aevum-backup-menu
    end nologin ;;
nologin)    # Switched off on the login screen, then on a login screen that is not there.
    settle
    check "tried" 'note aevum_try=1'
    sleep 15
    end nogreeter ;;
nogreeter)
    check "not a fault: switched off on the login screen" 'grep -q . /home/step'
    systemctl mask --runtime -q display-manager.service; systemctl stop display-manager.service; sleep 15
    end other ;;
other)      # Another desktop: it counts after half a minute.
    settle; systemctl start other.service; sleep 12
    check "another desktop does not count at once" 'note aevum_try=1'
    sleep 35
    check "… after half a minute it does" 'note aevum_try=0'
    end broken ;;
broken)     # Then an update leaves a broken kernel.
    settle; login; check "works" 'note aevum_try=0'
    : >/boot/vmlinuz-linux
    end backup ;;
backup)     # Started from a backup, out of the menu that shows itself.
    settle
    check "started from a backup" 'grep "subvol=@snapshots/[0-9]*/snapshot" /proc/cmdline && [ "$(findmnt -nro FSTYPE /)" = overlay ]'
    login
    check "the note stays, nothing is mended yet" 'note aevum_try=1'
    check "the menu is left alone" 'cp $cfg /tmp/cfg; menu refresh; cmp $cfg /tmp/cfg'
    check "aevum-restore knows where it was started from" 'aevum-restore list | grep ^started'
    check "restore for good" 'aevum-restore restore "$(aevum-restore list | sed -n "s/^started\t//p")"'
    end restored ;;
restored)
    settle; login
    check "the restored system runs" '[ "$(findmnt -nro FSROOT /)" = /@ ] && note aevum_try=0 && note aevum_proof=1'
    touch /etc/before-restore
    check "another restore" 'aevum-restore restore "$(cat /home/good)"'
    end again ;;
again)
    settle; login
    check "it is that one" '[ ! -e /etc/before-restore ] && note aevum_try=0'
    check "undo" 'aevum-restore undo'
    end undone ;;
undone)
    settle; login
    check "the one before is back" '[ -e /etc/before-restore ] && note aevum_try=0'
    check "back to a system from before this menu" 'aevum-restore restore "$(cat /home/old)"'
    end old ;;
old)        # That has no aevum-boot-ok, and writes the list of backups in its own way.
    settle
    check "the old system starts from the new menu" '[ ! -e /usr/local/bin/aevum-boot-menu ] && [ "$(findmnt -nro FSROOT /)" = /@ ]'
    check "it writes its own list" 'grep -q "" /efi/grub/aevum/enabled; /usr/local/lib/aevum/aevum-backup-menu && head -n1 /efi/grub/grub-btrfs.cfg | grep "Description"'
    end oldlist ;;
oldlist)    # Started from a backup in that list.
    settle
    check "a backup starts from the old list too" '[ "$(findmnt -nro FSTYPE /)" = overlay ]'
    end oldundo ;;
oldundo)
    settle; check "undo from the old system" 'aevum-restore undo'
    end cut ;;
cut)        # The host cuts the power while the menu changes all the time.
    settle; login; echo CUTTING
    while :; do for l in hu_HU en_US; do echo "LANG=$l.UTF-8" >/etc/locale.conf; menu refresh all; done; done ;;
rescued)    # The host has put the usual menu back, as docs/inditomenu.md tells to do from the Arch Linux ISO.
    settle; login
    check "ours does not come back by itself" 'sleep 5; ! head -n1 $cfg | grep "Aevum start menu"'
    check "switched on again" 'menu enable && head -n1 $cfg | grep "Aevum start menu"'
    end disable ;;
disable)
    settle; login; echo LANG=en_US.UTF-8 >/etc/locale.conf
    check "works after the power cuts" 'menu refresh && grub-script-check $cfg && note aevum_try=0'
    check "disable" 'menu disable && ! systemctl is-enabled -q aevum-boot-ok.service'
    check "nothing is left" '[ ! -e /efi/grub/aevum ] && [ ! -e /efi/grub/standard.cfg ] && head -n 5 $cfg | grep "DO NOT EDIT"'
    check "the usual list of backups too" 'head -n1 /efi/grub/grub-btrfs.cfg | grep Description'
    end usual ;;
usual)
    settle; check "starts from the usual menu" '[ "$(findmnt -nro FSROOT /)" = /@ ]'
    end done ;;
pkgupdate)  # "system packages": the files under /usr/local are not for this one.
    settle
    rm -rf /usr/local/lib /usr/local/share/{aevum,polkit-1} /usr/local/bin/aevum-{restore,update,boot-menu} /etc/pacman.d/hooks /etc/systemd/system/snapper-cleanup.service.d
    systemctl daemon-reload
    grub-install --target=x86_64-efi --efi-directory=/efi --boot-directory=/efi --bootloader-id=Aevum
    ln -sfn /efi/grub /boot/grub
    grub-mkconfig -o $cfg
    check "the old package" 'pacman -U --noconfirm /home/old.pkg.tar.zst && /usr/lib/aevum/aevum-backup-setup'
    check "its menu is the usual one" 'head -n 5 $cfg | grep "DO NOT EDIT" && ls /efi/grub/grub-btrfs.cfg'
    check "the update" 'pacman -U --noconfirm /home/new.pkg.tar.zst && ! grep -i "error\|failed" /tmp/check'
    check "the menu has switched itself on" 'head -n1 $cfg | grep "Aevum start menu" && systemctl is-enabled aevum-boot-ok.service'
    check "the backup before the update is in it" 'grep "^menuentry .*before an installation" /efi/grub/grub-btrfs.cfg'
    check "no file is missing" '! pacman -Qkq aevum-backup | grep .'
    end pkgstart ;;
pkgstart)
    settle; login
    check "started by it, and the desktop is reported" 'note aevum_try=0 && note aevum_proof=1'
    end pkghidden ;;
pkghidden)
    settle; login
    check "starts by itself with the menu hidden" 'note aevum_try=0'
    check "the package can be removed" 'pacman -R --noconfirm aevum-backup'
    check "the usual menu is back, nothing is left" 'head -n 5 $cfg | grep "DO NOT EDIT" && [ ! -e /efi/grub/aevum ] && [ ! -e /efi/grub/aevum.off ] && ! systemctl is-enabled aevum-boot-ok.service'
    end pkgremoved ;;
pkgremoved)
    settle; check "starts from the usual menu" '[ "$(findmnt -nro FSROOT /)" = /@ ]'
    end done ;;
esac
