import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// About this computer. Read only; a value that cannot be found out has no row.
Page {
    id: page
    targets: ({ computer: computer, welcome: welcome })

    // The first start wizard, if installed (session/install-dev.sh).
    property bool hasWelcome: false
    Process {
        running: true
        command: ["sh", "-c", "command -v aevum-welcome >/dev/null"]
        onExited: code => page.hasWelcome = code === 0
    }

    property var info: ({})

    function gib(bytes) {
        const value = Number(bytes) / (1024 * 1024 * 1024)
        return value > 0 ? value.toLocaleString(Qt.locale(), "f", value < 10 ? 1 : 0) : ""
    }

    readonly property var rows: [
        { label: Tr.i18n("Computer name"), value: info.host },
        { label: Tr.i18n("Processor"), value: info.cpu },
        { label: Tr.i18n("Memory"), value: info.mem ? Tr.i18nc("size in gibibytes", "%1 GB", gib(info.mem * 1024)) : "" },
        { label: Tr.i18n("Graphics"), value: info.gpu },
        { label: Tr.i18n("Storage"), value: info.size
            ? Tr.i18nc("free and total disk space", "%1 GB free of %2 GB", gib(info.avail), gib(info.size)) : "" },
        { label: Tr.i18n("Linux kernel"), value: info.kernel },
        { label: Tr.i18nc("the window manager and its version", "Window manager"), value: info.kwin }
    ].filter(row => row.value)

    Process {
        running: true
        command: ["sh", "-c", [
            'export LC_ALL=C',
            'echo "host=$(cat /proc/sys/kernel/hostname)"',
            'echo "cpu=$(sed -n "s/^model name[[:space:]]*: //p" /proc/cpuinfo | head -n1)"',
            'echo "mem=$(sed -n "s/^MemTotal: *\\([0-9]*\\).*/\\1/p" /proc/meminfo)"',
            'echo "gpu=$(lspci 2>/dev/null | grep -E "VGA|3D controller|Display controller" | sed "s/.*controller: //; s/ (rev .*)//" | paste -sd, - | sed "s/,/, /g")"',
            'df -B1 --output=size,avail / | tail -n1 | { read -r size avail; echo "size=$size"; echo "avail=$avail"; }',
            'echo "kernel=$(uname -r)"',
            'echo "kwin=$(pacman -Q kwin 2>/dev/null | sed "s/^kwin \\(.*\\)-[0-9]*$/KWin \\1/")"',
            'echo "base=$(. /etc/os-release && echo "$NAME")"'
        ].join("\n")]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                for (const line of text.split("\n")) {
                    const at = line.indexOf("=")
                    if (at > 0)
                        found[line.slice(0, at)] = line.slice(at + 1).trim()
                }
                page.info = found
            }
        }
    }

    Section {
        id: computer
        width: parent.width
        title: Tr.i18n("About this computer")

        Column {
            width: parent.width
            spacing: 12

            Card {
                width: parent.width

                Item {
                    width: parent.width
                    height: 64

                    Image {
                        id: logo
                        anchors.verticalCenter: parent.verticalCenter
                        width: 48
                        height: 48
                        source: "../icons/launcher.svg"
                        sourceSize: Qt.size(width, height)
                    }
                    Column {
                        anchors { left: logo.right; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        Text {
                            text: "Aevum"
                            color: Theme.txt
                            font { family: Theme.font; pixelSize: 18; weight: Font.Bold }
                        }
                        Text {
                            visible: !!page.info.base
                            text: page.info.base ? Tr.i18nc("the distribution Aevum is built on", "Based on %1", page.info.base) : ""
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: 12 }
                        }
                    }
                }
            }

            Card {
                width: parent.width

                Repeater {
                    model: page.rows

                    Item {
                        id: row
                        required property var modelData
                        width: parent.width
                        height: Math.max(34, value.implicitHeight + 14)

                        Text {
                            id: label
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.label
                            color: Theme.sub
                            font { family: Theme.font; pixelSize: Theme.fontSize }
                        }
                        // Selectable, so it can be copied into a bug report.
                        TextEdit {
                            id: value
                            anchors { right: parent.right; left: label.right; leftMargin: 16; verticalCenter: parent.verticalCenter }
                            horizontalAlignment: TextEdit.AlignRight
                            wrapMode: TextEdit.Wrap
                            readOnly: true
                            selectByMouse: true
                            text: row.modelData.value
                            color: Theme.txt
                            selectionColor: Theme.accent
                            selectedTextColor: "white"
                            font { family: Theme.font; pixelSize: Theme.fontSize; weight: Font.DemiBold }
                        }
                    }
                }
            }
        }
    }

    Section {
        id: welcome
        visible: page.hasWelcome
        width: parent.width
        title: Tr.i18n("First setup")

        Card {
            width: parent.width

            SettingRow {
                text: Tr.i18n("Welcome screen")
                detail: Tr.i18n("The questions of the first start: keyboard, wallpaper, layout and more")
                TextButton {
                    outlined: true
                    text: Tr.i18nc("button: open the welcome screen", "Open")
                    onClicked: Quickshell.execDetached(["kstart", "--", "aevum-welcome"])
                }
            }
        }
    }
}
