// SPDX-License-Identifier: GPL-3.0-or-later
// Asks before the Trash is emptied, as a small glass panel in the middle of
// the screen like the alerts of macOS. It has the words of the file manager's
// question, and the two share "Do not ask again".
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Window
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

    function ask() {
        if (!Trash.asksToEmpty()) {
            Trash.empty()
            return
        }
        never.checked = false
        visible = true
    }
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

        Column {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: frame.inset
            spacing: 10
            Keys.onEscapePressed: alert.visible = false
            // Also from the check box; the buttons take the key themselves.
            Keys.onReturnPressed: confirm.click()
            Keys.onEnterPressed: confirm.click()
            Kirigami.Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64
                height: 64
                source: "user-trash-full"
            }
            Text {
                width: parent.width
                text: i18n("Do you want to permanently delete all items from the Trash?")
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
                text: i18n("This action cannot be undone.")
                font: Kirigami.Theme.defaultFont
                color: Kirigami.Theme.textColor
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                renderType: Text.NativeRendering
            }
            Controls.CheckBox {
                id: never
                anchors.horizontalCenter: parent.horizontalCenter
                text: i18n("Do not ask again")
                KeyNavigation.tab: cancel
            }
            Row {
                id: buttons
                topPadding: 6
                spacing: 8
                AlertButton {
                    id: cancel
                    width: (content.width - buttons.spacing) / 2
                    cornerRadius: frame.radius - frame.inset
                    text: i18n("Cancel")
                    KeyNavigation.tab: confirm
                    KeyNavigation.right: confirm
                    onClicked: alert.visible = false
                }
                AlertButton {
                    id: confirm
                    width: (content.width - buttons.spacing) / 2
                    cornerRadius: frame.radius - frame.inset
                    text: i18n("Empty Trash")
                    strong: true
                    KeyNavigation.tab: never
                    onClicked: {
                        alert.visible = false
                        Trash.empty(!never.checked)
                    }
                }
            }
        }
    }
}
