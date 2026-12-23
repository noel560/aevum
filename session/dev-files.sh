# Puts what files.sh lists into the running system for the developer install, and remembers it, so that
# it can be taken out again (session/remove-dev.sh). Sourced by the install scripts, as root.

dev_lists=/usr/local/share/aevum-dev

# put_in <name> <function of files.sh>…: installs their files as the set <name>.
put_in() {
    local set="$1" list="$dev_lists/$1.files" file old
    shift
    D="$(mktemp -d)"
    for old in "$@"; do "$old"; done
    install -d "$dev_lists"
    (cd "$D" && find . \( -type f -o -type l \) -printf '/%P\n' | sort) >"$list.new"
    while IFS= read -r file; do
        install -d "$(dirname "$file")"
        # Without -T a link to a folder would be followed. The old file is unlinked, a running program keeps it.
        cp -aT --no-preserve=ownership --remove-destination "$D$file" "$file"
    done <"$list.new"
    # What an earlier version installed and this one does not.
    [ ! -e "$list" ] || comm -23 "$list" "$list.new" | take_out
    mv "$list.new" "$list"
    rm -rf "$D"
}

# take_out: removes the files on stdin, except those of a package, and the folders left empty.
take_out() {
    local file
    while IFS= read -r file; do
        { [ -e "$file" ] || [ -L "$file" ]; } || continue
        ! pacman -Qqo "$file" >/dev/null 2>&1 || continue
        rm -f "$file"
        file="$(dirname "$file")"
        # /usr/local/bin and the like stay: a package has them.
        while [ -z "$(ls -A "$file")" ] && ! pacman -Qqo "$file" >/dev/null 2>&1; do
            rmdir "$file"
            file="$(dirname "$file")"
        done
    done
}

# Where versions before files.sh put some of it: next to the files of packages, which would get in the
# way of ours.
take_out_old() {
    local name
    {
        for name in accounts login-mode login-wallpaper system-locale restore update; do
            echo "/usr/share/polkit-1/actions/org.aevum.$name.policy"
        done
        echo /usr/share/polkit-1/rules.d/49-aevum-system-locale.rules
        echo /usr/share/polkit-1/rules.d/49-aevum-update.rules
        echo /usr/lib/systemd/system/aevum-update@.service
        echo /usr/local/bin/kde-open
    } | take_out
}
