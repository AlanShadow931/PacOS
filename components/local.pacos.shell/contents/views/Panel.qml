/*
    SPDX-FileCopyrightText: 2012 Marco Martin <mart@kde.org>

    SPDX-FileCopyrightText: 2026 AlanShadow931 (PacOS modifications)

    SPDX-License-Identifier: GPL-2.0-or-later

    Modified for PacOS: derived from Plasma Desktop's views/Panel.qml
    (plasma-workspace); changed in 2026 for edge reveal, blur and Dock layout.
*/

import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell
import QtQuick.Layouts
import QtQml

import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg
import org.kde.taskmanager as TaskManager
import org.kde.kwindowsystem
import org.kde.kirigami as Kirigami
import org.kde.plasma.shell
import org.kde.plasma.workspace.keyboardlayout as Keyboards

import org.kde.plasma.plasmoid

Item {
    id: root

    property ContainmentItem containment

    // The dock publishes its visual plate separately from its transparent icon headroom.
    property rect dockPlate: Qt.rect(0,0,0,0)
    readonly property bool isPacosDock: dockPlate.width > 0 && dockPlate.height > 0
    property int dockIdleWidth: 0
    property bool dockNeedsHoverSpace: false
    readonly property bool dockCanCompact: isPacosDock && bottomEdge && !verticalPanel
        && !floating && panel.visibilityMode !== Panel.NormalPanel && !panel.userConfiguring
        && dockIdleWidth > 0 && !dockNeedsHoverSpace
    property bool dockCompactEdge: false
    property bool dockFirstCompact: true
    // Register the first edge with the idle plate width immediately. Later
    // retractions wait until the panel has slid out: resizing it while it is
    // visible flashes. KWin resizes the reveal edge (and its glow) with the
    // window, so keep this wait no longer than the slide-out itself
    // (Plasma asks to hide 50 ms after the pointer leaves; KWin slides for
    // about one longDuration).
    Timer {
        id: dockCompactDelay
        interval: Math.max(260, Kirigami.Units.longDuration + 60)
        onTriggered: if (root.dockCanCompact) root.dockCompactEdge = true
    }
    onDockNeedsHoverSpaceChanged: {
        if (dockNeedsHoverSpace && panel.visibilityMode !== Panel.NormalPanel) dockFirstCompact = false
    }
    onDockCanCompactChanged: {
        if (dockCanCompact) {
            if (dockFirstCompact) {
                dockFirstCompact = false
                dockCompactEdge = true
            } else {
                dockCompactDelay.restart()
            }
        } else {
            dockCompactDelay.stop()
            dockCompactEdge = false
            if (panel.visibilityMode === Panel.NormalPanel) dockFirstCompact = true
        }
    }
    function pacosSetDockGeometry(rect, thickness, idleWidth, needsHoverSpace) {
        if (dockPlate !== rect) dockPlate = rect
        dockIdleWidth = idleWidth
        dockNeedsHoverSpace = needsHoverSpace
        if (thickness > 0 && panel.thickness !== thickness) panel.thickness = thickness
    }
    readonly property real normalPanelX: rightEdge ? fixedLeftFloatingPadding + fixedRightFloatingPadding*(1-floatingness) : leftFloatingPadding
    readonly property real normalPanelY: bottomEdge ? fixedTopFloatingPadding + fixedBottomFloatingPadding*(1-floatingness) : topFloatingPadding
    readonly property real normalPanelWidth: verticalPanel ? panel.thickness : width-leftFloatingPadding-rightFloatingPadding
    readonly property real normalPanelHeight: verticalPanel ? height-topFloatingPadding-bottomFloatingPadding : panel.thickness

    property bool floatingPrefix: floatingPanelSvg.usedPrefix === "floating"
    readonly property bool verticalPanel: containment?.plasmoid?.formFactor === PlasmaCore.Types.Vertical

    readonly property real spacingAtMinSize: Math.floor(Math.max(1, panel.thickness - Kirigami.Units.iconSizes.smallMedium)/2)
    KSvg.FrameSvgItem {
        id: thickPanelSvg
        visible: false
        prefix: 'thick'
        imagePath: "widgets/panel-background"
    }
    KSvg.FrameSvgItem {
        id: floatingPanelSvg
        visible: false
        prefix: ['floating', '']
        imagePath: "widgets/panel-background"
    }

    readonly property bool rightEdge: containment?.plasmoid?.location === PlasmaCore.Types.RightEdge
    readonly property bool bottomEdge: containment?.plasmoid?.location === PlasmaCore.Types.BottomEdge

    readonly property int bottomFloatingPadding: Math.round(fixedBottomFloatingPadding * floatingness)
    readonly property int leftFloatingPadding: Math.round(fixedLeftFloatingPadding * floatingness)
    readonly property int rightFloatingPadding: Math.round(fixedRightFloatingPadding * floatingness)
    readonly property int topFloatingPadding: Math.round(fixedTopFloatingPadding * floatingness)


    // NOTE: Many of the properties in this file are accessed directly in C++ PanelView!
    // If you change these, make sure to also correct the related code in panelview.cpp.
    readonly property int fixedBottomFloatingPadding: floating && (floatingPrefix ? floatingPanelSvg.fixedMargins.bottom : 8)
    readonly property int fixedLeftFloatingPadding: floating && (floatingPrefix ? floatingPanelSvg.fixedMargins.left   : 8)
    readonly property int fixedRightFloatingPadding: floating && (floatingPrefix ? floatingPanelSvg.fixedMargins.right  : 8)
    readonly property int fixedTopFloatingPadding: floating && (floatingPrefix ? floatingPanelSvg.fixedMargins.top    : 8)

    readonly property int topPadding: Math.round(Math.min(thickPanelSvg.fixedMargins.top + Kirigami.Units.smallSpacing, spacingAtMinSize));
    readonly property int bottomPadding: Math.round(Math.min(thickPanelSvg.fixedMargins.bottom + Kirigami.Units.smallSpacing, spacingAtMinSize));
    readonly property int leftPadding: Math.round(Math.min(thickPanelSvg.fixedMargins.left + Kirigami.Units.smallSpacing, spacingAtMinSize));
    readonly property int rightPadding: Math.round(Math.min(thickPanelSvg.fixedMargins.right + Kirigami.Units.smallSpacing, spacingAtMinSize));

    readonly property int minPanelHeight: translucentItem.minimumDrawingHeight
    readonly property int minPanelWidth: translucentItem.minimumDrawingWidth

    // This value is read from panelview.cpp which needs it to decide which border should be enabled
    property real topShadowMargin: -floatingTranslucentItem.y
    property real leftShadowMargin: -floatingTranslucentItem.x
    property real rightShadowMargin: -(width - floatingTranslucentItem.width - floatingTranslucentItem.x)
    property real bottomShadowMargin: -(height - floatingTranslucentItem.height - floatingTranslucentItem.y)

    property var panelMask: floatingness === 0 ? (panelOpacity === 1 ? opaqueItem.mask : translucentItem.mask) : (panelOpacity === 1 ? floatingOpaqueItem.mask : floatingTranslucentItem.mask)

    // The point is read from panelview.cpp and is used as an offset for the mask
    readonly property point floatingTranslucentItemOffset: Qt.point(floatingTranslucentItem.x, floatingTranslucentItem.y)
    // Plasma's PanelView listens to panelMaskChanged, but not to the mask offset.
    // Refresh the region even when the shape is unchanged and only its position moves.
    onFloatingTranslucentItemOffsetChanged: {
        if (root.isPacosDock) Qt.callLater(refreshDockMask)
    }
    function refreshDockMask() {
        if (isPacosDock) panelMaskChanged()
    }
    onDockPlateChanged: Qt.callLater(refreshDockMask)

    // Reserve only the visible dock plate; magnified icons use transparent
    // headroom above it. Plasma remains in charge of autohide and edit mode.
    readonly property int dockExclusiveZone: Math.max(1, Math.ceil(height - dockPlate.y))
    readonly property var dockLayer: isPacosDock ? panel.LayerShell.Window : null
    function syncDockExclusiveZone() {
        if (!isPacosDock || !dockLayer || panel.visibilityMode !== Panel.NormalPanel
            || panel.userConfiguring || dockLayer.exclusionZone <= 0) return
        if (dockLayer.exclusionZone !== dockExclusiveZone) {
            dockLayer.exclusionZone = dockExclusiveZone
            console.info("PacosDockReserve",dockExclusiveZone,"panelHeight",height,"plateTop",dockPlate.y)
        }
    }
    onDockExclusiveZoneChanged: Qt.callLater(syncDockExclusiveZone)
    onDockLayerChanged: Qt.callLater(syncDockExclusiveZone)
    Connections {
        target: root.dockLayer
        function onExclusionZoneChanged() { Qt.callLater(root.syncDockExclusiveZone) }
    }
    Connections {
        target: panel
        function onVisibilityModeChanged() {
            if (panel.visibilityMode === Panel.NormalPanel) root.dockFirstCompact = true
            Qt.callLater(root.syncDockExclusiveZone)
        }
        function onUserConfiguringChanged() { Qt.callLater(root.syncDockExclusiveZone) }
    }

    TaskManager.VirtualDesktopInfo {
        id: virtualDesktopInfo
    }

    TaskManager.ActivityInfo {
        id: activityInfo
    }

    // We need to have a little gap between the raw visibleWindowsModel count
    // and actually determining if a window is touching.
    // This is because certain dialog windows start off with a position of (screenwidth/2, screenheight/2)
    // and they register as "touching" in the split-second before KWin can place them correctly.
    // This avoids the panel flashing if it is auto-hide etc and such a window is shown.
    // Examples of such windows: properties of a file on desktop, or portal "open with" dialog
    property bool touchingWindow: false
    property bool touchingWindowDirect: visibleWindowsModel.count > 0
    readonly property bool touchingWindowOrKeyboard: touchingWindow || (bottomEdge && Keyboards.KWinVirtualKeyboard.visible)
    property bool showingDesktop: KWindowSystem.showingDesktop
    Timer {
        id: touchingWindowDebounceTimer
        interval: 10  // ms, I find that this value is enough while not causing unresponsiveness while dragging windows close
        onTriggered: root.touchingWindow = !KWindowSystem.showingDesktop && root.touchingWindowDirect
    }
    onTouchingWindowDirectChanged: touchingWindowDebounceTimer.start()
    onShowingDesktopChanged: touchingWindowDebounceTimer.start()

    TaskManager.TasksModel {
        id: visibleWindowsModel
        filterByCurrentVirtualDesktop: true
        filterByActivity: true
        filterByScreen: false
        filterByRegion: TaskManager.RegionFilterMode.Intersect
        filterHidden: true
        filterMinimized: true

        screenGeometry: panel.screenGeometry
        activity: activityInfo.currentActivity

        groupMode: TaskManager.TasksModel.GroupDisabled

        Binding on regionGeometry {
            delayed: true
            value: panel.width, panel.height, panel.x, panel.y, panel.dogdeGeometryByDistance(panel.visibilityMode === Panel.DodgeWindows ? -1 : 1) // +1 is for overlap detection, -1 is for snapping to panel
        }
    }

    Connections {
        target: root.containment?.plasmoid ?? null
        function onActivated() {
            if (root.containment.plasmoid.status === PlasmaCore.Types.AcceptingInputStatus) {
                root.containment.plasmoid.status = PlasmaCore.Types.PassiveStatus;
            } else {
                root.containment.plasmoid.status = PlasmaCore.Types.AcceptingInputStatus;
            }
        }
    }

    // Floatingness is a value in [0, 1] that's multiplied to the floating margin; 0: not floating, 1: floating, between 0 and 1: animation between the two states
    readonly property int floatingnessAnimationDuration: Kirigami.Units.longDuration
    property double floatingnessTarget: 0.0 // The animation is handled in panelview.cpp for efficiency
    property double floatingness: 0.0

    // PanelOpacity is a value in [0, 1] that's used as the opacity of the opaque elements over the transparent ones; values between 0 and 1 are used for animations
    property double panelOpacity
    Behavior on panelOpacity {
        NumberAnimation {
            duration: Kirigami.Units.longDuration
            easing.type: Easing.OutCubic
        }
    }

    KSvg.FrameSvgItem {
        id: translucentItem
        visible: root.floatingness === 0 && root.panelOpacity !== 1
        enabledBorders: panel.enabledBorders
        anchors.fill: floatingTranslucentItem
        imagePath: !root.isPacosDock && root.containment?.plasmoid?.backgroundHints === PlasmaCore.Types.NoBackground ? "" : "widgets/panel-background"
    }
    KSvg.FrameSvgItem {
        id: floatingTranslucentItem
        visible: root.floatingness !== 0 && root.panelOpacity !== 1
        x: root.isPacosDock ? Math.round((root.width - root.dockPlate.width) / 2) : root.normalPanelX
        y: root.isPacosDock ? root.dockPlate.y : root.normalPanelY
        width: root.isPacosDock ? root.dockPlate.width : root.normalPanelWidth
        height: root.isPacosDock ? root.dockPlate.height : root.normalPanelHeight

        imagePath: !root.isPacosDock && root.containment?.plasmoid?.backgroundHints === PlasmaCore.Types.NoBackground ? "" : "widgets/panel-background"
    }
    KSvg.FrameSvgItem {
        id: floatingOpaqueItem
        visible: root.floatingness !== 0 && root.panelOpacity !== 0
        opacity: root.panelOpacity
        anchors.fill: floatingTranslucentItem
        imagePath: !root.isPacosDock && root.containment?.plasmoid?.backgroundHints === PlasmaCore.Types.NoBackground ? "" : "solid/widgets/panel-background"
    }
    KSvg.FrameSvgItem {
        id: opaqueItem
        visible: root.panelOpacity !== 0 && root.floatingness === 0
        opacity: root.panelOpacity
        enabledBorders: panel.enabledBorders
        anchors.fill: floatingTranslucentItem
        imagePath: !root.isPacosDock && root.containment?.plasmoid?.backgroundHints === PlasmaCore.Types.NoBackground ? "" : "solid/widgets/panel-background"
    }

    Keys.onEscapePressed: {
        root.parent.focus = false
    }

    property bool isOpaque: panel.opacityMode === Panel.Opaque
    property bool isTransparent: panel.opacityMode === Panel.Translucent
    property bool isAdaptive: panel.opacityMode === Panel.Adaptive
    property bool floating: panel.floating
    property var stateTriggers: [floating, touchingWindowOrKeyboard, isOpaque, isAdaptive, isTransparent, containment, panel.floatingApplets]
    onStateTriggersChanged: {
        let opaqueApplets = false
        let floatingApplets = false
        if ((!floating || touchingWindowOrKeyboard) && (isOpaque || (touchingWindowOrKeyboard && isAdaptive))) {
            panelOpacity = 1
            opaqueApplets = true
            floatingnessTarget = 0
            floatingApplets = (panel.floatingApplets && !floating)
        } else if ((!floating || touchingWindowOrKeyboard) && (isTransparent || (!touchingWindowOrKeyboard && isAdaptive))) {
            panelOpacity = 0
            floatingnessTarget = 0
            floatingApplets = (panel.floatingApplets && !floating)
        } else if ((floating && !touchingWindowOrKeyboard) && (isTransparent || isAdaptive)) {
            panelOpacity = 0
            floatingnessTarget = 1
            floatingApplets = true
        } else if (floating && !touchingWindowOrKeyboard && isOpaque) {
            panelOpacity = 1
            opaqueApplets = true
            floatingnessTarget = 1
            floatingApplets = true
        }

        // Exceptions: panels with not NormalPanel visibilityMode
        // should never de-float, and we should not have transparent
        // panels when on X11 with compositing not active.
        if (panel.visibilityMode != Panel.NormalPanel && floating) {
            floatingnessTarget = 1
            floatingApplets = true
        }

        // Not using panelOpacity to check as it has a NumberAnimation, and it will thus
        // be still read as the initial value here, before the animation starts.
        if (containment) {
            if (opaqueApplets) {
                containment.plasmoid.containmentDisplayHints |= PlasmaCore.Types.ContainmentPrefersOpaqueBackground
            } else {
                containment.plasmoid.containmentDisplayHints &= ~PlasmaCore.Types.ContainmentPrefersOpaqueBackground
            }
            if (floatingApplets) {
                containment.plasmoid.containmentDisplayHints |= PlasmaCore.Types.ContainmentPrefersFloatingApplets
            } else {
                containment.plasmoid.containmentDisplayHints &= ~PlasmaCore.Types.ContainmentPrefersFloatingApplets
            }
        }
    }

    function adjustPrefix() {
        if (!containment) {
            return "";
        }
        var pre;
        switch (containment.plasmoid.location) {
        case PlasmaCore.Types.LeftEdge:
            pre = "west";
            break;
        case PlasmaCore.Types.TopEdge:
            pre = "north";
            break;
        case PlasmaCore.Types.RightEdge:
            pre = "east";
            break;
        case PlasmaCore.Types.BottomEdge:
            pre = "south";
            break;
        default:
            pre = "";
            break;
        }
        translucentItem.prefix = opaqueItem.prefix = floatingTranslucentItem.prefix = floatingOpaqueItem.prefix = [pre, ""];
    }

    onContainmentChanged: {
        if (!containment) {
            return;
        }
        containment.parent = containmentParent;
        containment.visible = true;
        containment.anchors.fill = containmentParent;
        containment.plasmoid.locationChanged.connect(adjustPrefix);
        adjustPrefix();
    }

    Binding {
        target: panel
        property: "length"
        when: root.containment
        value: {
            if (!root.containment) {
                return;
            }
            // KWin's autohide edge follows the native panel window, not its SVG mask.
            if (root.dockCompactEdge) return root.dockIdleWidth
            if (root.verticalPanel) {
                if (root.containment.Layout.fillHeight) {
                    if (panel.lengthMode == Panel.Custom) {
                        return panel.maximumHeight
                    } else {
                        return panel.screenGeometry.height
                    }
                }
                return root.containment.Layout.preferredHeight
            } else {
                if (root.containment.Layout.fillWidth) {
                    if (panel.lengthMode == Panel.Custom) {
                        return panel.maximumWidth
                    } else {
                        return panel.screenGeometry.width
                    }
                }
                return root.containment.Layout.preferredWidth
            }
        }
        restoreMode: Binding.RestoreBinding
    }

    Binding {
        target: panel
        property: "backgroundHints"
        when: root.containment
        value: {
            if (!root.containment) {
                return;
            }

            return root.containment.plasmoid.backgroundHints;
        }
        restoreMode: Binding.RestoreBinding
    }

    KSvg.FrameSvgItem {

        Accessible.name: i18nc("@info:whatsthis Accessible name", "Panel Focus Indicator")

        x: root.verticalPanel || !panel.activeFocusItem
            ? translucentItem.x
            : Math.max(panel.activeFocusItem.Kirigami.ScenePosition.x, panel.activeFocusItem.Kirigami.ScenePosition.x)
        y: root.verticalPanel && panel.activeFocusItem
            ? Math.max(panel.activeFocusItem.Kirigami.ScenePosition.y, panel.activeFocusItem.Kirigami.ScenePosition.y)
            : translucentItem.y

        width: panel.activeFocusItem
            ? (root.verticalPanel ? translucentItem.width : Math.min(panel.activeFocusItem.width, panel.activeFocusItem.width))
            : 0
        height: panel.activeFocusItem
            ? (root.verticalPanel ?  Math.min(panel.activeFocusItem.height, panel.activeFocusItem.height) : translucentItem.height)
            : 0

        visible: panel.active && panel.activeFocusItem

        imagePath: "widgets/tabbar"
        prefix: {
            if (!root.containment) {
                return "";
            }
            var prefix = ""
            switch (root.containment.plasmoid.location) {
                case PlasmaCore.Types.LeftEdge:
                    prefix = "west-active-tab";
                    break;
                case PlasmaCore.Types.TopEdge:
                    prefix = "north-active-tab";
                    break;
                case PlasmaCore.Types.RightEdge:
                    prefix = "east-active-tab";
                    break;
                default:
                    prefix = "south-active-tab";
            }
            if (!hasElementPrefix(prefix)) {
                prefix = "active-tab";
            }
            return prefix;
        }
    }
    Item {
        id: containmentParent
        anchors.centerIn: root.isPacosDock ? undefined : (root.isOpaque ? floatingOpaqueItem : floatingTranslucentItem)
        x: root.isPacosDock ? Math.round(root.normalPanelX + (root.normalPanelWidth-width)/2) : 0
        y: root.isPacosDock ? Math.round(root.normalPanelY + (root.normalPanelHeight-height)/2) : 0
        // Keep the applet's layout centered at its full width inside the compact
        // native window, so revealing it does not shift the icon coordinates.
        width: root.verticalPanel ? panel.thickness :
            (root.isPacosDock ? Math.max(root.width, root.containment.Layout.preferredWidth) : root.width)
            - root.fixedLeftFloatingPadding - root.fixedRightFloatingPadding
        height: root.verticalPanel ? root.height - root.fixedBottomFloatingPadding - root.fixedTopFloatingPadding : panel.thickness
    }
}
