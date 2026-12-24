# Aevum

An Arch-based Linux distribution with its own desktop: a clean, liquid glass look, made to be as easy to use as
Windows. In English and Hungarian.

> **Under development.** There is no ISO yet, and it is not ready for everyday use.

## What is in it

- **Desktop:** our own shell on KWin (Wayland), built with [Quickshell](https://quickshell.org): dock or taskbar, launcher, search,
  control center, notifications, lock and login screen.
- **Apps:** Settings, Files, Terminal, Text Editor, Store (Flatpak) and a screenshot tool.
- **Updates with a safety net:** a Btrfs backup before every system update, and a way back in Settings or at startup.

## Updates

Settings → Update says when there is something new, and installs it with one button. A backup of the system is made
first, so you can go back to how it was, also from the menu that appears when the computer starts. These backups do not
contain your own files. The computer downloads updates by itself, but never installs or restarts without you.

## The repository

| Folder | Contents |
| --- | --- |
| `shell/` | the desktop and the apps (QML) |
| `tools/` | their helpers (Rust) |
| `effects/`, `session/glass/`, `theme/` | KWin effects, window frame, icons, lock and login screen |
| `session/` | the session and the installers for development |
| `packaging/` | the pacman packages |
| `po/` | translations |
| `docs/`, `design/`, `TODO.md` | decisions, mockups, plans (in Hungarian) |

Setting up a development machine (it erases a whole disk, use a virtual machine): [`session/uj-vm.md`](session/uj-vm.md), in Hungarian.

## License

[GPL-3.0-or-later](LICENSE), except for the parts that carry their own license:

- [Lucide](theme/lucide/README.md) icons: ISC and MIT
- `session/glass/`: patches for [kwin-effects-glass](https://github.com/4v3ngR/kwin-effects-glass), with shader code from
  [liquidglass-kde-widgets](https://github.com/jaxparrow07/liquidglass-kde-widgets), GPL-3.0

Not in the repository, fetched when installing: the [Colloid](theme/icons/README.md) icons and
[Bibata](theme/cursors/README.md) cursors (GPL-3.0), and the [system sounds](theme/sounds/README.md) (CC BY-SA). Thanks to their authors.

Aevum is an independent project, not affiliated with Arch Linux or KDE.
