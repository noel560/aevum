import QtQuick
import ".."
import "../settings"

Page {
    id: page
    required property var store
    signal categoryPicked(string id)

    SectionTitle { topPadding: 2; text: Tr.i18n("Categories") }
    CategoryGrid {
        width: page.width
        store: page.store
        onPicked: id => page.categoryPicked(id)
    }
}
