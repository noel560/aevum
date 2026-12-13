pragma Singleton
import Quickshell
import ".."

// Sizes on disk as people read them.
Singleton {
    function size(bytes) {
        const gb = bytes / (1024 * 1024 * 1024)
        if (gb >= 1)
            return Tr.i18nc("size in gibibytes", "%1 GB", gb.toLocaleString(Qt.locale(), "f", gb < 10 ? 1 : 0))
        const mb = bytes / (1024 * 1024)
        if (mb >= 1)
            return Tr.i18nc("size in mebibytes", "%1 MB", Math.round(mb))
        return Tr.i18nc("size in kibibytes", "%1 KB", Math.ceil(bytes / 1024))
    }
}
