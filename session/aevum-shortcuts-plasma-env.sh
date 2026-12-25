# Sourced by startplasma before KWin starts (/etc/xdg/plasma-workspace/env/). If the last
# Aevum session ended without putting Plasma's shortcuts and GTK theme back (power cut), do it now.
# Not while an Aevum session of this user is still running.
if [ -x /usr/local/lib/aevum/aevum-shortcuts ] \
        && ! kill -0 "$(cat "${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/aevum-session.pid" 2>/dev/null)" 2>/dev/null; then
    /usr/local/lib/aevum/aevum-shortcuts leave
    [ ! -x /usr/local/lib/aevum/aevum-gtk ] || timeout 5 /usr/local/lib/aevum/aevum-gtk leave
fi
