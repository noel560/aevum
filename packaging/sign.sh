#!/bin/bash
# Signs a folder of packages and makes the signed package list of them. Runs in the signing step on GitHub.
#   AEVUM_SIGNING_KEY=<secret key> packaging/sign.sh <folder>
# The folder has the packages, and the lists of Arch (core.db, extra.db, multilib.db) they were built with.
# A package that already has a signature keeps it. In the end everything is checked with the public key that
# the machines have (packaging/aevum-keyring), so a wrong key cannot get out.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
cd "${1:?a folder is needed}"
: "${AEVUM_SIGNING_KEY:?no signing key}"

GNUPGHOME="$(mktemp -d)"
export GNUPGHOME
trap 'gpgconf --kill all 2>/dev/null || true; rm -rf "$GNUPGHOME"' EXIT
gpg --batch --quiet --import <<<"$AEVUM_SIGNING_KEY"
unset AEVUM_SIGNING_KEY
key="$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1 == "ssb" { s = 1 } s && $1 == "fpr" { print $10; exit }')"
[ -n "$key" ] || { echo "No signing key in the secret." >&2; exit 1; }
sign() { gpg --batch --yes --quiet --no-armor --local-user "$key!" --detach-sign --output "$1.sig" "$1"; }

shopt -s nullglob
packages=(*.pkg.tar.zst)
[ "${#packages[@]}" -gt 0 ] || { echo "No packages." >&2; exit 1; }
for file in "${packages[@]}"; do [ -e "$file.sig" ] || sign "$file"; done

rm -f aevum.{db,files}*
repo-add --quiet aevum.db.tar.gz "${packages[@]}"
# A release has no links: the lists go there under the names pacman asks for.
for list in aevum.db aevum.files; do
    rm "$list"
    mv "$list.tar.gz" "$list"
done
rm -f aevum.*.old
for list in core extra multilib; do [ -s "$list.db" ] || { echo "Missing: $list.db" >&2; exit 1; }; done
for file in *.db *.files; do sign "$file"; done

for file in *.pkg.tar.zst *.db *.files; do
    gpgv --quiet --keyring "$here/aevum-keyring/aevum.gpg" "$file.sig" "$file" 2>/dev/null ||
        { echo "Not signed with the key of Aevum: $file" >&2; exit 1; }
done
echo "Signed and checked: ${#packages[@]} packages, $(echo *.db)"
