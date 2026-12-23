#!/bin/bash
# aevum-store (tools/store) with real operations: a small source of our own over HTTP, and a
# throwaway installation, once as the user's and once as the system's, through Flatpak's own
# service (on a bus of our own, where it asks no rights). No network, nothing of the real system
# is touched. Takes about half a minute.
#
#   tests/flatpak/store.sh [user|system]…      (default: both, at the same time)
#
#   AEVUM_STORE_HELPER=<program>   default: tools/target/release/aevum-store
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
export helper="${AEVUM_STORE_HELPER:-$repo/tools/target/release/aevum-store}"
arch="$(flatpak --default-arch)"

if [ $# != 1 ]; then
    [ $# != 0 ] || set -- user system
    jobs=()
    for mode in "$@"; do "$0" "$mode" & jobs+=($!); done
    bad=0
    for job in "${jobs[@]}"; do wait "$job" || bad=1; done
    exit $bad
fi

mode="$1"
if [ -z "${STORE_WORK:-}" ]; then
    STORE_WORK="$(mktemp -d)"; export STORE_WORK
    trap 'rm -rf "$STORE_WORK"' EXIT
    dbus-run-session --config-file="$repo/session/proba-bus.conf" "$0" "$mode"
    exit
fi

work="$STORE_WORK"
export HOME="$work/home" XDG_RUNTIME_DIR="$work/run" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/data" LANGUAGE=hu_HU LANG=hu_HU.UTF-8
export FLATPAK_USER_DIR="$work/user" FLATPAK_SYSTEM_DIR="$work/system" FLATPAK_CONFIG_DIR="$work/conf" FLATPAK_DATA_DIR="$work/none" FLATPAK_RUN_DIR="$work/frun"
# FLATPAK_DATA_DIR: the package brings the real Flathub as a ready source of the system.
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent
mkdir -p "$HOME" "$XDG_RUNTIME_DIR" "$work"/{user,system,conf,frun}; chmod 700 "$XDG_RUNTIME_DIR"
server= service=
finish() { gpgconf --kill all 2>/dev/null || true; for job in $server $service; do kill "$job" 2>/dev/null || true; done; }
trap finish EXIT
if [ "$mode" = system ]; then
    export FLATPAK_SYSTEM_HELPER_ON_SESSION=1
    /usr/lib/flatpak-system-helper --session --no-idle-exit >"$work/service.log" 2>&1 & service=$!
    place="$FLATPAK_SYSTEM_DIR"
else
    export AEVUM_STORE_PATH="$FLATPAK_USER_DIR"
    place="$FLATPAK_USER_DIR"
fi

fail() { echo "$mode: FAIL: $*"; echo "--- last output:"; tail -5 "$work/out" 2>/dev/null; exit 1; }
ok() { echo "$mode: ok: $*"; }
# store args…: its lines in $work/out, the exit code in $code. stdin stays open.
store() { code=0; timeout 60 "$helper" "$@" >"$work/out" 2>"$work/err" < <(exec sleep 60) || code=$?; }
# has <Python expression over "lines">: whether it is true.
has() { python3 -I -c 'import json,sys
lines=[json.loads(l) for l in open(sys.argv[1])]
sys.exit(not eval(sys.argv[2]))' "$work/out" "$1"; }

# The system's service takes only signed sources.
export GNUPGHOME="$work/gpg"
mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --passphrase '' --quick-gen-key store@test.invalid ed25519 sign never 2>/dev/null
gpg --quiet --export >"$work/key.gpg" 2>/dev/null
sign=(--gpg-sign="$(gpg --list-keys --with-colons 2>/dev/null | awk -F: '/^fpr/ {print $10; exit}')" --gpg-homedir="$GNUPGHOME")

# runtime <id>
runtime() {
    local dir="$work/build/$1"
    mkdir -p "$dir/files/bin" "$dir/usr"
    printf '[Runtime]\nname=%s\nruntime=%s/%s/1\nsdk=%s/%s/1\n' "$1" "$1" "$arch" "$1" "$arch" >"$dir/metadata"
    if [[ "$1" == *.Locale ]]; then
        for lang in de hu; do mkdir -p "$dir/usr/$lang"; head -c 200000 /dev/urandom >"$dir/usr/$lang/text"; done
    else
        head -c 300000 /dev/urandom >"$dir/usr/shared"
        printf '[Extension %s.Locale]\ndirectory=share/locale\nautodelete=true\nlocale-subset=true\n' "$1" >>"$dir/metadata"
    fi
    flatpak build-export --disable-sandbox --runtime "${sign[@]}" "$work/repo" "$dir" 1 >/dev/null
}
# app <id> <name> <version> <bytes> [options of build-export]
app() {
    local id="$1" name="$2" version="$3" bytes="$4" dir="$work/build/$1"; shift 4
    rm -rf "$dir"
    mkdir -p "$dir"/{files/bin,files/share/app-info/{xmls,icons/flatpak/128x128},export/share/applications}
    printf '[Application]\nname=%s\nruntime=org.test.Platform/%s/1\nsdk=org.test.Platform/%s/1\ncommand=run\n' "$id" "$arch" "$arch" >"$dir/metadata"
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=run\n' "$name" >"$dir/export/share/applications/$id.desktop"
    head -c "$bytes" /dev/urandom >"$dir/files/data"
    echo "$version" >"$dir/files/version"
    echo png >"$dir/files/share/app-info/icons/flatpak/128x128/$id.png"
    gzip >"$dir/files/share/app-info/xmls/$id.xml.gz" <<XML
<?xml version="1.0" encoding="UTF-8"?>
<components version="0.8" origin="flatpak"><component type="desktop-application"><id>$id</id><name>$name</name>
<summary>Test</summary><icon type="cached" width="128" height="128">$id.png</icon>
<categories><category>Network</category><category>WebBrowser</category></categories>
<launchable type="desktop-id">$id.desktop</launchable>
<releases><release version="$version" timestamp="1700000000"/></releases>
</component></components>
XML
    flatpak build-export --disable-sandbox "${sign[@]}" "$work/repo" "$dir" stable "$@" >/dev/null
}
publish() { flatpak build-update-repo "${sign[@]}" "$work/repo" >/dev/null; }

# Slow enough that a big app can be stopped halfway.
cat >"$work/serve.py" <<'PY'
import http.server, os, sys, time
root, port_file = sys.argv[1:]
class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *args): super().__init__(*args, directory=root)
    def log_message(self, *args): pass
    def copyfile(self, source, out):
        while data := source.read(1 << 18):
            out.write(data); time.sleep(.02)
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
open(port_file + ".part", "w").write(str(server.server_port)); os.rename(port_file + ".part", port_file)
server.serve_forever()
PY
runtime org.test.Platform
runtime org.test.Platform.Locale
app org.test.Hello Hello 1.0 400000
app org.test.Big Big 1.0 40000000
app org.test.Old Oldname 1.0 1000
publish
python3 -I "$work/serve.py" "$work/repo" "$work/port" 2>/dev/null & server=$!
for _ in $(seq 50); do [ -e "$work/port" ] && break; sleep .1; done
url="http://127.0.0.1:$(cat "$work/port")/"

store refresh
[ $code = 1 ] && has 'lines[-1]=={"error":"source"}' || fail "no source yet"
flatpak "--$mode" remote-add --gpg-import="$work/key.gpg" flathub "$url"
store search hello
[ $code = 1 ] && has 'lines==[{"error":"catalog"}]' || fail "no catalog yet"
store refresh
[ $code = 0 ] && has 'lines[-1]=={"catalog":"new"}' || fail "refresh"
store refresh
[ $code = 0 ] && has 'lines==[{"catalog":"same"}]' || fail "second refresh"
store search böngésző
has 'len(lines)==3 and all(l["icon"].endswith(".png") for l in lines) and not any(l["installed"] for l in lines)' || fail "search"
ok "catalog and search"

store size org.test.Hello
has 'lines[0]["app"]>=400000 and lines[0]["shared"]>=300000 and lines[0]["download"]==lines[0]["app"]+lines[0]["shared"] and lines[0]["fits"]' || fail "size"
[ ! -e "$place/app/org.test.Hello" ] || fail "size installed it"
store install org.test.Hello
[ $code = 0 ] && has 'any(l.get("done")=="org.test.Hello" for l in lines) and "plan" in lines[0]' || fail "install"
has '(lambda p: p==sorted(p) and p[-1]>=95)([l["progress"] for l in lines if "progress" in l])' || fail "progress"
[ -e "$place/exports/share/applications/org.test.Hello.desktop" ] || fail "no .desktop file"
store installed
has 'len(lines)==1 and lines[0]["installedVersion"]=="1.0" and lines[0]["launch"]=="org.test.Hello.desktop" and lines[0]["name"]=="Hello"' || fail "installed"
store size org.test.Hello
[ $code = 1 ] && has 'lines==[{"error":"installed"}]' || fail "size of an installed app"
store install org.test.Hello
[ $code = 1 ] && has 'lines[-1]["why"]=="installed"' || fail "second install"
store updates
has 'lines[0]["count"]==0' || fail "nothing to update"
# Of the translations only the user's: nothing more is offered as an update. (The system's
# languages are not known on a bus without localed; then it takes them all.)
has 'lines[0]["steps"]==0' || fail "translations offered again"
locale="$place/runtime/org.test.Platform.Locale/$arch/1/active/files"
[ -e "$locale/hu/text" ] || [ "$mode" = system ] || fail "no Hungarian translation"
[ ! -e "$locale/de/text" ] || [ "$mode" = system ] || fail "German translation too"
ok "install with its shared part"

# Stopped while it downloads: nothing of it stays, the other app and its shared part do.
sleep_then_cancel() { for _ in $(seq 200); do grep -q '"own":true' "$work/out" 2>/dev/null && break; sleep .02; done; sleep .3; echo cancel; sleep 5; }
: >"$work/out"; code=0
timeout 60 "$helper" install org.test.Big >"$work/out" 2>"$work/err" < <(sleep_then_cancel) || code=$?
[ $code = 1 ] && has 'lines[-1]=={"cancelled":True}' && has 'not any("done" in l or "failed" in l for l in lines)' || fail "cancel"
[ ! -e "$place/app/org.test.Big" ] && [ -e "$place/runtime/org.test.Platform" ] || fail "what stays after a cancel"
# The window dies: the same.
: >"$work/out"; code=0
timeout 60 "$helper" install org.test.Big >"$work/out" 2>"$work/err" < <(sleep .7) || code=$?
[ $code = 1 ] && [ ! -e "$place/app/org.test.Big" ] || fail "end of stdin"
ok "cancel"

# Two at a time: the second waits.
"$helper" install org.test.Old >"$work/other" 2>&1 < <(exec sleep 20) & other=$!
store install org.test.Big
wait $other || fail "the first of two"
[ $code = 0 ] && [ -e "$place/app/org.test.Big" ] && [ -e "$place/app/org.test.Old" ] || fail "two at a time"
grep -q waiting "$work/out" "$work/other" || fail "neither waited"
ok "two at a time"

# New versions, one of them under a new name.
app org.test.Hello Hello 2.0 400000
app org.test.New Newname 1.0 1000
app org.test.Old Oldname 1.1 1000 --end-of-life-rebase=org.test.New
publish
# The catalog is still the old one: it does not know the new version.
store updates
has 'lines[0]["count"]==2 and [l["version"] for l in lines if l.get("id")=="org.test.Hello"]==[None]' || fail "old version offered as new"
store refresh now
store updates
has 'lines[0]["count"]==2 and lines[0]["download"]>=400000 and lines[0]["shared"]==0' || fail "updates"
has '{l["id"] for l in lines[1:]}=={"org.test.Hello","org.test.New"} and [l["version"] for l in lines if l.get("id")=="org.test.Hello"]==["2.0"]' || fail "updates by name"
# The automatic update (a systemd timer: nothing on stdin), with NetworkManager's word faked.
export XDG_CONFIG_HOME="$HOME/.config" XDG_STATE_HOME="$HOME/.local/state"
mkdir -p "$work/bin" "$XDG_CONFIG_HOME/aevum"
printf '#!/bin/sh\ncase "$*" in *Metered) cat "%s/metered" ;; *) echo "u 4" ;; esac\n' "$work" >"$work/bin/busctl"
chmod +x "$work/bin/busctl"
auto() { code=0; PATH="$work/bin:$PATH" timeout 60 "$helper" auto-update >"$work/out" 2>"$work/err" </dev/null || code=$?; }
echo "u 1" >"$work/metered"
auto
[ $code = 0 ] && has 'lines==[{"skipped":"metered"}]' || fail "update on a metered connection"
echo "u 4" >"$work/metered"
echo '{"autoUpdate":false}' >"$XDG_CONFIG_HOME/aevum/store.json"
auto
[ $code = 0 ] && has 'lines==[{"skipped":"off"}]' || fail "update while turned off"
rm "$XDG_CONFIG_HOME/aevum/store.json"
auto
[ $code = 0 ] && has '{l["done"] for l in lines if "done" in l and not l["removed"]}=={"org.test.Hello","org.test.New"}' || fail "update"
[ "$(cat "$place/app/org.test.Hello/current/active/files/version")" = 2.0 ] || fail "still the old version"
[ -e "$place/app/org.test.New" ] && [ ! -e "$place/app/org.test.Old" ] || fail "renamed app"
store updates
has 'lines[0]["count"]==0' || fail "updated, but still offered"
[ ! -e "$locale/de/text" ] || [ "$mode" = system ] || fail "the update brought every language"
auto
[ $code = 0 ] && has 'lines==[{"skipped":"recent"}]' || fail "a second update on the same day"
ok "automatic update, also to a new name"

# No room.
store remove org.test.Big
[ $code = 0 ] && has 'any(l.get("done")=="org.test.Big" and l["removed"] for l in lines)' || fail "remove"
[ -e "$place/runtime/org.test.Platform" ] || fail "shared part removed while in use"
cp "$place/repo/config" "$work/config"
sed -i '/min-free-space-size/d;s/^\[core\]/[core]\nmin-free-space-size=900000GB/' "$place/repo/config"
store size org.test.Big
has 'lines[0]["fits"]==False' || fail "size without room"
store install org.test.Big
[ $code = 1 ] && has 'lines[-1]["why"]=="space"' && [ ! -e "$place/app/org.test.Big" ] || fail "install without room"
cp "$work/config" "$place/repo/config"
ok "no room"

# The network goes away while it downloads.
: >"$work/out"; code=0
{ for _ in $(seq 200); do grep -q '"own":true' "$work/out" && break; sleep .02; done; sleep .2; kill $server; } & cut=$!
store install org.test.Big
wait $cut || true
[ $code = 1 ] && has 'lines[-1]["why"]=="offline"' && [ ! -e "$place/app/org.test.Big" ] || fail "network lost halfway"

# No network.
kill $server 2>/dev/null || true; wait $server 2>/dev/null || true; server=
store refresh now
[ $code = 1 ] && has 'lines[-1]=={"error":"offline"}' || fail "refresh without network"
store install org.test.Big
[ $code = 1 ] && has 'lines[-1]["why"]=="offline"' || fail "install without network"
store updates
[ $code = 1 ] && has 'lines==[{"error":"offline"}]' || fail "updates without network"
store update --background
[ $code = 1 ] && has 'lines[-1]["why"]=="offline"' || fail "update without network"
store search big
[ $code = 0 ] && has 'len(lines)==1' || fail "search without network"
ok "no network"

# The last apps take the shared part with them.
store remove org.test.New
store remove org.test.Hello
[ $code = 0 ] && [ ! -e "$place/runtime/org.test.Platform" ] || fail "shared part left behind"
store remove org.test.Hello
[ $code = 1 ] && has 'lines[-1]["why"]=="missing"' || fail "remove what is not there"
store installed
[ $code = 0 ] && has 'lines==[]' || fail "something is still installed"
ok "remove"
