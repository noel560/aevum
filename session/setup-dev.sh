#!/bin/bash
# Turns a fresh base system (session/install-arch.sh) into a running Aevum, from the cloned repo:
# runs every installer in the right order. Can be run again.
#   session/setup-dev.sh        as the regular user, without sudo
set -euo pipefail

[ "$(id -u)" != 0 ] || { echo "Sima felhasználóként futtasd, sudo nélkül." >&2; exit 1; }
here="$(cd "$(dirname "$0")" && pwd)"

step() {
    printf '\n\e[1m== %s\e[0m\n' "$1"
    shift
    "$@" || { printf '\n\e[1;31mItt állt meg: %s\e[0m\nA fenti sorok mutatják az okot. Újra elindítható.\n' "$*" >&2; exit 1; }
}

echo "Az elején a jelszavadat kéri (gépelés közben nem látszik), később is kérheti még."
sudo -v
step "Quickshell a mostani Qt-hoz" "$here/build-quickshell.sh"
step "A munkamenet, a segédek, ikonok és kurzor" sudo "$here/install-dev.sh"
step "Üveg effekt" sudo "$here/install-glass.sh"
step "Telítettség effekt" sudo "$here/install-saturation.sh"
step "Ablakkeret" sudo "$here/install-decoration.sh"
step "Zárképernyő" sudo "$here/install-lock.sh"
step "Bejelentkező" sudo "$here/install-login.sh"
step "Bejelentkező bekapcsolása" sudo "$here/install-login.sh" --enable
# The last one: the first backup is then of the finished system.
step "Automatikus mentés" sudo "$here/install-backup.sh"

printf '\n\e[1mMinden kész.\e[0m Indítsd újra a gépet, és a bejelentkezőn válaszd az Aevum munkamenetet.\n'
