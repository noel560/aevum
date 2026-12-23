#!/bin/bash
# Makes the key that signs the packages of Aevum. Run it once, yourself, in your own terminal:
#   packaging/make-key.sh                       lists the drives that are plugged in
#   packaging/make-key.sh <drive 1> <drive 2>   makes the key and saves it on both
#
# Two keys are made. The main key only vouches for the other one; it leaves this computer on the two drives,
# locked with a password that gpg itself asks for. The signing key goes to GitHub as a secret that only the
# signing step sees, after an approval. Meanwhile both are in memory only, never on this computer's disk.
#
# Neither expires: an expired key would stop the updates of every machine at once. A stolen signing key is
# revoked with the main key.
set -euo pipefail

github=noel560/aevum
environment=signing
repo="$(cd "$(dirname "$0")/.." && pwd)"
keyring="$repo/packaging/aevum-keyring"

die() { echo "$*" >&2; exit 1; }
[ "$(id -u)" != 0 ] || die "Sima felhasználóként futtasd, sudo nélkül."

if [ $# != 2 ]; then
    echo "Két pendrive kell hozzá. Csatlakoztatva most:"
    lsblk -rno MOUNTPOINT,SIZE,RM,TRAN | awk '$1 ~ "^/(run/media|media|mnt)/" { print "  " $1 "  (" $2 ")"; n++ } END { if (!n) print "  (egy sem)" }' |
        while IFS= read -r line; do printf '%b\n' "$line"; done
    echo "Indítás:  packaging/make-key.sh \"<első pendrive>\" \"<második pendrive>\""
    exit 1
fi

# --- Everything is checked before anything is made ---
[ -t 0 ] || die "Rendes terminálból indítsd, mert a gpg jelszót kér."
[ ! -e "$keyring/aevum.gpg" ] || die "Már van kulcs ($keyring/aevum.gpg). Új kulccsal a meglévő gépek nem fogadnák el a frissítést."
[ -x /usr/bin/pinentry-curses ] || die "Hiányzik a pinentry csomag."
command -v gh >/dev/null || die "Hiányzik a github-cli csomag."
gh auth status >/dev/null 2>&1 || die "Előbb jelentkezz be a GitHubra: gh auth login"
[ "$(gh api "repos/$github" --jq .permissions.admin)" = true ] || die "Ezzel a GitHub-fiókkal nem kezelhető a $github."

devices=()
for drive in "$1" "$2"; do
    [ -d "$drive" ] && [ -w "$drive" ] || die "Nem írható mappa: $drive"
    case "$(stat -f -c %T "$drive")" in tmpfs | ramfs) die "Ez a memóriában van, kikapcsoláskor elveszne: $drive" ;; esac
    [ "$(stat -c %d "$drive")" != "$(stat -c %d "$HOME")" ] || die "Ez nem pendrive, hanem a gép saját lemeze: $drive"
    [ ! -e "$drive/aevum-key" ] || die "Már van rajta aevum-key mappa: $drive"
    devices+=("$(stat -c %d "$drive")")
done
[ "${devices[0]}" != "${devices[1]}" ] || die "A két mappa ugyanazon a meghajtón van. Két külön pendrive kell."

umask 077
[ -d "${XDG_RUNTIME_DIR:-}" ] && [ "$(stat -f -c %T "$XDG_RUNTIME_DIR")" = tmpfs ] || die "Nincs memóriában lévő mappa (XDG_RUNTIME_DIR)."
work="$(mktemp -d "$XDG_RUNTIME_DIR/aevum-key.XXXXXX")"
export GNUPGHOME="$work/gpg"
trap 'gpgconf --kill all 2>/dev/null || true; rm -rf "$work"' EXIT
trap 'exit 1' INT TERM HUP
mkdir "$GNUPGHOME"
cat >"$GNUPGHOME/gpg-agent.conf" <<END
pinentry-program /usr/bin/pinentry-curses
min-passphrase-len 12
default-cache-ttl 0
max-cache-ttl 0
END
GPG_TTY="$(tty)"
export GPG_TTY

# --- The keys, still without a password ---
echo "Kulcs készítése…"
gpg --quiet --batch --passphrase '' --quick-generate-key "Aevum packages" ed25519 cert never 2>/dev/null
main="$(gpg --batch --with-colons --list-keys | awk -F: '$1 == "fpr" { print $10; exit }')"
gpg --quiet --batch --passphrase '' --quick-add-key "$main" ed25519 sign never 2>/dev/null
signing="$(gpg --batch --with-colons --list-keys "$main" | awk -F: '$1 == "sub" { s = 1 } s && $1 == "fpr" { print $10; exit }')"
[ "${#main}" = 40 ] && [ "${#signing}" = 40 ] && [ "$main" != "$signing" ] || die "Nem sikerült a kulcs."

# What GitHub gets: the signing key alone. "gnu-dummy" is the empty place of the main key.
gpg --batch --armor --export-secret-subkeys "$signing!" >"$work/signing.asc"
gpg --batch --list-packets "$work/signing.asc" >"$work/packets" 2>/dev/null
[ "$(grep -c '^:secret key packet' "$work/packets")" = 1 ] && [ "$(grep -c '^:secret sub key packet' "$work/packets")" = 1 ] &&
    grep -A8 '^:secret key packet' "$work/packets" | grep -q gnu-dummy || die "A főkulcs is bekerült volna a GitHubra, ezért megálltam."

# --- The password of the main key ---
echo
echo "Most a gpg jelszót kér a főkulcshoz, kétszer. Legalább 12 karakter legyen."
echo "Ezt a jelszót senki nem tudja pótolni: írd fel, és ne a pendrive-ok mellé tedd."
read -rp "Folytatás: Enter "
gpg --quiet --change-passphrase "$main" || die "Nem lett jelszó, ezért nem készült kulcs."
# The seventh field: P is locked with a password, C is not.
gpg-connect-agent 'keyinfo --list' /bye | awk '$2 == "KEYINFO" { n++; if ($8 != "P") bad = 1 } END { exit !(n == 2 && !bad) }' ||
    die "A főkulcson nincs jelszó, ezért nem mentettem el semmit. Kezdd újra."

# --- The two drives ---
echo "A mentéshez a gpg még egyszer kéri a jelszót."
gpg --quiet --armor --export-secret-keys "$main" >"$work/aevum-main-key.asc" && [ -s "$work/aevum-main-key.asc" ] || die "Nem sikerült a mentés."
gpg --batch --list-packets "$work/aevum-main-key.asc" 2>/dev/null >"$work/packets"
[ "$(grep -c 'iter+salt S2K' "$work/packets")" = 2 ] || die "A mentett kulcs nincs jelszóval zárva, ezért megálltam."
gpg --batch --armor --export "$main" >"$work/aevum-public-key.asc"
cp "$GNUPGHOME/openpgp-revocs.d/$main.rev" "$work/aevum-revocation.txt"
cat >"$work/OLVASS-EL.txt" <<END
Az Aevum csomagjainak főkulcsa.
Ujjlenyomat: $main

aevum-main-key.asc     a főkulcs, jelszóval zárva. Ha az aláírókulcs kiszivárog, ezzel lehet visszavonni és újat adni.
aevum-revocation.txt   a főkulcs visszavonása. Csak akkor kell, ha maga a főkulcs veszett el vagy került idegenhez.
aevum-public-key.asc   a nyilvános kulcs.

Ne másold számítógépre vagy felhőbe. A két pendrive legyen két külön helyen.
END
for drive in "$1" "$2"; do
    mkdir "$drive/aevum-key"
    for file in aevum-main-key.asc aevum-public-key.asc aevum-revocation.txt OLVASS-EL.txt; do
        cp "$work/$file" "$drive/aevum-key/"
        sync "$drive/aevum-key/$file"
        cmp -s "$work/$file" "$drive/aevum-key/$file" || die "Hibás a mentés ezen: $drive"
    done
    echo "Mentve: $drive/aevum-key"
done

# --- GitHub: first the approval, then the secret that waits behind it ---
gh api -X PUT "repos/$github/environments/$environment" --input - >/dev/null <<END
{"reviewers": [{"type": "User", "id": $(gh api user --jq .id)}],
 "deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}}
END
gh api "repos/$github/environments/$environment/deployment-branch-policies" --jq '.branch_policies[].name' | grep -qx main ||
    gh api -X POST "repos/$github/environments/$environment/deployment-branch-policies" -f name=main >/dev/null
gh api "repos/$github/environments/$environment" --jq '.protection_rules[].type' | grep -qx required_reviewers ||
    die "A GitHubon nem sikerült a jóváhagyás beállítása, ezért az aláírókulcs nem ment fel."
gh secret set AEVUM_SIGNING_KEY --repo "$github" --env "$environment" <"$work/signing.asc"

# --- The public half, for the aevum-keyring package ---
umask 022
gpg --batch --export "$main" >"$keyring/aevum.gpg"
echo "$main:4:" >"$keyring/aevum-trusted"
: >"$keyring/aevum-revoked"
chmod 644 "$keyring"/aevum{.gpg,-trusted,-revoked}

echo
echo "Kész. A kulcs ujjlenyomata: $main"
echo "Válaszd le mindkét pendrive-ot, és tedd őket két külön helyre."
echo "A repóba csak a nyilvános kulcs került (packaging/aevum-keyring), azt lehet commitolni."
