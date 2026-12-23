import QtQuick
import Quickshell.Io

// What happens to notifications on the server's side: a click or a button, and one being closed.
Process {
    id: root

    // Gone without its sender (the shell restarted).
    signal closed(int id)
    signal invoked(int id, string action)

    command: ["gdbus", "monitor", "--session", "--dest", "org.freedesktop.Notifications",
              "--object-path", "/org/freedesktop/Notifications"]
    stdout: SplitParser {
        onRead: line => {
            const gone = /NotificationClosed \(uint32 (\d+), uint32 \d+\)/.exec(line)
            if (gone) {
                root.closed(Number(gone[1]))
                return
            }
            const action = /ActionInvoked \(uint32 (\d+), '([^']*)'\)/.exec(line)
            if (action)
                root.invoked(Number(action[1]), action[2])
        }
    }
}
