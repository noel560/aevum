import QtQuick
import Quickshell
import ".."
import "../settings"

// The page of one app.
Page {
    id: page
    required property var store
    property string appId
    signal viewShot(var shots, int index)

    // What is known at once, then everything.
    property var details: null
    property string problem
    readonly property var card: details ?? store.card(appId)
    readonly property string at: appId ? store.stateOf(card) : "none"
    readonly property var here: store.installedById[appId] ?? null
    readonly property var size: store.sizes[appId] ?? null
    readonly property bool known: !!details
    readonly property bool twin: !!card.system && !here
    readonly property bool noRoom: !!size && !size.error && !size.fits && !here && !twin
    readonly property bool narrow: width < 560
    // Only a name the catalog does not know (any more) has no categories.
    readonly property var category: store.category(card.categories?.[0] ?? "")

    function load() {
        details = null
        problem = ""
        contentY = 0
        if (!appId)
            return
        query.of = appId
        query.run(["app", appId])
    }
    onAppIdChanged: load()
    // A question about the size needs the network: not on every change.
    function askSize() {
        if (appId && details && store.installedKnown && !here && !twin && !size)
            store.askSize(appId)
    }
    onSizeChanged: Qt.callLater(askSize)
    onHereChanged: Qt.callLater(askSize)
    Connections {
        target: page.store
        function onRevisionChanged() { page.load() }
        function onInstalledKnownChanged() { page.askSize() }
    }
    Query {
        id: query
        property string of
        helper: page.store.helper
        onDone: lines => {
            const found = lines[lines.length - 1] ?? { error: "other" }
            if (found.error) {
                page.problem = found.error
                return
            }
            page.store.remember([found])
            page.details = found
            // A failed size from before is asked again.
            if (page.size?.error)
                page.store.forget(of)
            Qt.callLater(page.askSize)
        }
    }

    Banner {
        visible: page.known && !page.card.verified && !page.twin
        width: page.width
        title: Tr.i18n("It has not been confirmed that the maker publishes it.")
        text: Tr.i18n("The app is on Flathub, but the package may be made by the community.")
    }
    Banner {
        visible: page.noRoom
        width: page.width
        title: Tr.i18n("It does not fit on the disk")
        text: page.noRoom ? page.store.noRoom(page.size) : ""
    }

    // .dhead in the design; in a narrow window the buttons go under the name.
    Item {
        width: page.width
        height: Math.max(picture.height, words.height) + (page.narrow ? buttons.height + 12 : 0) + 14

        AppIcon {
            id: picture
            x: 4
            y: 4
            size: page.narrow ? 72 : 96
            source: page.card.icon ?? ""
        }
        Column {
            id: words
            anchors { left: picture.right; leftMargin: 18; right: page.narrow ? parent.right : buttons.left; rightMargin: 14 }
            y: 4
            spacing: 3
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                text: page.card.name ?? ""
                textFormat: Text.PlainText
                color: Theme.txt
                font { family: Theme.font; pixelSize: page.narrow ? 21 : 25; weight: Font.Bold }
            }
            Item {
                visible: developer.text !== "" || !!page.card.verified
                width: parent.width
                height: developer.implicitHeight
                Text {
                    id: developer
                    width: Math.min(implicitWidth, parent.width - (page.card.verified ? 18 : 0))
                    elide: Text.ElideRight
                    text: page.card.developer ?? ""
                    textFormat: Text.PlainText
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
                VerifiedMark {
                    visible: !!page.card.verified
                    x: developer.width + (developer.width ? 4 : 0)
                    anchors.verticalCenter: developer.verticalCenter
                }
            }
            Text {
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                text: page.card.summary ?? ""
                textFormat: Text.PlainText
                color: Theme.sub
                font { family: Theme.font; pixelSize: 12 }
            }
        }
        Row {
            id: buttons
            x: page.narrow ? words.x : parent.width - width - 4
            y: page.narrow ? Math.max(picture.height, words.height) + 14 : picture.y + (picture.height - height) / 2
            spacing: 8

            TextButton {
                visible: !!page.here && !page.store.jobOf(page.appId)
                height: 36
                radius: 18
                outlined: true
                text: Tr.i18n("Remove")
                activeFocusOnTab: true
                Keys.onReturnPressed: clicked()
                Keys.onSpacePressed: clicked()
                onClicked: page.store.askRemove(page.card)
            }
            // "Open" stays beside "Update".
            TextButton {
                visible: page.at === "update" && page.store.launcherOf(page.card) !== ""
                height: 36
                radius: 18
                outlined: true
                text: Tr.i18nc("button: start the app", "Open")
                activeFocusOnTab: true
                Keys.onReturnPressed: clicked()
                Keys.onSpacePressed: clicked()
                onClicked: page.store.open(page.card)
            }
            GetButton {
                visible: shown && (page.known || at !== "none")
                store: page.store
                card: page.card
                main: true
                ask: false
                // Until the size is on screen.
                blocked: page.noRoom || !page.size
            }
        }
    }

    Text {
        visible: page.problem !== "" && !page.known
        width: page.width
        topPadding: 20
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: page.store.sentence(page.problem, page.card.name)
        color: Theme.sub
        font { family: Theme.font; pixelSize: Theme.fontSize }
    }

    Rectangle {
        visible: page.known
        width: page.width
        height: facts.height + 22
        radius: 18
        color: WindowLook.card
        border.width: 1
        border.color: WindowLook.cardEdge

        Grid {
            id: facts
            readonly property real cell: width / columns
            x: 8
            y: 11
            width: parent.width - 16
            // Always four, so that the column count never changes.
            columns: 4
            rowSpacing: 8

            Fact {
                width: facts.cell
                value: page.here ? page.store.sizeText(page.here.installedSize)
                    : page.twin ? "–"
                    : !page.size ? "…"
                    : page.size.error ? "–" : page.store.upTo(page.size.download)
                label: page.here ? Tr.i18n("on the disk") : Tr.i18n("download")
            }
            Fact {
                width: facts.cell
                value: page.category?.name ?? "–"
                label: Tr.i18n("category")
            }
            Fact {
                width: facts.cell
                value: page.card.verified ? Tr.i18nc("publisher", "Verified") : Tr.i18nc("publisher", "Community")
                label: Tr.i18n("publisher")
            }
            Fact {
                width: facts.cell
                value: "Flathub"
                label: page.card.version ? Tr.i18n("version %1", page.card.version) : Tr.i18n("source")
            }
        }
    }

    Text {
        visible: text !== ""
        width: page.width
        leftPadding: 4
        rightPadding: 4
        wrapMode: Text.Wrap
        text: !page.known || page.here ? ""
            : page.twin ? Tr.i18n("This app is on the computer already, as part of the system.")
            : page.size?.error ? page.store.sentence(page.size.error, page.card.name)
            : page.size && page.size.shared > 0
                ? Tr.i18n("Of the download %1 are shared parts, which later apps can use too.", page.store.sizeText(page.size.shared))
            : ""
        color: Theme.sub
        font { family: Theme.font; pixelSize: 12 }
    }

    // .shots in the design.
    Item {
        visible: shots.count > 0
        width: page.width
        height: 214

        ListView {
            id: shots
            anchors { fill: parent; topMargin: 6; bottomMargin: 8 }
            orientation: ListView.Horizontal
            spacing: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: page.details?.shots ?? []
            // The wheel scrolls the page.
            interactive: false
            Behavior on contentX { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            function step(direction) {
                const end = Math.max(0, contentWidth - width)
                contentX = originX + Math.max(0, Math.min(end, contentX - originX + direction * width * .8))
            }

            delegate: CardFrame {
                id: shot
                required property var modelData
                required property int index
                width: Math.round(height * (modelData.small.width && modelData.small.height
                                            ? Math.min(2.4, modelData.small.width / modelData.small.height) : 1.6))
                height: shots.height
                radius: 14
                label: modelData.caption || Tr.i18n("Screenshot %1", index + 1)
                onClicked: page.viewShot(shots.model, index)
                onActiveFocusChanged: if (activeFocus) shots.positionViewAtIndex(index, ListView.Contain)

                Image {
                    id: image
                    anchors { fill: parent; margins: 2 }
                    source: shot.modelData.small.url
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize.height: shots.height * 2
                }
                Text {
                    anchors.centerIn: parent
                    visible: image.status !== Image.Ready
                    text: image.status === Image.Error ? Tr.i18n("The picture did not load") : Tr.i18n("Loading…")
                    color: Theme.sub
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
        }
        Repeater {
            model: [{ step: -1, icon: Icons.chevronLeft, name: Tr.i18n("Earlier pictures") },
                    { step: 1, icon: Icons.chevronRight, name: Tr.i18n("More pictures") }]
            Rectangle {
                id: arrow
                required property var modelData
                visible: modelData.step < 0 ? shots.contentX - shots.originX > 1
                    : shots.contentX - shots.originX < shots.contentWidth - shots.width - 1
                x: modelData.step < 0 ? 6 : parent.width - width - 6
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32
                radius: 16
                color: Theme.dark ? "#d0262b3d" : "#e6ffffff"
                border.width: activeFocus ? 2 : 1
                border.color: activeFocus ? Theme.accent : Theme.line
                activeFocusOnTab: true
                Keys.onReturnPressed: shots.step(modelData.step)
                Keys.onSpacePressed: shots.step(modelData.step)
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name
                Icon { anchors.centerIn: parent; path: arrow.modelData.icon; color: Theme.txt }
                MouseArea { anchors.fill: parent; onClicked: shots.step(arrow.modelData.step) }
            }
        }
    }

    Card {
        visible: page.known && about.count > 0
        width: page.width

        Column {
            width: parent.width
            topPadding: 4
            bottomPadding: 4
            spacing: 6

            Repeater {
                id: about
                model: page.details?.description ?? []
                Text {
                    required property var modelData
                    width: parent.width
                    leftPadding: modelData.kind === "li" ? 14 : 0
                    wrapMode: Text.Wrap
                    text: modelData.text
                    textFormat: Text.PlainText
                    color: Theme.txt
                    lineHeight: 1.15
                    font { family: Theme.font; pixelSize: Theme.fontSize }

                    Text {
                        visible: parent.modelData.kind === "li"
                        x: 2
                        text: "•"
                        color: Theme.sub
                        lineHeight: parent.lineHeight
                        font: parent.font
                    }
                }
            }
        }
    }

    SectionTitle {
        visible: news.visible
        text: page.card.version ? Tr.i18n("New in version %1", page.card.version) : Tr.i18n("What is new")
    }
    Card {
        id: news
        visible: page.known && notes.count > 0
        width: page.width
        Column {
            width: parent.width
            topPadding: 4
            bottomPadding: 4
            spacing: 4
            Repeater {
                id: notes
                model: (page.details?.notes ?? []).slice(0, 12)
                Text {
                    required property var modelData
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: modelData.kind === "li" ? "• " + modelData.text : modelData.text
                    textFormat: Text.PlainText
                    color: Theme.txt
                    font { family: Theme.font; pixelSize: 12 }
                }
            }
        }
    }

    TextButton {
        readonly property string site: page.details?.urls?.homepage ?? ""
        visible: /^https?:\/\//.test(site)
        outlined: true
        text: Tr.i18n("Website")
        activeFocusOnTab: true
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        onClicked: Quickshell.execDetached(["xdg-open", site])
    }
}
