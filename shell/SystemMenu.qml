import QtQuick
import Quickshell

// A logóra kattintva nyíló menü (#sys a tervben).
PopupMenu {
    menuX: Theme.barSide
    menuY: 48

    function run(cmd) { return () => Quickshell.execDetached(cmd) }

    entries: [
        { label: "Terminál", icon: "M5 7l5 5-5 5M12.5 17.5H19", action: run(["konsole"]) },
        // Ideiglenes, amíg nincs vezérlőközpont.
        { label: Theme.dark ? "Világos mód" : "Sötét mód", icon: "M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16zM12 4v16",
          action: () => Theme.toggleDark() },
        null,
        { label: "Zárolás", icon: "M7.5 11h9a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 17.5v-4A2.5 2.5 0 0 1 7.5 11zM8 11V8a4 4 0 0 1 8 0v3",
          action: run(["qdbus6", "org.freedesktop.ScreenSaver", "/ScreenSaver", "Lock"]) },
        { label: "Kijelentkezés", icon: "M14 4.5h3.5a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H14M10 8l-4 4 4 4M6 12h10",
          action: run(["aevum-session", "--logout"]) },
        { label: "Újraindítás", icon: "M19 8a8 8 0 1 0 1 6M20 4v5h-5", action: run(["systemctl", "reboot"]) },
        { label: "Leállítás", icon: "M12 3v8M7 6.5a8 8 0 1 0 10 0", action: run(["systemctl", "poweroff"]) }
    ]
}
