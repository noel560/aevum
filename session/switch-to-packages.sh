#!/bin/bash
# Moves a machine from the developer install to the packages of Aevum, updated from our own releases:
# trusts our key, takes the package lists from us (packaging/repositories.conf), takes the developer
# install out, and puts the packages in. Everything that can fail for an outside reason (network, space, a
# question of pacman) comes before the first change, and a backup is made before it too.
#   sudo session/switch-to-packages.sh         from a console (Ctrl+Alt+F3), logged out of Aevum
# If it stops half way, run the same again: it goes on from there, without the internet too. It says what
# to do. Log: /var/log/aevum-switch.log. More about it: session/csomagtarolo.md
# Tests: tests/switch/run.sh
set -euo pipefail

[ "$(id -u)" = 0 ] || { echo "sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/.." && pwd)"
export LC_ALL=C.UTF-8
log=/var/log/aevum-switch.log
# Made only after the backup, so that the backup does not have it.
state=/var/lib/aevum-switch
# The lists and keys being tried, until the system gets them.
work=/var/cache/aevum-switch
settings=/etc/pacman.d/aevum-repositories.conf
ours=(aevum-shell aevum-theme aevum-effects aevum-backup aevum-keyring aevum-desktop)

# --- Where it is, and what to do if it stops

# step: look, prepare, backup (nothing has changed), then settings, remove, install, finish.
step=look
number=
changed() { [ -e "$state/step" ]; }
begin() {
    step="$1"
    printf '\n== %s\n' "$2"
    # On the disk before the step begins: the power may go too.
    if [ -d "$state" ]; then echo "$step" >"$state/step.new"; sync -f "$state/step.new"; mv "$state/step.new" "$state/step"; sync -f "$state"; fi
}
stop() { printf '\nHIBA: %s\n' "$*"; exit 1; }
explain() {
    local code=$?
    trap - EXIT
    trap '' INT TERM HUP
    if [ "$code" != 0 ]; then
        printf '\n============================================================\n'
        if ! changed; then
            echo "MEGÁLLT, de a gépen semmi nem változott."
            echo "A hiba oka a fenti sorokban van. Ha megoldódott, futtasd újra ugyanezt:"
            echo "    sudo session/switch-to-packages.sh"
        else
            echo "FÉLÚTON ÁLLT MEG. Itt tart:"
            case "$(cat "$state/step")" in
                settings) echo "  - a fejlesztői telepítés még a helyén van, az Aevum elindul"
                          echo "  - a pacman beállításai részben már átálltak" ;;
                remove) echo "  - a fejlesztői telepítés eltávolítása elkezdődött, lehet, hogy már nincs meg"
                        echo "  - az Aevum csomagjai még nincsenek fent" 
                        echo "  - az Aevum most NEM indul el; a konzol és a Plasma igen" ;;
                install) echo "  - a fejlesztői telepítés már nincs meg"
                         echo "  - az Aevum csomagjai nincsenek, vagy csak részben vannak fent"
                         echo "  - az Aevum most NEM biztos, hogy elindul. Ne indítsd újra a gépet, amíg nem muszáj" ;;
                *) echo "  - az Aevum csomagjai fent vannak, csak az utolsó beállítások hiányoznak" ;;
            esac
            echo
            echo "Mit tegyél:"
            echo "  1. Futtasd újra ugyanezt, onnan folytatja (internet sem kell hozzá):"
            echo "         sudo session/switch-to-packages.sh"
            echo "  2. Ha másodszorra is itt áll meg, állítsd vissza az átállás előtti állapotot:"
            echo "         sudo $state/aevum-restore restore $(cat "$state/backup")"
            echo "         sudo reboot"
            echo "  3. Ha a gép el sem indul: a GRUB menüjében „Saved states” („Mentett állapotok”), abból"
            echo "     a legfelső, amelyikben „pre” és „Aevum packages” áll."
        fi
        echo "Napló: $log"
        echo "============================================================"
    fi
    # The end of the log too.
    exec >&- 2>&-
    for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$logger" 2>/dev/null || break; sleep 0.1; done
    exit "$code"
}
# Nothing may end the log while there is something to write: neither Ctrl+C nor a closed console. pacman would
# go on without it, but this script would not. -i: bash does not hand over the trap of INT.
exec > >(trap '' TERM HUP; exec tee -ia "$log") 2>&1
logger=$!
trap explain EXIT
trap 'stop "Leállítottad."' INT TERM HUP
printf '\n######## %s\n' "$(date '+%F %T')"

# pacman without a chance for a question; Ctrl+C does not reach it. What it leaves running must not hold our
# lock (9).
pacman_alone() { setsid --wait pacman "$@" </dev/null 9>&-; }
# trust <folder of keys> <folder of keyrings> <name>…; the agent it starts would stay.
trust() {
    local code=0
    pacman-key --gpgdir "$1" --populate-from "$2" --populate "${@:3}" 9>&- || code=$?
    gpgconf --homedir "$1" --kill all 9>&- || true
    return $code
}

# --- Look around

for session in /run/user/*/aevum-session.pid; do
    if [ -e "$session" ] && kill -0 "$(cat "$session")" 2>/dev/null; then
        stop "Az Aevum munkamenet fut. Jelentkezz ki belőle, és konzolról (Ctrl+Alt+F3) indítsd."
    fi
done
exec 9>/run/aevum-switch.lock
flock -n 9 || stop "Az átállás már fut egy másik ablakban."
if [ "$(findmnt -nro FSROOT -t btrfs --mountpoint / || true)" != /@ ] || ! [ -x /usr/bin/snapper ]; then
    stop "Ezen a gépen nem készülhet mentés (vagy épp mentésből fut), anélkül pedig nem állítom át."
fi
if pgrep -x 'pacman|aevum-update|aevum-restore' >/dev/null; then stop "Épp fut egy másik telepítés vagy frissítés. Várd meg a végét."; fi
if [ -e /var/lib/aevum-update/interrupted ]; then stop "Egy frissítés félbeszakadt, előbb azt fejezd be: sudo aevum-update install"; fi
if changed; then
    printf 'Az előző futás félbemaradt itt: %s. Onnan folytatom.\n' "$(cat "$state/step")"
    number="$(cat "$state/backup")"
    # Left behind by a pacman that was killed.
    rm -f /var/lib/pacman/db.lck
elif [ -e /var/lib/pacman/db.lck ]; then
    stop "A pacman zárolva van (/var/lib/pacman/db.lck), pedig nem fut. Ha a gép telepítés közben állt le, előbb azt hozd rendbe: sudo aevum-update install"
elif pacman -Qq aevum-desktop >/dev/null 2>&1 && grep -qxF "Include = $settings" /etc/pacman.conf; then
    echo "Ez a gép már a csomagokat használja, nincs mit tenni."
    exit 0
fi

# --- Everything that can go wrong, on a copy

copy=(--config "$work/pacman.conf" --dbpath "$work/db" --gpgdir "$work/keys")
if ! changed; then
    begin prepare "1/6 Felkészülés: listák, próba, letöltés (a rendszer még nem változik)"
    rm -rf "$work"
    install -d "$work/db/sync"
    # look: gpg makes a keyring wherever it runs, which would hide the copied one.
    install -dm700 "$work/keys" "$work/look"
    ln -s /var/lib/pacman/local "$work/db/local"

    # /etc/pacman.conf with our repositories where the first of Arch's was. Everything else stays.
    awk -v ours="$settings" '
        /^[ \t]*\[/ { name = $0; gsub(/[][ \t]/, "", name); drop = name ~ /^(core|extra|multilib|aevum)$/
                      if (drop && !done) { print "# The repositories of Aevum and Arch, the lists of both from Aevum."; print "Include = " ours "\n"; done = 1 } }
        $0 == "Include = " ours { next }
        !drop { print }' /etc/pacman.conf >"$work/pacman.conf.new"
    [ "$(grep -cxF "Include = $settings" "$work/pacman.conf.new")" = 1 ] || stop "A /etc/pacman.conf szokatlan, nincs benne [core]."
    cp "$repo/packaging/repositories.conf" "$work/repositories.conf"
    sed "s|^Include = $settings\$|Include = $work/repositories.conf|" "$work/pacman.conf.new" >"$work/pacman.conf"

    fingerprint="$(sed -n 's/^\([0-9A-F]\{40\}\):.*/\1/p' "$repo/packaging/aevum-keyring/aevum-trusted")"
    # From two places in the repo, so that a slip in one does not get through.
    grep -qF "Ujjlenyomat: \`$fingerprint\`" "$repo/session/csomagtarolo.md" || stop "A kulcs ujjlenyomata nem egyezik a leírásban lévővel."
    [ "$(gpg --homedir "$work/look" --batch --with-colons --show-keys "$repo/packaging/aevum-keyring/aevum.gpg" 2>/dev/null | awk -F: '$1 == "fpr" { print $10; exit }')" = "$fingerprint" ] ||
        stop "A kulcs nem az, aminek lennie kell."
    echo "Az Aevum kulcsa: $fingerprint"
    # The newest keys of Arch's packagers too: this system may be old.
    install -d "$work/keyrings"
    cp -a /etc/pacman.d/gnupg/. "$work/keys/"
    rm -f "$work"/keys/S.*
    cp /usr/share/pacman/keyrings/archlinux* "$work/keyrings/"
    cp "$repo"/packaging/aevum-keyring/aevum{.gpg,-trusted,-revoked} "$work/keyrings/"
    trust "$work/keys" "$work/keyrings" aevum || stop "A kulcs nem adható hozzá."

    pacman_alone "${copy[@]}" --noconfirm -Sy || stop "A csomaglisták nem tölthetők le. Van internet? A github.com elérhető?"
    if pacman "${copy[@]}" -Qu archlinux-keyring >/dev/null 2>&1; then
        pacman_alone "${copy[@]}" --noconfirm -Sw archlinux-keyring || stop "Az Arch új kulcsai nem tölthetők le."
        file="$(pacman "${copy[@]}" -S --print --print-format %f --nodeps --nodeps archlinux-keyring)"
        bsdtar -xf "/var/cache/pacman/pkg/$file" -C "$work/keyrings" --strip-components 4 'usr/share/pacman/keyrings/archlinux*'
        trust "$work/keys" "$work/keyrings" archlinux || stop "Az Arch új kulcsai nem adhatók hozzá."
    fi

    # Without an answer pacman stops at its first question; only the last one may come.
    pacman "${copy[@]}" -Su aevum-desktop </dev/null >"$work/rehearsal" 2>&1 || true
    if ! grep -q 'Proceed with ' "$work/rehearsal" || grep -E '\[[Yy]/[Nn]\]|Enter a ' "$work/rehearsal" | grep -vE 'Proceed with '; then
        cat "$work/rehearsal"
        stop "A pacman kérdezne valamit, vagy a csomagok nem illenek össze."
    fi
    pacman "${copy[@]}" -Su --print --print-format %n aevum-desktop >"$work/packages"
    for name in "${ours[@]}"; do grep -qx "$name" "$work/packages" || stop "Hiányzik a kiadásból: $name"; done
    sed -n '/^Packages (/,$p' "$work/rehearsal" | sed '/Proceed with/d'
    # The old files stay in the backup, so the new ones need their whole size.
    space="$(pacman "${copy[@]}" -Su --print --print-format %s aevum-desktop | awk '{ s += $1 } END { printf "%.0f", s }')"
    [ "$(df -B1 --output=avail / | tail -1)" -gt $((space * 5 + 1024 * 1024 * 1024)) ] || stop "Kevés a szabad hely."

    pacman_alone "${copy[@]}" --noconfirm -Suw aevum-desktop || stop "A csomagok letöltése nem sikerült."

    # Files of nobody where ours will be, besides those the developer install takes away with it.
    for name in "${ours[@]}"; do
        file="$(pacman "${copy[@]}" -S --print --print-format %f --nodeps --nodeps "$name")"
        bsdtar -tf "/var/cache/pacman/pkg/$file"
    done | sed -n 's|^\([^.].*[^/]\)$|/\1|p' | grep -vE '^/usr/share/(icons/Aevum-|sddm/themes/aevum/)' | sort -u |
        while IFS= read -r file; do if [ -e "$file" ] || [ -L "$file" ]; then echo "$file"; fi; done >"$work/there"
    if [ -s "$work/there" ]; then
        cat /usr/local/share/aevum-dev/*.files 2>/dev/null | sort -u | comm -23 "$work/there" - >"$work/unknown"
        while IFS= read -r file; do pacman -Qqo "$file" >/dev/null 2>&1 || echo "$file"; done <"$work/unknown" >"$work/in-the-way"
        if [ -s "$work/in-the-way" ]; then cat "$work/in-the-way"; stop "Ezek a fájlok útban vannak, és egyik telepítőé sem."; fi
    fi

    # --- The backup
    begin backup "2/6 Mentés az átállás előtti állapotról"
    number="$(snapper -c root create --type pre --print-number --cleanup-algorithm number --userdata important=yes --description "Aevum packages")" ||
        stop "A mentés nem készült el."
    [ -d "/.snapshots/$number/snapshot/usr" ] || stop "A mentés nem készült el."
    # Its line in the start menu, while there is something to make it with.
    menu=/usr/local/lib/aevum/aevum-backup-menu
    [ ! -x "$menu" ] || "$menu" || true
    echo "A mentés sorszáma: $number"

    install -d "$state.new"
    echo "$number" >"$state.new/backup"
    # The way back, for the time when no other one is installed.
    cp "$(command -v aevum-restore || echo /usr/local/lib/aevum/aevum-restore)" "$state.new/aevum-restore"
    cp -r "$work/keyrings" "$work/pacman.conf.new" "$work/repositories.conf" "$work/packages" "$state.new/"
    mkdir "$state.new/lists"
    cp -p "$work"/db/sync/* "$state.new/lists/"
    echo settings >"$state.new/step"
    sync -f "$state.new"
    mv "$state.new" "$state"
    sync -f /var/lib
fi

# --- The changes. From here on every step can be done again.
reached="$(cat "$state/step")"
# Not to be cut in half by Ctrl+C or by shutting down. (kill still ends it, then it can be run again.)
trap '' INT HUP
if [ -d /run/systemd/system ]; then
    systemd-inhibit --what=shutdown:sleep --who=Aevum --why="Átállás a csomagokra" --mode=block sleep infinity >/dev/null 2>&1 9>&- &
    awake=$!
    trap 'kill "$awake" 2>/dev/null || true; explain' EXIT
fi

if [ "$reached" = settings ]; then
    begin settings "3/6 A pacman beállításai és a kulcs"
    trust /etc/pacman.d/gnupg "$state/keyrings" archlinux aevum || stop "A kulcs nem adható hozzá."
    [ -e /etc/pacman.conf.before-aevum ] || cp -p /etc/pacman.conf /etc/pacman.conf.before-aevum
    install -Dm644 "$state/repositories.conf" "$settings"
    install -m644 "$state/pacman.conf.new" /etc/pacman.conf.new
    mv /etc/pacman.conf.new /etc/pacman.conf
    # pacman takes a list only if it is newer than what it has. Those from Arch may well be newer than ours, and
    # would stay for days; so would a signature. The same for the copies of the updater.
    rm -rf /var/lib/pacman/sync /var/cache/aevum-update
    install -d /var/lib/pacman/sync
    cp -p "$state"/lists/* /var/lib/pacman/sync/
    while IFS=: read -r _ _ uid _ _ home _; do
        if [ "$uid" -ge 1000 ] && [ "$uid" -lt 60000 ] && [ -d "$home/.cache/aevum/update" ]; then
            # As the user: root must not follow links in a folder of someone else.
            setpriv --reuid="$uid" --clear-groups rm -rf "$home/.cache/aevum/update" || true
        fi
    done < <(getent passwd)
    reached=remove
fi

if [ "$reached" = remove ]; then
    begin remove "4/6 A fejlesztői telepítés eltávolítása"
    "$repo/session/remove-dev.sh" || stop "A fejlesztői telepítés nem távolítható el."
    reached=install
    again=
fi

if [ "$reached" = install ]; then
    begin install "5/6 A csomagok telepítése"
    options=()
    if [ -z "${again-yes}" ]; then
        targets=(aevum-desktop)
    else
        # Cut in half earlier: all of them again, so that what pacman does after installing is done for all. Killed
        # while unpacking it leaves an entry without a description, which would stop everything, and files that
        # belong to nobody yet.
        mapfile -t targets <"$state/packages"
        for entry in /var/lib/pacman/local/*/; do
            [ -e "$entry/desc" ] || { name="$(basename "$entry")"; if grep -qxF "${name%-*-*}" "$state/packages"; then rm -rf "$entry"; fi; }
        done
        options=(--overwrite '*')
    fi
    # Its backups would only push out a useful one. The packages are downloaded, so no network is needed.
    SNAP_PAC_SKIP=y pacman_alone -Su --noconfirm "${options[@]}" -- "${targets[@]}" || stop "A csomagok telepítése nem sikerült."
    # Those that are there only for others.
    mapfile -t others < <(grep -vxF aevum-desktop "$state/packages" | grep -vxFf <(pacman -Qqe --dbpath "/.snapshots/$number/snapshot/var/lib/pacman" 2>/dev/null) || true)
    [ "${#options[@]}" = 0 ] || [ "${#others[@]}" = 0 ] || pacman -D --asdeps -- "${others[@]}" >/dev/null || true
    reached=finish
fi

begin finish "6/6 Utolsó beállítások és ellenőrzés"
/usr/lib/aevum/aevum-setup || stop "A szolgáltatások beállítása nem sikerült."
/usr/lib/aevum/aevum-backup-setup || stop "A mentés beállítása nem sikerült."
pacman -Qkq "${ours[@]}" quickshell || stop "Hiányzó fájlok vannak."
pacman -Dk || stop "A csomagok nem illenek össze."
[ ! -e /usr/local/lib/aevum ] || stop "A fejlesztői telepítésből maradt valami: /usr/local/lib/aevum"
snapper -c root create --type post --pre-number "$number" --cleanup-algorithm number --userdata important=yes --description "Aevum packages" ||
    echo "Figyelem: az átállás utáni mentés nem készült el."
[ ! -x /usr/lib/aevum/aevum-backup-menu ] || /usr/lib/aevum/aevum-backup-menu || true
rm -rf "$state" "$work"

printf '\n============================================================\n'
echo "KÉSZ. A gép mostantól a csomagokat használja, és tőlünk frissül."
pacman -Q "${ours[@]}" quickshell kwin
echo "Indítsd újra: sudo reboot"
echo "Ha valami nem jó, vissza az átállás előttre: sudo aevum-restore restore $number"
echo "Napló: $log"
echo "============================================================"
