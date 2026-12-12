import QtQuick
import Quickshell

// Az asztal jobb kattintásos menüje (design/app.js, contextmenu). A tervben szereplő többi pont
// (háttérkép, dokk beállításai, Gépház) a gépházzal együtt kerül be.
PopupMenu {
    // A kattintás helyén nyílik; a kijelző szélén beljebb csúszik.
    function openAt(x, y) {
        menuX = Math.max(8, Math.min(x, screen.width - menuWidth - 8))
        menuY = Math.max(8, Math.min(y, screen.height - menuHeight - 8))
        open = true
    }

    entries: [
        { label: "Világos vagy sötét mód",
          icon: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17zM12 3.5v17M12 8h6M12 12h8.5M12 16h6",
          action: () => Theme.toggleDark() }
    ]
}
