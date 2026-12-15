pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Target of the playback keys (MPRIS): what is playing now, otherwise what played last.
Singleton {
    id: root

    property var last: null
    // Players that started playing, the most recent first (the keys and the media widget follow it).
    property var recent: []
    function current() {
        const players = Mpris.players.values
        return players.find(p => p.isPlaying) ?? (players.includes(last) ? last : players[0]) ?? null
    }

    // What the media widget shows: the player that is playing (with several, the one that
    // started last), otherwise the one that played last if it still has a track (paused);
    // a stopped or vanished player does not count, and with none the widget disappears.
    readonly property var active: {
        const players = Mpris.players.values
        const alive = p => players.includes(p) && p.playbackState !== MprisPlaybackState.Stopped
        const playing = players.filter(p => p.isPlaying)
        if (playing.length > 0)
            return recent.find(p => playing.includes(p)) ?? playing[0]
        return recent.find(alive) ?? players.find(alive) ?? null
    }

    function started(player) {
        last = player
        recent = [player, ...recent.filter(p => p !== player && Mpris.players.values.includes(p))]
    }

    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property var modelData
            target: modelData
            function onIsPlayingChanged() { if (modelData.isPlaying) root.started(modelData) }
            Component.onCompleted: if (modelData.isPlaying) root.started(modelData)
        }
    }

    function playPause() { const p = current(); if (p?.canTogglePlaying) p.togglePlaying() }
    function play() { const p = current(); if (p?.canPlay) p.play() }
    function pause() { const p = current(); if (p?.canPause) p.pause() }
    function stop() { const p = current(); if (p?.canControl) p.stop() }
    function next() { const p = current(); if (p?.canGoNext) p.next() }
    function previous() { const p = current(); if (p?.canGoPrevious) p.previous() }
}
