import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// The packages behind the apps of the launcher, and removing one with pacman. The removal takes
// administrator rights (pkexec); what it would take with it is asked from pacman first.
Scope {
    id: root

    // Never offered for removal, not even as a dependency of another app: the desktop needs them
    // (session/install-dev.sh and the basic apps).
    readonly property var keep: ["accountsservice", "adobe-source-serif-fonts", "base", "bluez", "breeze", "breeze-icons", "cmake", "dolphin", "ffmpeg", "flatpak", "gcc", "gettext", "glycin", "git", "gtk-update-icon-cache", "hunspell-en_us", "hunspell-hu", "inter-font",
        "kde-cli-tools", "ki18n", "kio-extras", "kio-fuse", "konsole", "kscreenlocker", "kwallet", "kwallet-pam", "kwin", "libkscreen", "libmtp", "libnotify", "libpulse", "libsecret", "libssh", "make",
        "networkmanager", "ocean-sound-theme", "pacman", "pciutils", "pkgconf", "pipewire", "pipewire-pulse", "plasma-desktop", "plasma-workspace", "poppler",
        "polkit", "polkit-kde-agent", "power-profiles-daemon", "powerdevil", "qmltermwidget", "qt6-multimedia", "qt6-multimedia-ffmpeg", "quickshell", "sddm", "smbclient", "sonnet", "spectacle", "syntax-highlighting", "udisks2", "wl-clipboard", "xorg-setxkbmap",
        "sound-theme-freedesktop", "starship", "systemsettings", "ttf-jetbrains-mono", "ttf-jetbrains-mono-nerd", "ttf-nunito", "upower", "wireplumber", "xdg-desktop-portal", "xdg-desktop-portal-kde",
        "zsh", "zsh-autosuggestions", "zsh-completions", "zsh-syntax-highlighting"]

    // Desktop entry id → { pkg, size, needed }. Apps not installed by pacman are missing.
    property var owners: ({})
    property bool loaded: false
    property string removing    // the package being removed
    // "": no error; otherwise what to tell.
    property string failed

    function load(ids) {
        if (!ids.length)
            return
        loader.ids = ids
        loader.running = true
    }

    function removable(id) {
        const owner = owners[id]
        return !!owner && !owner.needed && !keep.includes(owner.pkg)
    }

    // then(packages): [{ name, size }] that removing pkg takes along; not called if it cannot be done.
    function preview(pkg, then) {
        if (previewer.running)
            return
        failed = ""
        previewer.then = then
        previewer.command = ["pacman", "-Rs", "--print", "--print-format", "%n %s", "--", pkg]
        previewer.running = true
    }

    function remove(pkg) {
        if (removing)
            return
        failed = ""
        removing = pkg
        remover.command = ["pkexec", "pacman", "-Rs", "--noconfirm", "--", pkg]
        remover.running = true
    }

    Process {
        id: loader
        property var ids: []
        command: ["sh", "-c",
            'export LC_ALL=C; dirs="${XDG_DATA_HOME:-$HOME/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"; '
            + 'all=""; IFS=:; for id in $0; do for d in $dirs; do f="$d/applications/$id.desktop"; '
            + 'if [ -e "$f" ]; then p=$(pacman -Qqo "$f" 2>/dev/null) && { echo "app $id $p"; all="$all:$p"; }; break; fi; done; done; '
            + '[ -z "$all" ] || pacman -Qi $all',
            ids.join(":")]
        stdout: StdioCollector {
            onStreamFinished: {
                const apps = [], packages = {}
                let name = ""
                for (const line of text.split("\n")) {
                    if (line.startsWith("app ")) {
                        apps.push(line.split(" "))
                        continue
                    }
                    const found = line.match(/^(Name|Required By|Installed Size) *: (.*)$/)
                    if (!found)
                        continue
                    if (found[1] === "Name") {
                        name = found[2]
                        packages[name] = { pkg: name, size: 0, needed: false }
                    } else if (found[1] === "Required By") {
                        packages[name].needed = found[2] !== "None"
                    } else {
                        const [value, unit] = found[2].split(" ")
                        packages[name].size = Number(value) * ({ B: 1, KiB: 1024, MiB: 1048576, GiB: 1073741824 }[unit] ?? 0)
                    }
                }
                const owners = {}
                for (const [, id, pkg] of apps)
                    if (packages[pkg])
                        owners[id] = packages[pkg]
                root.owners = owners
                root.loaded = true
            }
        }
    }

    Process {
        id: previewer
        property var then
        stdout: StdioCollector { id: previewed }
        onExited: code => {
            const packages = previewed.text.split("\n").filter(l => l)
                .map(l => ({ name: l.split(" ")[0], size: Number(l.split(" ")[1]) }))
            if (code !== 0 || !packages.length || packages.some(p => root.keep.includes(p.name)))
                root.failed = Tr.i18n("This cannot be removed: other parts of the system need it.")
            else
                then(packages)
        }
    }

    Process {
        id: remover
        onExited: code => {
            if (code !== 0)
                root.failed = Tr.i18n("The application was not removed.")
            root.removing = ""
        }
    }
}
