/*
    SPDX-FileCopyrightText: 2012 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2026 PacOS contributors

    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick
import org.kde.kwin.decoration
import org.kde.kwin.decorations.plastik

Decoration {
    function readBorderSize() {
        switch (borderSize) {
        case DecorationOptions.BorderTiny:
            borders.setBorders(3);
            extendedBorders.setAllBorders(0);
            break;
        case DecorationOptions.BorderLarge:
            borders.setBorders(8);
            extendedBorders.setAllBorders(0);
            break;
        case DecorationOptions.BorderVeryLarge:
            borders.setBorders(12);
            extendedBorders.setAllBorders(0);
            break;
        case DecorationOptions.BorderHuge:
            borders.setBorders(18);
            extendedBorders.setAllBorders(0);
            break;
        case DecorationOptions.BorderVeryHuge:
            borders.setBorders(27);
            extendedBorders.setAllBorders(0);
            break;
        case DecorationOptions.BorderOversized:
            borders.setBorders(40);
            extendedBorders.setAllBorders(0);
            break;
        case DecorationOptions.BorderNoSides:
            borders.setBorders(4);
            borders.setSideBorders(1);
            extendedBorders.setSideBorders(3);
            break;
        case DecorationOptions.BorderNone:
            borders.setBorders(1);
            extendedBorders.setBorders(3);
            break;
        case DecorationOptions.BorderNormal: // fall through to default
        default:
            // A hairline frame; the grab area for resizing lies outside it.
            borders.setBorders(1);
            extendedBorders.setAllBorders(4);
            break;
        }
        // Without PacOS Inner Corners the client keeps square corners, so
        // keep it inside the circular outer corner. With it, the client's
        // corners are rounded concentrically and the frame can stay thin.
        if (!root.innerCorners) {
            const inset = Math.ceil(root.cornerRadius * (1 - Math.SQRT1_2)) + 1;
            borders.left = Math.max(borders.left, inset);
            borders.right = Math.max(borders.right, inset);
            borders.bottom = Math.max(borders.bottom, inset);
        }
    }
    function readConfig() {
        // PacOS always centers the title between the window controls.
        root.titleAlignment = Text.AlignHCenter;
        root.animateButtons = decoration.readConfig("animateButtons", true);
        if (decoration.animationsSupported) {
            root.animationDuration = 150;
            root.animateButtons = false;
        }
    }
    ColorHelper {
        id: colorHelper
    }
    DecorationOptions {
        id: options
        deco: decoration
    }
    property int borderSize: decorationSettings.borderSize
    property alias buttonSize: titleRow.captionHeight
    property alias titleAlignment: caption.horizontalAlignment
    property color titleBarColor: options.titleBarColor
    // set by readConfig after Component completed, ensures that buttons do not flicker
    property int animationDuration: 0
    property bool animateButtons: true
    Behavior on titleBarColor {
        ColorAnimation {
            duration: root.animationDuration
        }
    }
    id: root
    alpha: true
    // Concentric geometry, all from one radius R (`cornerRadius=<px>` in the
    // [kwin4_decoration_qml_pacos] group of ~/.config/auroraerc, default 22):
    //  - the title bar is 2R tall, so the traffic lights, centred R from the
    //    top and the left, share the centre of the window's corner arc;
    //  - PacOS Inner Corners rounds the client with R minus the frame width,
    //    the same centre again. It reads the same key; the installer sets
    //    `innerCorners=true` here when it is built.
    readonly property int cornerRadius: Math.max(14, Math.min(40, Math.round(Number(decoration.readConfig("cornerRadius", 22)))))
    readonly property bool innerCorners: decoration.readConfig("innerCorners", false) === true
        || decoration.readConfig("innerCorners", false) === "true"
    readonly property int lightCenter: Math.round(top.height / 2)
    Rectangle {
        anchors.fill: parent
        color: root.titleBarColor
        topLeftRadius: decoration.client.maximized ? 0 : root.cornerRadius
        topRightRadius: topLeftRadius
        bottomLeftRadius: topLeftRadius
        bottomRightRadius: bottomLeftRadius
        antialiasing: true
        Item {
            id: top
            property int topMargin: 0
            property real normalHeight: 2 * root.cornerRadius
            property real maximizedHeight: titleRow.maximizedHeight + 1
            height: decoration.client.maximized ? maximizedHeight : normalHeight
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                topMargin: decoration.client.maximized ? 0 : top.topMargin
                leftMargin: 0
                rightMargin: 0
            }
            Item {
                id: titleRow
                property real captionHeight: 2 * Math.ceil(Math.max(26,caption.implicitHeight + 6) / 2)
                property int topMargin: 3
                property int bottomMargin: 1
                property real normalHeight: captionHeight + bottomMargin + topMargin
                property real maximizedHeight: captionHeight + bottomMargin
                height: captionHeight
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    topMargin: root.lightCenter - Math.round(titleRow.captionHeight / 2) - top.y
                    leftMargin: root.lightCenter - top.x - 11
                    rightMargin: root.lightCenter - 11
                    bottomMargin: titleRow.bottomMargin
                }
                ButtonGroup {
                    id: leftButtonGroup
                    spacing: 0
                    explicitSpacer: root.buttonSize
                    menuButton: menuButtonComponent
                    appMenuButton: appMenuButtonComponent
                    minimizeButton: minimizeButtonComponent
                    maximizeButton: maximizeButtonComponent
                    keepBelowButton: keepBelowButtonComponent
                    keepAboveButton: keepAboveButtonComponent
                    helpButton: helpButtonComponent
                    shadeButton: shadeButtonComponent
                    allDesktopsButton: stickyButtonComponent
                    closeButton: closeButtonComponent
                    buttons: options.titleButtonsLeft
                    anchors {
                        top: parent.top
                        left: parent.left
                    }
                }
                Text {
                    id: caption
                    textFormat: Text.PlainText
                    // Centre on the window, not on the space between the
                    // button groups, and shrink symmetrically to avoid them.
                    readonly property real rowLeft: top.anchors.leftMargin + titleRow.anchors.leftMargin
                    readonly property real rowRight: top.anchors.rightMargin + titleRow.anchors.rightMargin
                    readonly property real windowCenter: titleRow.width / 2 + (rowRight - rowLeft) / 2
                    readonly property real half: Math.max(0, Math.min(windowCenter - (leftButtonGroup.width + 5),
                                                                   titleRow.width - rightButtonGroup.width - 5 - windowCenter))
                    x: windowCenter - half
                    width: 2 * half
                    anchors.verticalCenter: parent.verticalCenter
                    color: options.fontColor
                    Behavior on color {
                        ColorAnimation { duration: root.animationDuration }
                    }
                    text: decoration.client.caption
                    font: options.titleFont
                    elide: Text.ElideMiddle
                    renderType: Text.NativeRendering
                }
                ButtonGroup {
                    id: rightButtonGroup
                    spacing: 0
                    explicitSpacer: root.buttonSize
                    menuButton: menuButtonComponent
                    appMenuButton: appMenuButtonComponent
                    minimizeButton: minimizeButtonComponent
                    maximizeButton: maximizeButtonComponent
                    keepBelowButton: keepBelowButtonComponent
                    keepAboveButton: keepAboveButtonComponent
                    helpButton: helpButtonComponent
                    shadeButton: shadeButtonComponent
                    allDesktopsButton: stickyButtonComponent
                    closeButton: closeButtonComponent
                    buttons: options.titleButtonsRight
                    anchors {
                        top: parent.top
                        right: parent.right
                    }
                }
                Component.onCompleted: {
                    decoration.installTitleItem(titleRow);
                }
            }
        }

    }

    Component {
        id: maximizeButtonComponent
        LightButton {
            objectName: "maximizeButton"
            buttonType: DecorationOptions.DecorationButtonMaximizeRestore
            size: root.buttonSize
        }
    }
    Component {
        id: keepBelowButtonComponent
        PlastikButton {
            buttonType: DecorationOptions.DecorationButtonKeepBelow
            size: root.buttonSize
        }
    }
    Component {
        id: keepAboveButtonComponent
        PlastikButton {
            buttonType: DecorationOptions.DecorationButtonKeepAbove
            size: root.buttonSize
        }
    }
    Component {
        id: helpButtonComponent
        PlastikButton {
            buttonType: DecorationOptions.DecorationButtonQuickHelp
            size: root.buttonSize
        }
    }
    Component {
        id: minimizeButtonComponent
        LightButton {
            buttonType: DecorationOptions.DecorationButtonMinimize
            size: root.buttonSize
        }
    }
    Component {
        id: shadeButtonComponent
        PlastikButton {
            buttonType: DecorationOptions.DecorationButtonShade
            size: root.buttonSize
        }
    }
    Component {
        id: stickyButtonComponent
        PlastikButton {
            buttonType: DecorationOptions.DecorationButtonOnAllDesktops
            size: root.buttonSize
        }
    }
    Component {
        id: closeButtonComponent
        LightButton {
            buttonType: DecorationOptions.DecorationButtonClose
            size: root.buttonSize
        }
    }
    Component {
        id: menuButtonComponent
        MenuButton {
            width: root.buttonSize
            height: root.buttonSize
        }
    }
    Component {
        id: appMenuButtonComponent
        PlastikButton {
            buttonType: DecorationOptions.DecorationButtonApplicationMenu
            size: root.buttonSize
        }
    }
    Component.onCompleted: {
        borders.setBorders(1);
        borders.setTitle(top.normalHeight);
        maximizedBorders.setTitle(top.maximizedHeight);
        readBorderSize();
        readConfig();
    }
    Connections {
        target: decoration
        function onConfigChanged() {
            root.readConfig()
        }
    }
    Connections {
        target: decorationSettings
        function onBorderSizeChanged() {
            root.readBorderSize();
        }
    }
}
