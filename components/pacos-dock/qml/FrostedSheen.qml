// SPDX-License-Identifier: GPL-3.0-or-later
// The edge and light of frosted glass, laid over a glass rectangle, as on
// the Dock of macOS 11 to 15: a translucent dark outer line that parts the
// glass from what is behind it, a translucent light line just inside it
// where the glass edge catches the light, and a sheen fading out down the
// top half. Dark glass shows more of the light line, light glass less of
// the dark one.
import QtQuick
import org.kde.kirigami as Kirigami

Item {
    id: sheen
    property real radius: 0
    // The light: 1 is standard, 0 none, 2 twice as much.
    property real strength: 1
    anchors.fill: parent
    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false
    readonly property color glassColor: Kirigami.Theme.backgroundColor
    // Light glass shows the light less; give it more.
    readonly property bool lightScheme: Kirigami.ColorUtils.brightnessForColor(glassColor) === Kirigami.ColorUtils.Light

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, sheen.radius - 1)
        visible: sheen.strength > 0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, Math.min(1, (sheen.lightScheme ? 0.22 : 0.09) * sheen.strength)) }
            GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0) }
        }
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, sheen.radius - 1)
        visible: sheen.strength > 0
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, Math.min(1, (sheen.lightScheme ? 0.5 : 0.2) * sheen.strength))
    }
    Rectangle {
        anchors.fill: parent
        radius: sheen.radius
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, sheen.lightScheme ? 0.12 : 0.45)
    }
}
