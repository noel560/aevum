//@ pragma AppId org.aevum.polkit
import QtQuick
import Quickshell
import Quickshell.Services.Polkit

// Az Aevum jelszókérője (polkit-ügynök). A shelltől külön folyamat (aevum-polkit.service),
// hogy a shell hibája vagy újratöltése ne szakítson meg egy engedélykérést. Ha nem tud
// ügynökként bejelentkezni, hibával lép ki: a szolgáltatás ekkor a KDE ügynökét indítja el.
ShellRoot {
    // Mentés közben ne töltsön újra: a folyamatban lévő kérés elveszne.
    Component.onCompleted: Quickshell.watchFiles = false

    PolkitAgent { id: agent }

    Timer {
        interval: 3000
        running: true
        onTriggered: if (!agent.isRegistered) {
            console.error("A polkit-ügynök nem tudott bejelentkezni.")
            Qt.exit(1)
        }
    }

    PolkitDialog { flow: agent.isActive ? agent.flow : null }
}
