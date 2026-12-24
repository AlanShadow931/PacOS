// SPDX-License-Identifier: GPL-3.0-or-later
// Asks before the Trash is emptied, as a small glass panel in the middle of
// the screen like the alerts of macOS.
import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.pacos.dockapp

Window {
    id: alert
    color: "transparent"
    visible: false
    title: i18n("Empty Trash")
    // main.cpp tells the App name widget while this is open, as it does for
    // the launchpad.
    objectName: "pacosEmptyTrash"

    // A layer surface, as a window of the Dock would show up in the Dock.
    // Without anchors it sits in the middle.
    LayerShell.Window.scope: "pacos-alert"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorNone
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
    width: 300
    height: Math.ceil(content.implicitHeight + 2 * frame.inset)

    onVisibleChanged: if (visible) confirm.forceActiveFocus()

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: DockConfig.cornerRadius
        readonly property real inset: Math.max(16, Math.round(radius / 2))
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.inherit: false
        color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                       Kirigami.Theme.backgroundColor.b, Math.max(0.8, DockConfig.glassOpacity / 100))
        WindowBlur {
            anchors.fill: parent
            radius: frame.radius
        }
        FrostedSheen {
            radius: frame.radius
            strength: DockConfig.glassHighlight / 100
        }

        component AlertButton: Controls.AbstractButton {
            id: button
            property bool strong: false
            width: (content.width - buttons.spacing) / 2
            height: 32
            Keys.onReturnPressed: click()
            Keys.onEnterPressed: click()
            background: Rectangle {
                // Concentric with the panel, as far as the height allows.
                radius: Math.min(height / 2, Math.max(6, frame.radius - frame.inset))
                color: button.strong ? Kirigami.Theme.highlightColor
                    : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.12)
                opacity: button.pressed ? 0.75 : 1
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -3
                    radius: parent.radius + 3
                    color: "transparent"
                    border.width: 2
                    border.color: Kirigami.Theme.highlightColor
                    opacity: 0.5
                    visible: button.visualFocus
                }
            }
            contentItem: Text {
                text: button.text
                font: Kirigami.Theme.defaultFont
                color: button.strong ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                renderType: Text.NativeRendering
            }
        }

        Column {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: frame.inset
            spacing: 10
            Keys.onEscapePressed: alert.visible = false
            Kirigami.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64
                height: 64
                source: "user-trash-full"
            }
            Text {
                width: parent.width
                text: i18n("Are you sure you want to permanently erase the items in the Trash?")
                font.family: Kirigami.Theme.defaultFont.family
                font.pointSize: Kirigami.Theme.defaultFont.pointSize
                font.bold: true
                color: Kirigami.Theme.textColor
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                renderType: Text.NativeRendering
            }
            Text {
                width: parent.width
                text: i18n("You can’t undo this action.")
                font: Kirigami.Theme.defaultFont
                color: Kirigami.Theme.textColor
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                renderType: Text.NativeRendering
            }
            Item { width: 1; height: 1 }
            Row {
                id: buttons
                spacing: 8
                AlertButton {
                    text: i18n("Cancel")
                    KeyNavigation.tab: confirm
                    KeyNavigation.right: confirm
                    onClicked: alert.visible = false
                }
                AlertButton {
                    id: confirm
                    text: i18n("Empty Trash")
                    strong: true
                    onClicked: {
                        alert.visible = false
                        Trash.empty()
                    }
                }
            }
        }
    }
}
