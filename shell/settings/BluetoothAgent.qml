import QtQuick
import Quickshell.Io

// Pairing through our BlueZ agent (tools/bluetooth-agent, which also describes the lines).
// It runs while "active"; without the helper nothing can be paired.
QtObject {
    id: root

    readonly property string program: "/usr/local/lib/aevum/aevum-bluetooth-agent"
    property bool available: false
    property bool active: false

    // The open question, or the code to type: { kind, number, device (D-Bus path), detail, typed }.
    property var request: null
    // Devices being paired from here, and what failed: { device, refused }.
    property var pairing: []
    property var failure: null
    // Given up by the user: their failure is not news.
    property var aborted: []

    function pair(device) {
        if (pairing.indexOf(device) !== -1)
            return
        failure = null
        aborted = aborted.filter(d => d !== device)
        pairing = pairing.concat(device)
        helper.write("pair\t" + device + "\n")
    }
    function reply(yes, text) {
        const asked = request
        if (!asked || asked.number === undefined)
            return
        request = null
        if (!yes)
            aborted = aborted.concat(asked.device)
        helper.write("reply\t" + asked.number + "\t" + (yes ? "yes" : "no") + "\t" + (text ?? "") + "\n")
    }
    function abort(device) {
        aborted = aborted.concat(device)
        if (request && request.device === device) {
            if (request.number !== undefined)
                reply(false)
            request = null
        }
        helper.write("abort\t" + device + "\n")
    }
    function dismiss() { request = null }

    function done(device) {
        pairing = pairing.filter(d => d !== device)
        if (request && request.device === device)
            request = null
    }

    function read(line) {
        const [word, ...fields] = line.split("\t")
        if (word === "confirm" || word === "input" || word === "allow") {
            request = { kind: word, number: Number(fields[0]), device: fields[1], detail: fields[2] }
        } else if (word === "show") {
            request = { kind: word, device: fields[0], detail: fields[1], typed: Number(fields[2]) }
        } else if (word === "cancel") {
            request = null
        } else if (word === "paired") {
            done(fields[0])
        } else if (word === "failed") {
            done(fields[0])
            if (aborted.indexOf(fields[0]) === -1)
                failure = { device: fields[0],
                            refused: /Authentication(Failed|Rejected)$/.test(fields[1] ?? "") }
        }
    }

    property Process check: Process {
        command: ["test", "-x", root.program]
        running: true
        onExited: code => root.available = code === 0
    }
    property Process helper: Process {
        command: [root.program]
        running: root.active && root.available
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.read(line) }
        onExited: {
            root.request = null
            root.pairing = []
        }
    }
}
