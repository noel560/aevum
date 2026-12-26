#!/bin/bash
# aevum-update (tools/update) with the real pacman: small packages of our own over HTTP, installed into
# a throwaway system, where only /usr is the real one (read-only). Snapper, findmnt and df are
# stand-ins, systemd is not there. No rights, no internet needed, nothing of the real system is
# touched. Takes about a quarter of a minute.
#
#   tests/update/run.sh [test]…     (default: all; the names: grep "^test_" in this file)
#
#   AEVUM_UPDATE_HELPER=<program>   default: tools/target/release/aevum-update
#   KEEP=1                          the folder of the tests stays
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
export LC_ALL=C.UTF-8
port=8931

if [ "${1:-}" != --inside ]; then
    helper="${AEVUM_UPDATE_HELPER:-$here/../../tools/target/release/aevum-update}"
    [ -x "$helper" ] || { echo "Nincs lefordítva: $helper (cargo build --release -p aevum-update)" >&2; exit 1; }
    work="$(mktemp -d)"
    [ $# != 0 ] || set -- $(sed -n 's/^\(test_[a-z_]*\)().*/\1/p' "$here/run.sh")
    # Each test in namespaces of its own (also of the network), so they do not see each other, and
    # whatever is left running or mounted ends with it. Several at a time.
    one() {
        mkdir "$1/$3"; cp "$2" "$1/$3/aevum-update"
        unshare --map-auto -r --mount --net --pid --fork --kill-child --mount-proc "$0" --inside "$1/$3" "$3" >"$1/$3.out" 2>&1
        local code=$?
        cat "$1/$3.out"
        return $code
    }
    export -f one
    code=0
    printf '%s\n' "$@" | xargs -P "$(nproc)" -I{} bash -c 'one "$1" "$2" "$3"' "$here/run.sh" "$work" "$helper" {} || code=1
    if [ -n "${KEEP:-}" ]; then echo "$work"; else unshare --map-auto -r rm -rf --one-file-system "${work:?}"; fi
    exit $code
fi

work="${2:?}"; shift 2
root="$work/root" www="$work/www" built=0

# ---- packages

# package <name> <version> [line of .PKGINFO]…: a package with one file, /opt/<name>, or $files.
package() {
    local name="$1" version="$2" dir file; shift 2
    dir="$(mktemp -d "$work/pkg.XXXX")"
    mkdir "$dir/opt"
    for file in ${files:-$name}; do echo "$version" >"$dir/opt/$file"; done
    [ -z "${size:-}" ] || head -c "$size" /dev/urandom >"$dir/opt/$name.data"
    [ -z "${script:-}" ] || echo "$script" >"$dir/.INSTALL"
    {
        printf '%s = %s\n' pkgname "$name" pkgbase "$name" pkgver "$version" pkgdesc test url x builddate 1 packager x \
            size "${claimed:-$(du -sb "$dir/opt" | cut -f1)}" arch any
        [ $# = 0 ] || printf '%s\n' "$@"
    } >"$dir/.PKGINFO"
    (cd "$dir" && bsdtar -cf - .PKGINFO $([ -z "${script:-}" ] || echo .INSTALL) opt | zstd -q >"$www/$name-$version-any.pkg.tar.zst")
    # The list has the newest one of each.
    repo-add -q "$www/toy.db.tar.gz" "$www/$name-$version-any.pkg.tar.zst" >/dev/null 2>&1
    # pacman asks for newer ones by the second.
    built=$((built + 1)); touch -d "@$((1700000000 + built))" "$www/toy.db.tar.gz"
}

# ---- the throwaway system

in_root() { chroot "$root" /usr/bin/env -i PATH=/usr/bin LC_ALL=C.UTF-8 HOME=/root "$@"; }

setup() {
    mkdir -p "$root" "$www"
    mkdir -p "$root"/{usr,etc,opt,proc,dev,run,tmp,root,.snapshots} "$root"/var/{lib/pacman/{local,sync},cache/pacman/pkg,log}
    # pacman looks for the mount its files are on.
    mount --bind "$root" "$root"
    ln -s usr/bin "$root/bin"; ln -s usr/lib "$root/lib"; ln -s usr/lib "$root/lib64"
    mount --bind /usr "$root/usr"; mount -o remount,ro,bind "$root/usr"
    # The hooks of the real system are for its packages.
    mkdir -p "$work/hooks"; mount --bind "$work/hooks" "$root/usr/share/libalpm/hooks"
    mount --rbind /dev "$root/dev"; mount -t proc proc "$root/proc"
    chmod 1777 "$root/tmp"; ln -s ../proc/self/mounts "$root/etc/mtab"
    cp /etc/{passwd,group,ld.so.cache} "$root/etc/"
    cp "$here/../../session/backup/snap-pac.ini" "$root/etc/"
    cat >"$root/etc/pacman.conf" <<-C
	[options]
	Architecture = auto
	CheckSpace
	ParallelDownloads = 5
	DownloadUser = alpm
	SigLevel = Never
	HookDir = /etc/pacman.d/hooks
	[toy]
	Server = http://127.0.0.1:$port
	C
    cat >"$work/snapper" <<-'C'
	#!/bin/bash
	# Backups are copies of /opt and pacman's database.
	echo "$*" >>/var/log/snapper
	[ ! -e /tmp/no-backup ] || { echo "IO error" >&2; exit 1; }
	case " $* " in
	*" delete "*) mv "/.snapshots/${@: -1}" /tmp/ ;;
	*)
	    n=$(($(cat /var/log/number 2>/dev/null || echo 0) + 1)); echo $n >/var/log/number
	    mkdir -p /.snapshots/$n/snapshot/{usr,var/lib}
	    cp -a /opt /.snapshots/$n/snapshot/; cp -a /var/lib/. /.snapshots/$n/snapshot/var/lib/
	    [[ " $* " != *" --print-number "* ]] || echo $n ;;
	esac
	C
    printf '#!/bin/bash\n[ ! -e /tmp/root ] || { cat /tmp/root; exit; }\necho /@\n' >"$work/findmnt"
    printf '#!/bin/bash\necho Avail\ncat /tmp/free 2>/dev/null || echo 99999999999\n' >"$work/df"
    chmod 755 "$work"/{snapper,findmnt,df,aevum-update} "$work" "$root" "$www"
    local program
    for program in snapper findmnt df; do mount --bind "$work/$program" "$root/usr/bin/$program"; done
    cp "$work/aevum-update" "$root/root/aevum-update"
    helper=/root/aevum-update
}

# start <package>…: the system with these installed.
start() { in_root pacman -Sy --noconfirm "$@" >"$work/out" 2>&1 || fail "a kiinduló rendszer nem jött létre"; }
install() { in_root $helper run install >"$work/out" 2>&1; }
status() { in_root $helper status; }
version() { in_root pacman -Q "$1" 2>/dev/null | cut -d' ' -f2; }
lists() { (cd "$root/var/lib/pacman/sync" && stat -c '%n %Y' ./* && sha1sum ./*); }

# ---- checking

fail() {
    echo "  HIBA (sorok: ${BASH_LINENO[*]}): $*"
    if [ -e "$work/out" ]; then tail -30 "$work/out" | sed 's/^/    | /'; fi
    status | sed 's/^/    > /'
    exit 1
}
is() { [ "$1" = "$2" ] || fail "„$1”, várt: „$2”"; }
says() { status | grep -qxF -- "$1" || fail "a státuszban nincs: $1"; }
silent() { ! status | grep -q -- "$1" || fail "a státuszban van: $1"; }
# Nothing of the system has changed: neither packages nor lists nor backups.
state() { in_root pacman -Q; lists; ls "$root/.snapshots"; ls "$root/var/lib/aevum-update" 2>/dev/null || true; }
unchanged() { is "$(state)" "$before"; }
# until_status <pattern>: waits for the job in the background to get there.
until_status() {
    local n
    for n in $(seq 100); do ! grep -qE "$1" "$root/run/aevum-update/status" 2>/dev/null || return 0; sleep 0.1; done
    fail "nem jutott el idáig: $1"
}

# ---- the tests

test_update() {
    package a 1-1; package b 1-1; package linux 1-1; start a b linux
    install || fail "nem sikerült"; says "phase	done"; says "updated	0"; is "$(ls "$root/.snapshots")" ""
    package a 2-1 "depend = c"; package c 1-1; package linux 2-1
    install || fail "nem sikerült"
    is "$(version a) $(version b) $(version c) $(version linux)" "2-1 1-1 1-1 2-1"
    says "phase	done"; says "updated	3"; says restart; silent problem; silent interrupted
    is "$(ls "$root/.snapshots" | xargs)" "1 2"
    is "$(cat "$root/.snapshots/1/snapshot/opt/a" "$root/.snapshots/2/snapshot/opt/a" | xargs)" "1-1 2-1"
    grep -q -- "pre .*important=yes" "$root/var/log/snapper" || fail "nem fontos"
    grep -q -- "post --pre-number 1 .*important=yes" "$root/var/log/snapper" || fail "nincs párja"
    # No mark in either backup, so neither looks unfinished after a restore.
    ! ls "$root"/.snapshots/*/snapshot/var/lib/aevum-update/interrupted 2>/dev/null || fail "jelölés a mentésben"
    is "$(in_root pacman -Qqd)" c
}

test_small_update_is_not_important() {
    package a 1-1; start a; package a 2-1
    install || fail "nem sikerült"; is "$(version a)" 2-1; silent restart
    ! grep -q important "$root/var/log/snapper" || fail "fontos"
}

test_download_only() {
    package a 1-1; start a; package a 2-1
    in_root mkdir -p /var/lib/aevum-update; before="$(state)"
    in_root $helper run download >"$work/out" 2>&1 || fail "nem sikerült"
    unchanged; says "job	download"; says "phase	done"
    [ -e "$root/var/cache/pacman/pkg/a-2-1-any.pkg.tar.zst" ] || fail "nincs letöltve"
    # What is downloaded is enough, even if the server has lost it.
    mv "$www"/a-2-1* "$work/"; install || fail "nem sikerült"; is "$(version a)" 2-1
}

test_check() {
    package a 1-1; package old 1-1; package qt6-base 6.1-1; start a old qt6-base
    is "$(in_root $helper check)" ""
    before="$(state)"
    package a 2-1; package qt6-base 6.2-1
    in_root $helper check >"$work/out" || fail "nem sikerült"; unchanged
    grep -qE "^update	a	1-1	2-1	[0-9]+	toy$" "$work/out" || fail "nincs a"
    grep -qx restart "$work/out" || fail restart; grep -qx "rebuild	quickshell" "$work/out" || fail rebuild
    package new 1-1 "replaces = old" "conflict = old"
    in_root $helper check >"$work/out" || fail "nem sikerült"
    grep -qx "question	Replace old with toy/new?" "$work/out" || fail "nincs kérdés"
    : >"$work/offline"
    ! in_root $helper check >"$work/out" 2>&1 || fail "sikerült"
    grep -qx "error	network" "$work/out" || fail "nem hálózat"
}

test_old_lists() {
    package a 1-1; start a
    # Other sources than our releases may have any time.
    is "$(in_root $helper check)" ""
    sed -i 's/^\[toy\]/[aevum]/' "$root/etc/pacman.conf"; mv "$www/toy.db" "$www/aevum.db"
    touch -hd '-13 days' "$www/aevum.db"; touch -d '-13 days' "$www/toy.db.tar.gz"
    is "$(in_root $helper check)" ""
    touch -d '-12 days' "$www/toy.db.tar.gz"
    is "$(in_root $helper check)" ""
    touch -d '-20 days' "$root"/root/.cache/aevum/update/sync/aevum.db; : >"$work/offline"
    ! in_root $helper check >"$work/out" 2>/dev/null || fail "sikerült"
    is "$(head -2 "$work/out" | xargs)" "old 20 error network"
}

test_news() {
    package aevum-shell 0.1.r5-1; start aevum-shell; package aevum-shell 0.1.r9-1
    sed -i 's/^\[toy\]/[aevum]/' "$root/etc/pacman.conf"; mv "$www/toy.db" "$www/aevum.db"
    # Without a release log the check is as good.
    in_root $helper check >"$work/out" 2>&1 || fail "nem sikerült"
    ! grep -q "^change" "$work/out" || fail "napló nélkül is írt változást"
    printf '%s\t%s\t%s\n' 11 later L 9 new "új" 7 middle M 5 had H >"$www/aevum-changes.tsv"
    in_root $helper check >"$work/out" 2>&1 || fail "nem sikerült"
    is "$(grep "^change" "$work/out")" "change	new	új
change	middle	M"
}

test_release_changes_while_downloading() {
    package a 1-1; start a; package a 2-1
    # The next release comes out just when the package of the earlier one is asked for.
    cp -a "$www" "$work/now"; package a 3-1; rm "$www"/a-2-1*; mv "$www" "$work/next"; mv "$work/now" "$www"
    echo a-2-1 >"$work/swap"
    install || fail "nem sikerült"
    is "$(version a)" 3-1; grep -q "^Once more" "$root/var/log/aevum-update/install.log" || fail "nem kezdte újra"
}

test_replacement() {
    package old 1-1; package a 1-1; start old a
    package new 1-1 "replaces = old" "conflict = old"; package a 2-1
    before="$(state)"
    ! install || fail "sikerült"; unchanged; says "error	question"; says "detail	Replace old with toy/new?"
}

test_conflict() {
    package a 1-1; package b 1-1; start a b
    package a 2-1 "conflict = b"
    before="$(state)"
    ! install || fail "sikerült"; unchanged; status | grep -qE "^error	(question|dependencies)$" || fail "más ok"
}

test_missing_dependency() {
    package a 1-1; start a; package a 2-1 "depend = nowhere"
    before="$(state)"
    ! install || fail "sikerült"; unchanged; says "error	dependencies"; status | grep -q "^detail	.*nowhere" || fail "nincs ok"
}

test_file_in_the_way() {
    package a 1-1; start a; files="a stray" package a 2-1; echo mine >"$root/opt/stray"
    before="$(state)"
    ! install || fail "sikerült"; unchanged; says "error	files"; status | grep -q "^detail	.*/opt/stray exists" || fail "nincs ok"
    is "$(cat "$root/opt/stray")" mine
}

test_no_network() {
    package a 1-1; start a; package a 2-1; before="$(state)"
    : >"$work/offline"
    ! install || fail "sikerült"; unchanged; says "error	network"
    rm "$work/offline"
    # The lists arrive, the package does not.
    mv "$www/a-2-1-any.pkg.tar.zst" "$work/"
    ! install || fail "sikerült"; unchanged; says "error	network"
    # Cut off in the middle of the package.
    size=3000000 package a 3-1; echo a-3-1 >"$work/cut"
    ! install || fail "sikerült"; unchanged; says "phase	failed"
    rm "$work/cut"; install || fail "utána sem sikerült"; is "$(version a)" 3-1
}

test_damaged_package() {
    package a 1-1; start a; package a 2-1; before="$(state)"
    head -c "$(stat -c %s "$www/a-2-1-any.pkg.tar.zst")" /dev/zero >"$www/bad"; mv "$www/bad" "$www/a-2-1-any.pkg.tar.zst"
    ! install || fail "sikerült"; unchanged; says "error	signature"
}

test_little_space() {
    package a 1-1; start a; claimed=5000000000 package a 2-1; before="$(state)"
    echo 5500000000 >"$root/tmp/free"
    ! install || fail "sikerült"; unchanged; says "error	space"
    [ ! -e "$root/var/cache/pacman/pkg/a-2-1-any.pkg.tar.zst" ] || fail "letöltötte"
}

test_no_backup_no_update() {
    package a 1-1; start a; package a 2-1; before="$(state)"
    : >"$root/tmp/no-backup"
    ! install || fail "sikerült"; unchanged; says "error	backup"
}

test_other_system() {
    package a 1-1; start a; package a 2-1; before="$(state)"
    echo /@elozo >"$root/tmp/root"
    ! install || fail "sikerült"; unchanged; says "error	layout"
}

test_pacman_lock() {
    package a 1-1; start a; package a 2-1; before="$(state)"
    : >"$root/var/lib/pacman/db.lck"
    ! install || fail "sikerült"; unchanged; says "error	busy"
    # From before the start of the computer: nobody holds it.
    touch -d 2001-01-01 "$root/var/lib/pacman/db.lck"
    install || fail "nem sikerült"; is "$(version a)" 2-1
}

test_stopping_the_download() {
    package a 1-1; start a; size=20000000 package a 2-1; before="$(state)"
    echo 2000000 >"$work/slow"
    install & job=$!
    until_status "^progress	[1-9]"
    says "phase	downloading"
    pkill -TERM -x aevum-update
    wait $job || fail "hiba"
    unchanged; says "phase	cancelled"
    # What systemd does with the rest of the service.
    pkill -KILL -x pacman || true
    while pgrep -x pacman >/dev/null; do sleep 0.1; done
    rm "$work/slow"; install || fail "utána sem sikerült"; is "$(version a)" 2-1
    # pacman itself leaves an empty folder there; the half package is what must not stay.
    ! compgen -G "$root/var/cache/pacman/pkg/download-*/*" >/dev/null || fail "ottmaradt letöltés"
}

test_install_waits_for_download() {
    package a 1-1; start a; size=3000000 package a 2-1
    echo 1500000 >"$work/slow"
    in_root $helper run download >/dev/null 2>&1 &
    until_status "^phase	downloading"
    ! in_root $helper run download >"$work/out" 2>&1 || fail "kettő egyszerre"
    install || fail "nem sikerült"; is "$(version a)" 2-1; says "job	install"
}

test_shutdown_while_installing() {
    package a 1-1; package b 1-1; start a b
    script='post_upgrade() { sleep 3; }' package a 2-1; package b 2-1
    install & job=$!
    until_status "^package	a"
    pkill -TERM -x aevum-update
    wait $job || fail "hiba"
    is "$(version a) $(version b)" "2-1 2-1"; says "phase	done"; silent interrupted
}

test_cut_in_half() {
    package a 1-1; package linux 1-1; package z 1-1; start a linux z; in_root pacman -D --asdeps a >/dev/null
    # Killed after files of linux are there, before pacman has noted it: as if the power went.
    package a 2-1; package z 2-1 "depend = new"; package new 1-1
    size=400000000 package linux 2-1
    install & job=$!
    for n in $(seq 600); do [ ! -e "$root/opt/linux.data" ] || break; sleep 0.05; done
    pkill -KILL -x aevum-update; pkill -KILL -x pacman
    wait $job || true
    says "phase	failed"; says "error	interrupted"; says "interrupted	1"
    [ -e "$root/var/lib/pacman/db.lck" ] || fail "nem volt félbeszakítva"
    [ ! -e "$root/var/lib/pacman/local/linux-2-1/desc" ] || fail "nem volt félbevágva"
    # After the restart.
    rm "$root/run/aevum-update/status"; is "$(status)" "interrupted	1"
    # Even if nothing works at first, the mark stays.
    : >"$work/offline"; ! install || fail "sikerült"; says "interrupted	1"; rm "$work/offline"
    install || fail "nem sikerült"
    is "$(version a) $(version linux) $(version z) $(version new)" "2-1 2-1 2-1 1-1"
    silent interrupted; says "phase	done"; says restart
    is "$(in_root pacman -Qqd | xargs)" "a new"
    is "$(in_root pacman -Qk 2>&1 | grep -v ' 0 missing')" ""
    # The good backup stayed the one to go back to.
    is "$(ls "$root/.snapshots" | xargs)" "1 2"; is "$(cat "$root/.snapshots/1/snapshot/opt/linux")" 1-1
}

test_failed_hook() {
    package a 1-1; start a; package a 2-1; mkdir -p "$root/etc/pacman.d/hooks"
    printf '[Trigger]\nOperation = Upgrade\nType = Package\nTarget = a\n[Action]\nWhen = PostTransaction\nExec = /usr/bin/false\n' >"$root/etc/pacman.d/hooks/bad.hook"
    install || fail "nem sikerült"; says "phase	done"; status | grep -q "^problem	error: command failed" || fail "nem szólt"
}

test_hook_that_forbids_it() {
    package a 1-1; start a; package a 2-1; mkdir -p "$root/etc/pacman.d/hooks"; before="$(state)"
    printf '[Trigger]\nOperation = Upgrade\nType = Package\nTarget = a\n[Action]\nWhen = PreTransaction\nExec = /usr/bin/false\nAbortOnFail\n' >"$root/etc/pacman.d/hooks/bad.hook"
    ! install || fail "sikerült"; unchanged; says "phase	failed"; silent interrupted
}

test_keyring_first() {
    package archlinux-keyring 1-1; package a 1-1; start archlinux-keyring a
    package archlinux-keyring 2-1; package a 2-1
    install || fail "nem sikerült"; is "$(version archlinux-keyring) $(version a)" "2-1 2-1"; says "updated	1"
    is "$(ls "$root/.snapshots" | xargs)" "1 2"
}

# ---- running them

mount --make-rprivate /
ip link set lo up
cat >"$work/server.py" <<'P'
# The package source; the files in the work folder make it bad: offline, slow (bytes a second), cut, swap (then "next" takes its place).
import http.server, os, sys, time
work = sys.argv[1]
def setting(name):
    try: return open(os.path.join(work, name)).read().strip()
    except OSError: return None
class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a): super().__init__(*a, directory=os.path.join(work, "www"))
    def log_message(self, *a): pass
    def do_GET(self):
        if setting("offline") is not None: self.close_connection = True; return
        if setting("swap") and setting("swap") in self.path and os.path.isdir(os.path.join(work, "next")):
            os.rename(os.path.join(work, "www"), os.path.join(work, "gone")); os.rename(os.path.join(work, "next"), os.path.join(work, "www"))
        super().do_GET()
    # Going on with a download that was cut off.
    def send_response(self, code, message=None):
        self.part = code == 200 and self.headers.get("Range")
        super().send_response(206 if self.part else code, message)
    def send_header(self, name, value):
        if self.part and name == "Content-Length":
            start = int(self.part[6:].split("-")[0])
            super().send_header("Content-Range", f"bytes {start}-{int(value) - 1}/{value}")
            value = str(int(value) - start)
        super().send_header(name, value)
    def copyfile(self, source, out):
        slow, cut = setting("slow"), setting("cut")
        data = source.read()
        if self.headers.get("Range"): data = data[int(self.headers["Range"][6:].split("-")[0]):]
        if cut and cut in self.path: out.write(data[:len(data) // 2]); self.close_connection = True; return
        if not slow or ".pkg." not in self.path: out.write(data); return
        step = max(int(slow) // 10, 1)
        for i in range(0, len(data), step): out.write(data[i:i + step]); time.sleep(0.1)
http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[2])), Handler).serve_forever()
P
python3 -I "$work/server.py" "$work" $port 2>/dev/null &
for n in $(seq 50); do ! (: >/dev/tcp/127.0.0.1/$port) 2>/dev/null || break; sleep 0.1; done

setup
if ("$1"); then echo "ok    $1"; else echo "HIBÁS $1"; exit 1; fi
