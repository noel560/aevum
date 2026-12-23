import QtQuick
import ".."

// The apps of a category, or those found by the search.
Item {
    id: root
    required property var store
    // "" while the search is shown.
    property string category
    property string words
    signal picked(var card)

    property var cards: []
    // What `cards` answers; anything else is still on its way.
    property string answered
    readonly property string wanted: category ? "c:" + category : words.trim() ? "s:" + words.trim() : ""

    function ask() {
        if (!wanted)
            return
        query.of = wanted
        query.run(category ? ["apps", category] : ["search", words.trim()])
    }
    onWantedChanged: typing.restart()
    Connections {
        target: root.store
        function onRevisionChanged() { root.ask() }
    }
    // Not on every letter.
    Timer {
        id: typing
        interval: root.category ? 0 : 180
        onTriggered: root.ask()
    }
    Query {
        id: query
        property string of
        helper: root.store.helper
        onDone: lines => {
            const found = lines.filter(l => l.id)
            root.store.remember(found)
            root.cards = found
            root.answered = of
            grid.toTop()
        }
    }

    AppGrid {
        id: grid
        anchors.fill: parent
        visible: root.answered === root.wanted && root.cards.length > 0
        store: root.store
        cards: root.cards
        title: root.category ? root.store.category(root.category)?.name ?? ""
            : Tr.i18np("%1 result for “%2”", "%1 results for “%2”", root.cards.length, root.words.trim())
        detail: root.category ? Tr.i18np("%1 app", "%1 apps", root.cards.length) : ""
        onPicked: card => root.picked(card)
    }
    EmptyState {
        anchors.fill: parent
        visible: root.answered === root.wanted && root.wanted !== "" && root.cards.length === 0
        icon: Icons.search
        title: Tr.i18n("No such app")
        text: Tr.i18n("Try another name, or what you would use it for (for example “video”).")
    }
    Text {
        anchors.centerIn: parent
        visible: root.wanted !== "" && root.answered !== root.wanted && !typing.running
        text: Tr.i18n("Loading…")
        color: Theme.sub
        font { family: Theme.font; pixelSize: 12 }
    }
}
