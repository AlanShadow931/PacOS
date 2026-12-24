// SPDX-License-Identifier: GPL-3.0-or-later
// A button of a PacOS alert: solid in the selection colour for the default
// one, a tint of the text colour for the others. PacOS Alerts uses it too.
import QtQuick
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami

Controls.AbstractButton {
    id: button
    property bool strong: false
    // The corner radius of the panel, less the room up to the button.
    property real cornerRadius: 6
    height: 32
    Keys.onReturnPressed: click()
    Keys.onEnterPressed: click()
    background: Rectangle {
        // Concentric with the panel, as far as the height allows.
        radius: Math.min(height / 2, Math.max(6, button.cornerRadius))
        color: button.strong ? Kirigami.Theme.highlightColor
            : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, button.hovered ? 0.18 : 0.12)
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
        opacity: button.enabled ? 1 : 0.5
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        renderType: Text.NativeRendering
    }
}
