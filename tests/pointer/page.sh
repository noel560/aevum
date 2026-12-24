# The Mouse page with a fake mouse: cursor themes, adding one, the shake effect.
#   tests/layout/run.sh tests/pointer/page.sh
export GSETTINGS_BACKEND=keyfile AEVUM_FILES_HELPER="$repo/tools/target/release/aevum-files" HOME="$work/home"
export PATH="$repo/tests/pointer:$PATH"
mkdir -p "$HOME"
tar -C /usr/share/icons -cJf "$HOME/pack.tar.xz" breeze_cursors
"$AEVUM_FILES_HELPER" cursor-import "$HOME/pack.tar.xz"
shake() { echo "shake loaded: $(qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.isEffectLoaded shakecursor)"; }
shake
gephaz mouse; sleep 1; shot mouse
[ -z "${POINTER_CLICKS:-}" ] || . "$POINTER_CLICKS"
gipc gephaz setting shake; sleep 1.5; shot shake
