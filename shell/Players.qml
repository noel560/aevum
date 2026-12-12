pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// A lejátszás-billentyűk célpontja (MPRIS): ami éppen szól, különben ami utoljára szólt.
Singleton {
    id: root

    property var last: null
    function current() {
        const players = Mpris.players.values
        return players.find(p => p.isPlaying) ?? (players.includes(last) ? last : players[0]) ?? null
    }

    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property var modelData
            target: modelData
            function onIsPlayingChanged() { if (modelData.isPlaying) root.last = modelData }
            Component.onCompleted: if (modelData.isPlaying) root.last = modelData
        }
    }

    function playPause() { const p = current(); if (p?.canTogglePlaying) p.togglePlaying() }
    function play() { const p = current(); if (p?.canPlay) p.play() }
    function pause() { const p = current(); if (p?.canPause) p.pause() }
    function stop() { const p = current(); if (p?.canControl) p.stop() }
    function next() { const p = current(); if (p?.canGoNext) p.next() }
    function previous() { const p = current(); if (p?.canGoPrevious) p.previous() }
}
