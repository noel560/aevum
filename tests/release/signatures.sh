#!/bin/bash
# What pacman takes and what it refuses with the settings of our machines (packaging/repositories.conf), with
# small lists and throwaway keys on a server of its own. Nothing of the real system is touched, no internet is
# needed. A few seconds.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
export LC_ALL=C.UTF-8
if [ "${1:-}" != --inside ]; then
    exec timeout 100 unshare $([ "$(id -u)" = 0 ] || echo --map-auto -r) --net --mount --pid --fork --kill-child --mount-proc "$0" --inside
fi
ip link set lo up
W="$(mktemp -d /var/tmp/aevum-signatures.XXXXXX)"
trap 'rm -rf "${W:?}"' EXIT
cd "$W"
mkdir -p www local cache good bad
chmod 700 good bad
gpg_as() { GNUPGHOME="$W/$1" gpg --batch --yes --quiet "${@:2}" 2>/dev/null; }
for who in good bad; do
    gpg_as $who --passphrase '' --quick-generate-key $who ed25519 sign never
    gpg_as $who --export >$who.gpg
done
key="$(gpg_as good --with-colons --list-keys | awk -F: '$1 == "fpr" { print $10; exit }')"
{
    pacman-key --gpgdir "$W/keys" --init
    # The stranger's key is there too, only nobody vouches for it.
    pacman-key --gpgdir "$W/keys" --add good.gpg bad.gpg
    pacman-key --gpgdir "$W/keys" --lsign-key "$key"
} >keys.log 2>&1 || { cat keys.log; exit 1; }

python3 -m http.server --directory www --bind 127.0.0.1 8957 >/dev/null 2>&1 &
settings() {  # settings <SigLevel of the lists of Arch>
    { printf '[options]\nArchitecture = auto\n'
      sed "s|^CacheServer.*||; s|^Server = https://archive.*||; s|https://github.com/.*|http://127.0.0.1:8957|; s/DatabaseNever/$1/" \
          "$here/../../packaging/repositories.conf"; } >"$W/pacman.conf"
}
sync() { pacman --disable-sandbox --noconfirm --config pacman.conf --dbpath "$W/db" --gpgdir "$W/keys" --cachedir "$W/cache" --logfile /dev/null "$@" >out 2>&1 </dev/null; }
count=0
# list <repository> <version> [signer]: a new list with one package in it.
list() {
    local dir name="p-$1"; dir="$(mktemp -d)"
    printf '%s\n' "pkgname = $name" "pkgbase = $name" "pkgver = $2" "pkgdesc = x" "url = x" "builddate = 1" "packager = x" "size = 1" "arch = any" >"$dir/.PKGINFO"
    (cd "$dir" && bsdtar -cf - .PKGINFO | zstd -q >"$W/$name-$2-any.pkg.tar.zst")
    rm -f "$1".db* "$1".files*
    repo-add -q "$1.db.tar.gz" "$name-$2-any.pkg.tar.zst" >/dev/null 2>&1
    rm -f "www/$1.db.sig"; cp "$1.db.tar.gz" "www/$1.db"
    # pacman asks for newer ones by the second.
    count=$((count + 1)); touch -d "@$((1700000000 + count))" "www/$1.db"
    [ -z "${3:-}" ] || gpg_as "$3" --detach-sign "www/$1.db"
}
# A machine that has got everything signed, as in our first release.
machine() {
    rm -rf db; mkdir -p db/local
    local r; for r in aevum core extra multilib; do list $r 1-1 good; done
    sync -Sy || { cat out; echo "the starting state does not work"; exit 1; }
}
code=0
is() {  # is <what> <expected version of the package, or "refused"> <repository>
    local got=refused
    if [ -z "${refused:-}" ] && sync -S --print --print-format %v "$3/p-$3"; then got="$(tail -1 out)"; fi
    if [ "$got" = "$2" ]; then echo "OK    $1"; else echo "FAIL  $1: $got, expected: $2"; cat out; code=1; fi
}
update() { refused=; sync -Sy || refused=1; }

settings DatabaseNever
machine
is "signed own list is accepted" 1-1 aevum
machine; list aevum 2-1; update; is "own list without a signature is refused" refused aevum
machine; list aevum 2-1 bad; update; is "own list signed by a stranger is refused" refused aevum
machine; cp www/aevum.db.sig s; list aevum 2-1; cp s www/aevum.db.sig; update; is "changed own list with the old signature is refused" refused aevum
rm -rf db; mkdir -p db/local; list aevum 2-1; update; is "own list without a signature is refused on a new machine" refused aevum
machine; list aevum 2-1 good; list core 2-1; list extra 2-1; update
is "signed own list beside unsigned ones of Arch" 2-1 aevum
is "unsigned list of Arch is accepted" 2-1 core

# The step from signed to unsigned lists of Arch, on a machine where the signatures have stayed.
signed_machine() { settings DatabaseOptional; machine; [ -e db/sync/core.db.sig ] || { echo "no signature was left"; exit 1; }; }
signed_machine; settings DatabaseNever; update; is "left signature, the same list" 1-1 core
signed_machine; settings DatabaseNever; list core 2-1; list extra 2-1; update; is "left signature, new unsigned list" 2-1 core
# Why it is not DatabaseOptional. If this one ever fails, pacman has learnt to handle it.
signed_machine; list core 2-1; update; is "(with DatabaseOptional the left signature would stop it)" refused core
exit $code
