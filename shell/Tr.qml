pragma Singleton
import Quickshell
import org.kde.ki18n

// Translations. Source strings are English; the catalogs are in po/ and the system language
// picks one. Use these names, po/update.sh finds the strings by them.
Singleton {
    KI18nContext { id: context; translationDomain: "aevum" }

    function i18n(...args) { return context.i18n(...args) }
    function i18nc(...args) { return context.i18nc(...args) }
    function i18np(...args) { return context.i18np(...args) }
}
