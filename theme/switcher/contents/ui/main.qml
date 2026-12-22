/*
 Aevum's window switcher (Alt+Tab): our own layout for KWin's switcher, with live previews.
 The glass background, blur and shadow come from PlasmaCore.Dialog using the "aevum"
 Plasma theme (theme/plasma/). KWin handles the keys and the order.
*/
import QtCore
import QtQuick
import QtQuick.Window
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

KWin.TabBoxSwitcher {
    id: tabBox

    // KWin gives the keys to the first window, so the panel comes first in the file.
    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Dialog {
            id: dialog
            // KWin's aevumpopups effect recognizes the card by this title and animates it like
            // the shell's popups (fade and a small slide); otherwise the built-in effects would.
            title: "aevum-switcher"
            location: PlasmaCore.Types.Floating
            flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + Math.round((tabBox.screenGeometry.width - width) / 2)
            y: tabBox.screenGeometry.y + Math.round((tabBox.screenGeometry.height - height) / 2)
            // Appears after the dimming so that it ends up above it.
            visible: false
            Component.onCompleted: Qt.callLater(() => dialog.visible = true)

            mainItem: Item {
                id: panel

                // Accent color chosen in Aevum Settings. The panel is created anew each time the
                // switcher opens, so a change shows without restarting KWin.
                Settings {
                    id: accentStore
                    location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/aevum/accent.conf"
                }
                readonly property color accent: {
                    const value = String(accentStore.value("accent", ""))
                    return /^#[0-9a-f]{6}$/i.test(value) ? value : "#1677ff"
                }
                // The corner light of the glass panels, at the level picked in Aevum Settings
                // (Glass outline). The card reaches past this item by the margins of the Plasma
                // theme (MARGIN and R in theme/plasma/generate.py), which draws the rest of the rim.
                Settings {
                    id: glassStore
                    location: StandardPaths.writableLocation(StandardPaths.GenericConfigLocation) + "/aevum/glass.conf"
                }
                property string outline: "normal"
                Component.onCompleted: outline = String(glassStore.value("outline", "normal"))
                ShaderEffect {
                    anchors.fill: parent
                    anchors.margins: -12
                    visible: specStrength > 0
                    readonly property size size: Qt.size(width, height)
                    readonly property real radius: 30
                    readonly property real specStrength: ({ off: 0, subtle: .5, strong: 1.5 })[panel.outline] ?? 1
                    fragmentShader: "shaders/cornerlight.frag.qsb"
                }
                // Colors from the design.
                readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < .5
                readonly property color selected: dark ? Qt.rgba(1, 1, 1, .15) : Qt.rgba(1, 1, 1, .8)
                readonly property color hovered: dark ? Qt.rgba(1, 1, 1, .08) : Qt.rgba(1, 1, 1, .5)

                readonly property int count: grid.count
                readonly property real aspect: tabBox.screenGeometry.width / tabBox.screenGeometry.height
                readonly property int pad: 10       // inner margin of a tile
                readonly property int caption: 40   // row of icon and title
                readonly property real maxWidth: tabBox.screenGeometry.width * .9
                readonly property real maxHeight: tabBox.screenGeometry.height * .8

                // The largest preview width with which all windows fit.
                readonly property int preview: {
                    for (let w = 240; w > 120; w -= 10) {
                        const columns = Math.max(1, Math.floor(maxWidth / (w + pad * 2)))
                        const rows = Math.ceil(count / columns)
                        if (rows * (w / aspect + caption + pad * 2) <= maxHeight)
                            return w
                    }
                    return 120
                }
                readonly property int columns: Math.max(1, Math.min(count, Math.floor(maxWidth / grid.cellWidth)))

                width: columns * grid.cellWidth
                height: Math.min(maxHeight, Math.max(1, Math.ceil(count / columns)) * grid.cellHeight)

                GridView {
                    id: grid
                    anchors.fill: parent
                    clip: true
                    focus: true
                    model: tabBox.model
                    cellWidth: panel.preview + panel.pad * 2
                    cellHeight: Math.round(panel.preview / panel.aspect) + panel.caption + panel.pad * 2
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationWraps: true
                    highlightMoveDuration: 0
                    currentIndex: tabBox.currentIndex
                    onCurrentIndexChanged: tabBox.currentIndex = currentIndex

                    delegate: Item {
                        id: tile
                        required property int index
                        required property var model
                        width: grid.cellWidth
                        height: grid.cellHeight

                        HoverHandler { id: hover }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: tabBox.model.activate(tile.index)
                        }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: 20
                            color: GridView.isCurrentItem || tile.index === grid.currentIndex ? panel.selected
                                : hover.hovered ? panel.hovered : "transparent"
                            border.width: tile.index === grid.currentIndex ? 2 : 0
                            border.color: panel.accent
                        }

                        // WindowThumbnail takes its size from the window, so it needs a holder around it.
                        Item {
                            id: frame
                            x: panel.pad
                            y: panel.pad
                            width: panel.preview
                            height: Math.round(panel.preview / panel.aspect)

                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                wId: tile.model.windowId
                            }
                        }

                        Row {
                            anchors.top: frame.bottom
                            anchors.topMargin: 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 7

                            Kirigami.Icon {
                                id: icon
                                width: 24
                                height: 24
                                source: tile.model.icon
                            }
                            Text {
                                anchors.verticalCenter: icon.verticalCenter
                                width: Math.min(implicitWidth, panel.preview - 31)
                                elide: Text.ElideRight
                                text: tile.model.caption
                                textFormat: Text.PlainText
                                color: Kirigami.Theme.textColor
                                font { family: "Inter"; pixelSize: 12; weight: Font.DemiBold }
                            }
                        }

                        // Close.
                        Rectangle {
                            anchors { top: parent.top; right: parent.right; margins: 8 }
                            width: 26
                            height: 26
                            radius: 13
                            visible: hover.hovered && tile.model.closeable === true
                            color: close.containsMouse ? "#e5484d" : Qt.rgba(0, 0, 0, .55)

                            Repeater {
                                model: [45, -45]
                                Rectangle {
                                    required property int modelData
                                    anchors.centerIn: parent
                                    width: 12
                                    height: 2
                                    radius: 1
                                    color: "white"
                                    rotation: modelData
                                }
                            }
                            MouseArea {
                                id: close
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: tabBox.model.close(tile.index)
                            }
                        }
                    }
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Left)
                        grid.moveCurrentIndexLeft()
                    else if (event.key === Qt.Key_Right)
                        grid.moveCurrentIndexRight()
                    else if (event.key === Qt.Key_Up)
                        grid.moveCurrentIndexUp()
                    else if (event.key === Qt.Key_Down)
                        grid.moveCurrentIndexDown()
                }
            }

            // Otherwise Qt would report a fatal error on a graphics reset.
            onSceneGraphError: () => {}
        }
    }

    // Slight dimming behind the panel. It is a normal window for KWin, so without the title
    // the built-in scale effect would grow it from the middle (aevumpopups only fades it).
    Instantiator {
        active: tabBox.visible
        delegate: Window {
            title: "aevum-switcher-dim"
            x: tabBox.screenGeometry.x
            y: tabBox.screenGeometry.y
            width: tabBox.screenGeometry.width
            height: tabBox.screenGeometry.height
            flags: Qt.BypassWindowManagerHint | Qt.FramelessWindowHint
            color: Qt.rgba(0, 8 / 255, 35 / 255, .35)
            visible: true
        }
    }
}
