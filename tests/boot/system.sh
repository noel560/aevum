# The menu on a real Arch Linux with the disk layout and the backups of Aevum, without a desktop: a session of
# logind stands for it. Sourced by run.sh; one step for each start of the machine (guest.sh).
#   run.sh system build     makes the disk (packages from this machine's cache or the internet)
#   run.sh system           build, then every step
#   run.sh system <step>    from this step on, with the disk as it is
#   run.sh system packages  the update from one aevum-backup package to the next, on a copy of the disk as it was built;
#                           "build" puts them on it: AEVUM_BOOT_PACKAGES="<old file> <new file>"
. "$here/menu.sh" --only
place="$work/case-system"
mkdir -p "$place"
s="$work/system"
old="${AEVUM_BOOT_OLD:-fbcb0ab}"   # the last version before this menu

# In the namespace, as its root.
inside() {
    local r="$s/root" name bin="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/boot-tools/release"
    mkdir -p "$r"/{var/lib/pacman/sync,etc/mkinitcpio.conf.d,dev,proc,sys,run,tmp,efi}
    cp /var/lib/pacman/sync/{core,extra}.db "$r/var/lib/pacman/sync/"
    for name in null zero full random urandom; do touch "$r/dev/$name"; mount --bind "/dev/$name" "$r/dev/$name"; done
    for name in fd:fd stdin:fd/0 stdout:fd/1 stderr:fd/2; do ln -sfn "/proc/self/${name#*:}" "$r/dev/${name%%:*}"; done
    mount -t proc proc "$r/proc"; mount --rbind /sys "$r/sys"
    echo 'HOOKS=(base udev microcode modconf block filesystems fsck)' >"$r/etc/mkinitcpio.conf.d/aevum.conf"
    echo 'MODULES=(nvme btrfs vfat)' >"$r/etc/mkinitcpio.conf.d/modules.conf"
    echo KEYMAP=us >"$r/etc/vconsole.conf"
    printf '[options]\nArchitecture = auto\nSigLevel = Required DatabaseOptional\n[core]\nServer = https://geo.mirror.pkgbuild.com/$repo/os/$arch\n[extra]\nServer = https://geo.mirror.pkgbuild.com/$repo/os/$arch\n' >"$s/pacman.conf"
    mkdir -p "$s/cache"
    SNAP_PAC_SKIP=y pacman --noconfirm --root "$r" --config "$s/pacman.conf" --cachedir "$s/cache" --cachedir /var/cache/pacman/pkg --disable-sandbox \
        -S base linux mkinitcpio btrfs-progs dosfstools efibootmgr grub snapper snap-pac grub-btrfs diffutils fakeroot polkit
    # Aevum's part: the version before, and this one beside it.
    D="$r"
    (repo="$s/old"; . "$repo/session/files.sh"; files_backup)
    exe "$bin/aevum-windows-boot" "$lib/aevum-windows-boot"
    D="$s/new" boot_theme="$theme"
    mkdir -p "$D"; files_backup; files_boot; exe "$bin/aevum-windows-boot" "$lib/aevum-windows-boot"
    chroot "$r" useradd -m proba; chroot "$r" useradd -r greeter
    echo root:x | chroot "$r" chpasswd
    sed -i 's/^GRUB_CMDLINE_LINUX=.*/GRUB_CMDLINE_LINUX="zswap.enabled=0"/' "$r/etc/default/grub"
    echo LANG=en_US.UTF-8 >"$r/etc/locale.conf"
    printf 'UUID=%s / btrfs rw,noatime,subvol=/@ 0 0\nUUID=%s /home btrfs rw,subvol=/@home 0 0\nUUID=%s /.snapshots btrfs rw,subvol=/@snapshots 0 0\nUUID=AE00-0001 /efi vfat rw,umask=0077 0 2\n' $root_uuid $root_uuid $root_uuid >"$r/etc/fstab"
    # Logging in, without a desktop.
    for name in greeter:greeter:x11: desk:user:wayland:Aevum other:user:wayland:KDE; do
        IFS=: read -r unit class type desktop <<<"$name"
        printf 'auth required pam_permit.so\naccount required pam_permit.so\nsession required pam_systemd.so class=%s type=%s %s\n' "$class" "$type" "${desktop:+desktop=$desktop}" >"$r/etc/pam.d/test-$unit"
        [ $unit = greeter ] && user=greeter || user=proba
        [ $unit = desk ] && run='sleep 8; touch $XDG_RUNTIME_DIR/aevum-shell-ready; ' || run=
        printf '[Unit]\nAfter=systemd-user-sessions.service\n[Service]\nUser=%s\nPAMName=test-%s\nExecStart=/bin/bash -c "%sexec sleep infinity"\n' $user $unit "${run//\$/\$\$}" >"$r/etc/systemd/system/$unit.service"
    done
    mv "$r/etc/systemd/system/greeter.service" "$r/etc/systemd/system/display-manager.service"
    install -m755 "$here/guest.sh" "$r/usr/local/bin/aevum-boot-guest"
    printf '[Unit]\nAfter=multi-user.target aevum-boot-ok.service\n[Service]\nExecStart=/usr/local/bin/aevum-boot-guest\nKillMode=process\n' >"$r/etc/systemd/system/guest.service"
    mkdir -p "$r/etc/systemd/system/graphical.target.wants"
    ln -s ../display-manager.service ../guest.service "$r/etc/systemd/system/graphical.target.wants/"
    ln -sf /usr/lib/systemd/system/graphical.target "$r/etc/systemd/system/default.target"
    [ -s "$r/boot/initramfs-linux.img" ] || { echo "The initramfs was not made." >&2; exit 1; }
    # As a whole: what is mounted inside it belongs to this machine, and cannot be taken off one by one.
    umount -l "$r/sys"; rm "$r"/dev/{fd,stdin,stdout,stderr}; umount "$r/proc"; for name in null zero full random urandom; do umount "$r/dev/$name"; rm "$r/dev/$name"; done

    # The subvolumes of session/install-arch.sh that matter here.
    mkdir -p "$s/fs/@snapshots"; mv "$r" "$s/fs/@"; mv "$s/fs/@/home" "$s/fs/@home"; mkdir "$s/fs/@/home" "$s/fs/@/.snapshots"
    chmod 750 "$s/fs/@snapshots"
    touch "$s/fs/@home/aevum-boot-test"; echo setup >"$s/fs/@home/step"
    tar -C "$s/new" --owner=0 --group=0 -cf "$s/fs/@home/new.tar" .
    cp "$tools"/../pkg/mtools-*.pkg.tar.zst "$s/fs/@home/app.pkg.tar.zst"
    if [ -n "${AEVUM_BOOT_PACKAGES:-}" ]; then
        read -r old_package new_package <<<"$AEVUM_BOOT_PACKAGES"
        cp "$old_package" "$s/fs/@home/old.pkg.tar.zst"; cp "$new_package" "$s/fs/@home/new.pkg.tar.zst"
    fi
    # A package from a file is not signed here.
    sed -i 's/^#LocalFileSigLevel.*/LocalFileSigLevel = Never/' "$s/fs/@/etc/pacman.conf"
    cp "$s/fs/@/boot/vmlinuz-linux" "$s/fs/@/boot/initramfs-linux.img" "$s/"; chmod 644 "$s"/*linux*
    truncate -s 8G "$s/fs.img"
    mkfs.btrfs -q -L Aevum -U $root_uuid --rootdir "$s/fs" --subvol @ --subvol @home --subvol @snapshots "$s/fs.img"
}
build() {
    ! [ -d "$s" ] || unshare --map-auto -r rm -rf --one-file-system "$s"
    mkdir -p "$s/old"
    git -C "$repo" archive "$old" | tar -C "$s/old" -x
    cargo build -q --release --locked -p aevum-restore -p aevum-update -p aevum-windows-boot --manifest-path "$repo/tools/Cargo.toml" \
        --target-dir "${XDG_CACHE_HOME:-$HOME/.cache}/aevum/boot-tools"
    export -f inside; export s here repo tools theme root_uuid work
    unshare --map-auto -r --mount --pid --fork --kill-child bash -c 'set -euo pipefail; . "$repo/session/files.sh"; bin="${XDG_CACHE_HOME:-$HOME/.cache}/aevum/boot-tools/release"; inside'
    truncate -s 8500M "$s/disk"
    sfdisk -q "$s/disk" <<<"label: gpt
start=$part, size=256M, type=U
type=L"
    mkfs.fat -F 32 -s 1 -i AE000001 --offset $part "$s/disk" $((256 * 1024)) >/dev/null 2>&1
    dd if="$s/fs.img" of="$s/disk" bs=1M seek=257 conv=notrunc,sparse status=none
    rm "$s/fs.img"; unshare --map-auto -r rm -rf --one-file-system "$s/fs" "$s/new"
    printf 'drive e: file="%s" offset=%s\n' "$s/disk" $((part * 512)) >"$s/mtoolsrc"
    cp "$work/parts/vars.fd" "$s/vars.fd"
    cp --reflink=auto --sparse=always "$s/disk" "$s/disk.built"
}
# start <step> <steps of machine.py>: the machine, then what guest.sh has said.
turn() {
    local name="$1"; shift
    rm -f "$place/serial"
    limit="${limit:-900}" machine "$s/vars.fd" windows -smp 4 -m 2048 -drive "if=none,format=raw,id=a,file=$s/disk" -device nvme,serial=aevum,drive=a,bootindex=1 "${extra[@]}" <<<"$*" >"$place/check.log" 2>&1 ||
        { fail "$name: the machine"; cat "$place/check.log"; }
    cp "$place/serial" "$s/$name.log"
    # Nothing at all from a start that was not to work.
    { grep -aE -A8 '^(OK|FAIL) ' "$s/$name.log" || true; } | tr -d '\r' | awk '/^OK/ { print; on = 0 } /^FAIL/ { print; on = 1; next } on && !/^OK/ { print "      " $0 }'
    ! grep -aq '^FAIL' "$s/$name.log" || failed=1
}
extra=()
esp() { MTOOLSRC="$s/mtoolsrc" q mcopy -n "e:/grub/$1" "$2"; }
noted() { rm -f "$s/env"; esp aevum/env "$s/env" && grub-editenv "$s/env" list | grep -qx "$1"; }

setup() { extra=(-kernel "$s/vmlinuz-linux" -initrd "$s/initramfs-linux.img" -append "root=UUID=$root_uuid rootflags=subvol=@ rw quiet"); turn setup "say END setup"; extra=(); }
first() { turn first $'drawn\nshot system-first\nsay END first'; }
nologin() { turn nologin "say END nologin"; check "nologin: no fault" noted aevum_try=0; }
nogreeter() { turn nogreeter "say END nogreeter"; check "nogreeter: switched off without a login screen is one" noted aevum_try=1; }
other() { turn other $'drawn\nshot system-nogreeter\nsay END other'; }
broken() { turn broken "say END broken"; }
backup() {          # The hidden menu starts a kernel that is not good; then the power button.
    turn unusable $'sleep 60\nshot system-unusable\nfreeze'
    turn backup $'drawn\nshot system-failed\nkey down ret\nsleep 3\nshot system-saved\nkey ret\nsay END backup'
}
restored() { turn restored $'drawn\nsay END restored'; }
again() { turn again "say END again"; }
undone() { turn undone "say END undone"; }
old() { turn old "say END old"; }
oldlist() { turn oldlist $'drawn\nshot system-oldmenu\nkey down ret\nsleep 3\nshot system-oldlist\nkey down down ret\nsleep 2\nkey down ret\nsay END oldlist'; }
oldundo() { turn oldundo "say END oldundo"; }
cut() {
    local n
    for n in 1 2 3 4 5 6; do
        turn cut "say CUTTING
sleep $((RANDOM % 20 + 5)).$((RANDOM % 100))
freeze"
        rm -f "$s/cut.cfg"
        check "cut $n: a whole menu is there" esp grub.cfg "$s/cut.cfg"
        check "cut $n: and it is good" grub-script-check "$s/cut.cfg"
        check "cut $n: with Aevum in it" grep -q "/@/boot/vmlinuz-linux" "$s/cut.cfg"
    done
}
rescued() {
    esp standard.cfg "$s/standard.cfg"
    MTOOLSRC="$s/mtoolsrc" q mcopy -o "$s/standard.cfg" e:/grub/grub.cfg
    MTOOLSRC="$s/mtoolsrc" q mdel e:/grub/aevum/enabled
    turn rescued $'drawn 2\nsay END rescued'
}
disable() { turn disable "say END disable"; }
usual() { turn usual $'drawn 2\nsleep 2\nshot system-usual\nsay END usual'; }

packages() {
    mkdir -p "$s-packages" "$work/case-packages"
    cp --reflink=auto --sparse=always "$s/disk.built" "$s-packages/disk"
    cp "$s"/{vmlinuz-linux,initramfs-linux.img} "$s-packages/"; cp "$work/parts/vars.fd" "$s-packages/vars.fd"
    s="$s-packages" place="$work/case-packages"
    printf 'drive e: file="%s" offset=%s\n' "$s/disk" $((part * 512)) >"$s/mtoolsrc"
    extra=(-kernel "$s/vmlinuz-linux" -initrd "$s/initramfs-linux.img" -append "root=UUID=$root_uuid rootflags=subvol=@ rw quiet aevum.step=pkgupdate")
    turn pkgupdate "say END pkgupdate"; extra=()
    turn pkgstart $'drawn\nshot system-pkgstart\nsay END pkgstart'
    turn pkghidden $'say END pkghidden'
    turn pkgremoved $'drawn 2\nsay END pkgremoved'
}

trap 'mv "$place"/system-*.ppm "$work/pictures/" 2>/dev/null || true' EXIT

steps=(setup first nologin nogreeter other broken backup restored again undone old oldlist oldundo cut rescued disable usual)
case "${1:-}" in
build) build ;;
packages) packages ;;
"") build; for name in "${steps[@]}"; do $name; done ;;
*) on=; for name in "${steps[@]}"; do [ "$name" != "$1" ] || on=1; [ -z "$on" ] || $name; [ "$name" != "${2:-}" ] || break; done ;;
esac
