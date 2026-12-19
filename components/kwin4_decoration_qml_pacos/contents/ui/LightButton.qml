// SPDX-License-Identifier: GPL-2.0-or-later
import QtQuick
import QtQuick.Shapes
import org.kde.kwin.decoration

DecorationButton {
    id: btn
    property real size
    width: 22
    height: size
    readonly property bool closeLight: buttonType === DecorationOptions.DecorationButtonClose
    readonly property bool minimizeLight: buttonType === DecorationOptions.DecorationButtonMinimize
    readonly property bool maximizeLight: !closeLight && !minimizeLight
    readonly property bool restored: decoration.client.maximized
    readonly property color light: closeLight ? "#ff5f57" : minimizeLight ? "#febc2e" : "#28c840"
    Rectangle {
        anchors.centerIn: parent
        width: 14
        height: 14
        radius: 7
        color: btn.pressed ? Qt.darker(btn.light,1.25) : btn.light
        border.width: 1
        border.color: "#19000000"
        Item {
            anchors.fill: parent
            visible: (btn.hovered || btn.pressed) && !btn.maximizeLight
            rotation: btn.closeLight ? 45 : 0
            Rectangle {
                anchors.centerIn: parent
                width: btn.closeLight ? 9 : 8
                height: 1.6
                radius: 1
                antialiasing: true
                color: Qt.darker(btn.light, 2.8)
            }
            Rectangle {
                anchors.centerIn: parent
                visible: !btn.minimizeLight
                width: 1.6
                height: btn.closeLight ? 9 : 8
                radius: 1
                antialiasing: true
                color: Qt.darker(btn.light, 2.8)
            }
        }
        // macOS-style zoom glyph: two triangles, pointing outward to
        // maximize and inward to restore.
        Shape {
            id: zoomGlyph
            anchors.centerIn: parent
            width: 12
            height: 12
            scale: 0.85
            visible: (btn.hovered || btn.pressed) && btn.maximizeLight
            preferredRendererType: Shape.CurveRenderer
            // Triangle corner points, in a 12x12 box.
            readonly property var a: btn.restored
                ? [[6.5, 1.5], [10.5, 5.5], [6.5, 5.5]]
                : [[4.5, 2.5], [9.5, 2.5], [9.5, 7.5]]
            readonly property var b: btn.restored
                ? [[5.5, 10.5], [1.5, 6.5], [5.5, 6.5]]
                : [[7.5, 9.5], [2.5, 9.5], [2.5, 4.5]]
            ShapePath {
                fillColor: Qt.darker(btn.light, 2.8)
                strokeWidth: -1
                startX: zoomGlyph.a[0][0]; startY: zoomGlyph.a[0][1]
                PathLine { x: zoomGlyph.a[1][0]; y: zoomGlyph.a[1][1] }
                PathLine { x: zoomGlyph.a[2][0]; y: zoomGlyph.a[2][1] }
                PathLine { x: zoomGlyph.a[0][0]; y: zoomGlyph.a[0][1] }
            }
            ShapePath {
                fillColor: Qt.darker(btn.light, 2.8)
                strokeWidth: -1
                startX: zoomGlyph.b[0][0]; startY: zoomGlyph.b[0][1]
                PathLine { x: zoomGlyph.b[1][0]; y: zoomGlyph.b[1][1] }
                PathLine { x: zoomGlyph.b[2][0]; y: zoomGlyph.b[2][1] }
                PathLine { x: zoomGlyph.b[0][0]; y: zoomGlyph.b[0][1] }
            }
        }
    }
}
