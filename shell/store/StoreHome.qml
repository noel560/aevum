import QtQuick
import ".."
import "../settings"
import "store.js" as StoreJs

// The start page: the app of the day, the popular ones, the week's picks and the categories.
Page {
    id: page
    required property var store
    signal picked(var card)
    signal categoryPicked(string id)

    readonly property var featured: store.featured
    readonly property var day: featured?.day ?? null

    // .hero in the design, in the app's own colors.
    CardFrame {
        id: hero
        visible: !!page.day
        width: page.width
        height: Math.max(150, words.height + 44)
        radius: 22
        label: page.day?.name ?? ""
        onClicked: page.picked(page.day)

        readonly property color base: {
            const own = page.day?.colors?.[1] || page.day?.colors?.[0] || ""
            return StoreJs.backdrop(own || String(Theme.accent))
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            border.width: hero.activeFocus ? 2 : 0
            border.color: Theme.txt
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: hero.base }
                GradientStop { position: 1; color: Qt.darker(hero.base, 1.6) }
            }
        }
        Column {
            id: words
            anchors { left: parent.left; leftMargin: 26; right: heroIcon.left; rightMargin: 20; verticalCenter: parent.verticalCenter }
            spacing: 4
            Text {
                width: parent.width
                text: Tr.i18n("App of the day")
                color: Qt.rgba(1, 1, 1, .85)
                font { family: Theme.font; pixelSize: 12 }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: page.day?.name ?? ""
                textFormat: Text.PlainText
                color: "white"
                font { family: Theme.font; pixelSize: 23; weight: Font.Bold }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: page.day?.summary ?? ""
                textFormat: Text.PlainText
                color: Qt.rgba(1, 1, 1, .85)
                font { family: Theme.font; pixelSize: 12 }
            }
        }
        AppIcon {
            id: heroIcon
            anchors { right: parent.right; rightMargin: 26; verticalCenter: parent.verticalCenter }
            size: page.width < 480 ? 64 : 92
            source: page.day?.icon ?? ""
        }
    }

    SectionTitle { visible: popular.cards.length > 0; text: Tr.i18n("Popular") }
    AppFlow {
        id: popular
        width: page.width
        store: page.store
        cards: (page.featured?.popular ?? []).slice(0, 12)
        onPicked: card => page.picked(card)
    }

    SectionTitle { visible: week.cards.length > 0; text: Tr.i18n("Picked this week") }
    AppFlow {
        id: week
        width: page.width
        store: page.store
        cards: page.featured?.week ?? []
        onPicked: card => page.picked(card)
    }

    SectionTitle { text: Tr.i18n("Categories") }
    CategoryGrid {
        width: page.width
        store: page.store
        onPicked: id => page.categoryPicked(id)
    }
}
