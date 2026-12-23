# An app installed while the shell runs shows up in the launcher; its open dialog is ours, and it
# reads and saves the chosen file without any other access to the home folder. FILE at the end
# has to say "outside saved".
id=org.gnome.TextEditor
echo outside >"$HOME/note.txt"
config '{}'
fp uninstall -y --noninteractive $id >/dev/null 2>&1; sleep 1
ipc launcher toggle; sleep .8; shot 1-before; ipc launcher toggle
fp install -y --noninteractive flathub $id >/dev/null 2>&1; sleep 1.5
ipc launcher toggle; sleep .8; shot 2-installed; ipc launcher toggle
portals
scheme BreezeDark
app --nofilesystem=host --nofilesystem=home --env=WAYLAND_DEBUG=client $id
sleep 5
pointer 300ms "640,450" 500ms; shot 3-app
keys 300ms +29 +24 -24 -29 300ms; sleep 3; shot 4-chooser    # Ctrl+O
pointer 300ms "767,349" 200ms click 300ms "1129,753" 200ms click 300ms; sleep 1.5; shot 5-opened
# End, " saved", Ctrl+S
keys 300ms +107 -107 +57 -57 +31 -31 +30 -30 +47 -47 +18 -18 +32 -32 +29 +31 -31 -29 300ms; sleep 1.5
echo "FILE: $(cat "$HOME/note.txt")"
echo "CURSOR: $(grep -c 'wp_cursor_shape_device_v1.*set_shape' "$out/app.log") shapes asked from KWin"
