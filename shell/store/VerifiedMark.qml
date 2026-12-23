import QtQuick
import ".."

// The maker publishes it (flathub::verification).
Icon {
    width: 14
    height: 14
    path: Icons.badgeCheck
    color: Theme.accentInk
    Accessible.role: Accessible.StaticText
    Accessible.name: Tr.i18n("Verified publisher")
}
