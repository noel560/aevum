import QtQuick
import Quickshell.Io

// One question to aevum-store at a time: a new one drops the one under way. Its answer is a
// JSON line per item: `line` for each as it comes, `done` with all of them at the end.
Item {
    id: root
    required property string helper
    readonly property bool busy: current !== null
    property var current: null
    signal line(var value)
    signal done(var lines)

    function run(args) {
        stop()
        current = process.createObject(root, { command: [helper].concat(args) })
        current.running = true
    }
    function stop() {
        const old = current
        current = null
        if (!old)
            return
        old.running = false
        old.destroy()
    }

    Component {
        id: process

        Process {
            id: job
            property var lines: []
            stdout: SplitParser {
                onRead: text => {
                    let value
                    try {
                        value = JSON.parse(text)
                    } catch (e) {
                        return
                    }
                    if (job !== root.current)
                        return
                    job.lines.push(value)
                    root.line(value)
                }
            }
            onExited: code => {
                // The last lines may still be on their way.
                Qt.callLater(() => {
                    if (job !== root.current)
                        return
                    // A helper that could not even start says nothing.
                    const lines = code !== 0 && !job.lines.length ? [{ error: "other" }] : job.lines
                    root.current = null
                    root.done(lines)
                    job.destroy()
                })
            }
        }
    }
}
