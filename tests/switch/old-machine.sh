#!/bin/bash
# Makes an old machine of a test machine that has the developer install: goes back to an old Arch (KWin 6.8.3,
# Qt 6.12.0), and puts in our packages built for that. After it the machine updates from the real releases, so
# the update over a new KWin can be tried on a real desktop, from the Update page.
#   sudo tests/switch/old-machine.sh      from a console, logged out of Aevum
# ONLY where everything can be thrown away afterwards (a VMware snapshot): the old packages are signed with a
# throwaway key, which the machine then trusts. The packages: tests/switch/run.sh old ~/.cache/aevum/release-old
# Log: /var/log/aevum-old.log
#   AEVUM_SWITCH_DATE=<date>     default: 2026/11/20, the one the packages were built for
set -euo pipefail

[ "$(id -u)" = 0 ] && [ -n "${SUDO_USER:-}" ] || { echo "Sima felhasználóból, sudo-val futtasd: sudo $0" >&2; exit 1; }
repo="$(cd "$(dirname "$0")/../.." && pwd)"
export LC_ALL=C.UTF-8
packages="$(getent passwd "$SUDO_USER" | cut -d: -f6)/.cache/aevum/release-old"
date="${AEVUM_SWITCH_DATE:-2026/11/20}"
work=/var/lib/aevum-old
stop() { printf '\nHIBA: %s\n' "$*"; exit 1; }

# --- Nothing has changed until the question
if pacman -Qq aevum-desktop >/dev/null 2>&1 || [ ! -d /usr/local/lib/aevum ]; then
    stop "Ez nem az „A” pillanatkép állapota: itt már a csomagok vannak fent. Semmi nem változott."
fi
for session in /run/user/*/aevum-session.pid; do
    if [ -e "$session" ] && kill -0 "$(cat "$session")" 2>/dev/null; then stop "Az Aevum munkamenet fut. Jelentkezz ki belőle. Semmi nem változott."; fi
done
compgen -G "$packages/aevum-effects-*.pkg.tar.zst" >/dev/null || stop "Nincsenek meg a régi csomagok: $packages. Semmi nem változott."
echo "Ez a gépet egy RÉGI állapotba teszi, csak próbára. Utána a VMware-ben a legutolsó pillanatképre („C”) kell visszaállni."
read -rp "Megvan a „C” pillanatkép, és folytathatom? Írd be, hogy igen: " answer
[ "$answer" = igen ] || stop "Leállítva, semmi nem változott."

exec > >(trap '' TERM HUP; exec tee -ia /var/log/aevum-old.log) 2>&1
trap 'code=$?; if [ $code != 0 ]; then echo; echo "A régi állapot NEM készült el. Állj vissza a VMware-ben a „C” pillanatképre. Napló: /var/log/aevum-old.log"; sleep 0.3; fi' EXIT

printf '\n== 1/3 A régi csomagok előkészítése\n'
rm -rf "$work"
install -d "$work/release" "$work/repo"
cp "$packages"/*.pkg.tar.zst "$packages"/{core,extra,multilib}.db "$work/release/"
tar -C "$repo" --exclude=./tools --exclude=./.git -c . | tar -C "$work/repo" --no-same-owner -x
key_dir="$work/repo/packaging/aevum-keyring"
export GNUPGHOME="$work/gpg"
install -dm700 "$GNUPGHOME"
gpg --batch --quiet --passphrase '' --quick-generate-key "Throwaway" ed25519 cert never
key="$(gpg --batch --with-colons --list-keys | awk -F: '$1 == "fpr" { print $10; exit }')"
gpg --batch --quiet --passphrase '' --quick-add-key "$key" ed25519 sign never
gpg --batch --export "$key" >"$key_dir/aevum.gpg"
echo "$key:4:" >"$key_dir/aevum-trusted"
AEVUM_SIGNING_KEY="$(gpg --batch --armor --export-secret-subkeys)" AEVUM_PUBLIC_KEY="$key_dir/aevum.gpg" "$repo/packaging/sign.sh" "$work/release"
gpgconf --kill all
unset GNUPGHOME
sed -i -E "s/(Ujjlenyomat: \`)[0-9A-F]{40}/\1$key/" "$work/repo/session/csomagtarolo.md"
sed -i "s|https://github.com/.*|file://$work/release|" "$work/repo/packaging/repositories.conf"
# As old as it pretends to be: pacman does not take a list that is older than what it has.
touch -d "${date//\//-}" "$work"/release/*
# Of the same names, signed by someone else.
for file in "$work"/release/*.pkg.tar.zst; do rm -f "/var/cache/pacman/pkg/$(basename "$file")"{,.sig}; done

printf '\n== 2/3 Vissza a régi Archra (%s), nagy letöltés\n' "$date"
awk '/^[ \t]*\[/ { drop = $0 !~ /\[options\]/ } !drop' /etc/pacman.conf >"$work/pacman.conf"
printf '\n[%s]\nServer = https://archive.archlinux.org/repos/%s/$repo/os/$arch\n' core "$date" extra "$date" >>"$work/pacman.conf"
old_arch() { setsid --wait pacman --config "$work/pacman.conf" --noconfirm "$@" </dev/null; }
# Twice, as the archive may drop a connection; what has arrived is kept.
old_arch -Syy || old_arch -Syy || stop "A régi listák nem tölthetők le."
old_arch -Suuw || old_arch -Suuw || stop "A régi csomagok nem tölthetők le."
old_arch -Suu || stop "A visszalépés nem sikerült."

printf '\n== 3/3 Átállás a régi csomagokra\n'
"$work/repo/session/switch-to-packages.sh" || stop "Az átállás nem sikerült."
# From here on it is a machine that has not been updated for long: the real releases, the real key.
install -m644 "$repo/packaging/repositories.conf" /etc/pacman.d/aevum-repositories.conf

printf '\n== Ellenőrzés\n'
pacman -Q kwin qt6-base aevum-effects quickshell
[[ "$(pacman -Q kwin)" == "kwin 6.8.3-"* ]] || [ -n "${AEVUM_SWITCH_DATE:-}" ] || stop "Nem a régi KWin van fent."
updates="$(runuser -u "$SUDO_USER" -- env -i HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)" PATH=/usr/bin LC_ALL=C.UTF-8 aevum-update check)" ||
    { echo "$updates"; stop "A frissítő segéd nem éri el az igazi kiadást."; }
grep -P '^update\t(kwin|aevum-effects|aevum-shell)\t' <<<"$updates"
! grep '^question' <<<"$updates" || stop "A frissítés kérdezne valamit."
printf '\nKÉSZ, ez most egy régi gép: %s frissítés vár rá. Indítsd újra: sudo reboot\n' "$(grep -c '^update' <<<"$updates")"
