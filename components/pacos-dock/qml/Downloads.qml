// SPDX-License-Identifier: GPL-3.0-or-later
// The newest downloads, opened from their icon in the Dock as on macOS: a
// glass panel with a grid, or a fan of files rising from the icon. The fan
// needs a Dock at the bottom; beside a side Dock the grid takes its place.
import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.pacos.dockapp

Window {
    id: downloads
    required property Item dock
    required property Item tile
    color: "transparent"
    visible: false
    title: i18n("Downloads")
    // main.cpp tells the App name widget while this is open, as it does for
    // the launchpad.
    objectName: "pacosDownloads"

    // Full screen, under the Dock, to catch the clicks beside the files.
    // KWin takes "utility" for the window type and leaves such windows out of
    // its opening and closing effect, which would shrink the whole screen-sized
    // surface to its middle; the files move out of the Dock icon and back.
    LayerShell.Window.scope: "utility"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
        | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: opened
        ? LayerShell.Window.KeyboardInteractivityExclusive : LayerShell.Window.KeyboardInteractivityNone
    width: Screen.width
    height: Screen.height

    readonly property bool fan: DockConfig.downloadsView === "fan" && !dock.vertical
    // The middle of the Dock icon along the screen edge, taken on opening,
    // before the magnified icons move back.
    property real origin: 0
    // From the screen edge to just above the Dock's largest icon.
    readonly property real clearance: dock.footGap + dock.peakSize + 12

    // Whether the files are out, or on their way; the window itself stays
    // until they are back in the icon.
    property bool opened: false
    // How far the files are out of the icon, 0 to 1.
    property real progress: 0
    NumberAnimation {
        id: motion
        target: downloads
        property: "progress"
        duration: 220
        easing.type: downloads.opened ? Easing.OutCubic : Easing.InCubic
        onFinished: if (!downloads.opened) downloads.visible = false
    }

    function toggle() {
        if (opened) {
            close()
            return
        }
        if (!visible) {
            const center = tile.mapToItem(null, tile.width / 2, tile.height / 2)
            origin = dock.vertical ? center.y : center.x
        }
        opened = true
        visible = true
        motion.stop()
        motion.to = 1
        motion.start()
    }
    function close() {
        if (!opened) return
        opened = false
        motion.stop()
        motion.to = 0
        motion.start()
    }
    function openFolder() { open(files.folder) }
    // This window has to outlive the call, as it does with close(). From the
    // icon's menu it is not open, and the Dock stands in for it.
    function open(url) {
        DockConfig.openFile(url, visible ? downloads : dock.Window.window)
        close()
    }

    DownloadsModel {
        id: files
        active: downloads.visible
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: downloads.close()
    }

    Loader {
        anchors.fill: parent
        active: downloads.visible
        // No second file while the first one opens.
        enabled: downloads.opened
        focus: true
        Keys.onEscapePressed: downloads.close()
        sourceComponent: downloads.fan ? fanView : gridView
    }

    Component {
        id: gridView
        Item {
            Rectangle {
                id: frame
                readonly property int columns: Math.max(3, Math.min(5, files.count))
                readonly property int rows: Math.max(1, Math.min(4, Math.ceil(files.count / columns)))
                readonly property real edgeRoom: 12
                readonly property bool scrolls: files.count > columns * rows
                // Room for the scroll bar beside the last column.
                readonly property real scrollRoom: scrolls ? 14 : 0
                width: columns * grid.cellWidth + scrollRoom + 2 * inset
                height: Math.min(header.height + rows * grid.cellHeight + 2 * inset,
                                 parent.height - (downloads.dock.vertical ? 80 : downloads.clearance + 48))
                x: Math.round(downloads.dock.vertical
                    ? (downloads.dock.edge === "left" ? downloads.clearance : parent.width - downloads.clearance - width)
                    : Math.max(edgeRoom, Math.min(parent.width - width - edgeRoom, downloads.origin - width / 2)))
                y: Math.round(downloads.dock.vertical
                    ? Math.max(48, Math.min(parent.height - height - edgeRoom, downloads.origin - height / 2))
                    : parent.height - downloads.clearance - height)
                // Out of the Dock icon and back into it.
                transform: Scale {
                    readonly property real iconMiddle: downloads.dock.footGap + downloads.dock.baseSize / 2
                    origin.x: (downloads.dock.vertical
                        ? (downloads.dock.edge === "left" ? iconMiddle : downloads.width - iconMiddle)
                        : downloads.origin) - frame.x
                    origin.y: (downloads.dock.vertical ? downloads.origin : downloads.height - iconMiddle) - frame.y
                    xScale: downloads.progress
                    yScale: downloads.progress
                }
                // Glass like the launchpad's.
                radius: DockConfig.cornerRadius
                readonly property real inset: Math.max(10, Math.round(radius / 2))
                Kirigami.Theme.colorSet: Kirigami.Theme.Window
                Kirigami.Theme.inherit: false
                color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                               Kirigami.Theme.backgroundColor.b, DockConfig.glassOpacity / 100)
                WindowBlur {
                    anchors.fill: parent
                    radius: frame.radius
                }
                FrostedSheen {
                    radius: frame.radius
                    strength: DockConfig.glassHighlight / 100
                }
                // Clicks inside the panel do not close it.
                MouseArea {
                    anchors.fill: parent
                }
                Item {
                    id: header
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: frame.inset }
                    height: 40
                    Controls.Label {
                        anchors { left: parent.left; leftMargin: 8; right: openButton.left; verticalCenter: parent.verticalCenter }
                        text: i18n("Downloads")
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Controls.ToolButton {
                        id: openButton
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        icon.name: "folder-open"
                        text: i18n("Open in File Manager")
                        onClicked: downloads.openFolder()
                    }
                }
                Controls.Label {
                    anchors.centerIn: grid
                    visible: files.count === 0
                    opacity: 0.7
                    text: i18n("No downloads")
                }
                Controls.ScrollBar {
                    id: scrollBar
                    anchors { right: parent.right; rightMargin: frame.inset; top: grid.top; bottom: grid.bottom }
                }
                GridView {
                    id: grid
                    anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: parent.bottom }
                    anchors { leftMargin: frame.inset; rightMargin: frame.inset + frame.scrollRoom; bottomMargin: frame.inset }
                    cellWidth: 116
                    cellHeight: 118
                    clip: true
                    focus: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: files
                    currentIndex: -1
                    keyNavigationEnabled: true
                    Keys.onReturnPressed: if (currentItem) downloads.open(currentItem.url)
                    Keys.onEnterPressed: if (currentItem) downloads.open(currentItem.url)
                    Controls.ScrollBar.vertical: scrollBar
                    delegate: Item {
                        id: entry
                        required property int index
                        required property string name
                        required property url url
                        required property string iconName
                        required property bool picture
                        width: grid.cellWidth
                        height: grid.cellHeight
                        Accessible.role: Accessible.Button
                        Accessible.name: name
                        Accessible.onPressAction: downloads.open(url)
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            // Concentric with the panel's corner, as far
                            // in as the selection is.
                            radius: Math.max(4, frame.radius - frame.inset - anchors.margins)
                            visible: area.containsMouse || entry.GridView.isCurrentItem
                            color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g,
                                           Kirigami.Theme.highlightColor.b, 0.18)
                        }
                        DownloadIcon {
                            id: entryIcon
                            width: 56
                            height: 56
                            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 10 }
                            url: entry.url
                            iconName: entry.iconName
                            picture: entry.picture
                        }
                        Controls.Label {
                            anchors { top: entryIcon.bottom; topMargin: 6; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8 }
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: entry.name
                        }
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: downloads.open(entry.url)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: fanView
        Item {
            id: fan
            readonly property real step: 60
            readonly property real iconSize: 46
            readonly property real bottomLine: height - downloads.clearance
            // The files that fit under the top bar, with the folder above them.
            readonly property int shown: Math.max(0, Math.min(files.count, 9, Math.floor((bottomLine - 60) / step) - 1))
            // The files stand upright, like stairs: each this much further to
            // the right than the one below.
            readonly property real stair: 14
            readonly property real middle: Math.min(width - stair * shown - iconSize, downloads.origin)

            // The files rise from the Dock icon and drop back into it.
            readonly property real spread: downloads.progress
            readonly property real iconLine: height - downloads.dock.footGap - (downloads.dock.baseSize + iconSize) / 2

            component Blade: Item {
                id: blade
                property int place
                property string label
                default property alias content: holder.data
                signal clicked()
                Accessible.role: Accessible.Button
                Accessible.name: label
                Accessible.onPressAction: clicked()
                width: holder.width + 10 + pill.width
                height: fan.iconSize
                // On whole pixels: text drawn between them is blurred.
                x: Math.round(downloads.origin + (fan.middle + fan.stair * place - downloads.origin) * fan.spread
                              + holder.width / 2 - width)
                y: Math.round(fan.iconLine + (fan.bottomLine - fan.iconSize - place * fan.step - fan.iconLine) * fan.spread)
                opacity: Math.min(1, fan.spread * 2)
                Rectangle {
                    id: pill
                    anchors { right: holder.left; rightMargin: 10 }
                    y: Math.round((parent.height - height) / 2)
                    width: Math.ceil(Math.min(text.implicitWidth, 260)) + 20
                    height: Math.ceil(text.implicitHeight) + 8
                    radius: height / 2
                    Kirigami.Theme.colorSet: Kirigami.Theme.Window
                    Kirigami.Theme.inherit: false
                    readonly property color plain: Kirigami.Theme.backgroundColor
                    color: bladeArea.containsMouse ? Kirigami.Theme.highlightColor : Qt.rgba(plain.r, plain.g, plain.b, 0.92)
                    border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                          Kirigami.Theme.textColor.b, 0.12)
                    Text {
                        id: text
                        x: 10
                        y: 4
                        width: parent.width - 20
                        // As Breeze draws labels.
                        renderType: Text.NativeRendering
                        elide: Text.ElideMiddle
                        textFormat: Text.PlainText
                        text: blade.label
                        font: Kirigami.Theme.defaultFont
                        color: bladeArea.containsMouse ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                    }
                }
                Item {
                    id: holder
                    anchors.right: parent.right
                    width: fan.iconSize
                    height: fan.iconSize
                }
                MouseArea {
                    id: bladeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: blade.clicked()
                }
            }

            Repeater {
                model: files
                delegate: Blade {
                    id: file
                    required property int index
                    required property string name
                    required property url url
                    required property string iconName
                    required property bool picture
                    visible: index < fan.shown
                    place: index
                    label: name
                    onClicked: downloads.open(url)
                    DownloadIcon {
                        anchors.fill: parent
                        url: file.url
                        iconName: file.iconName
                        picture: file.picture && file.visible
                    }
                }
            }
            Blade {
                place: fan.shown
                label: files.count === 0 ? i18n("No downloads") : i18n("Open in File Manager")
                onClicked: downloads.openFolder()
                Kirigami.Icon {
                    anchors.fill: parent
                    source: "folder-open"
                }
            }
        }
    }
}
