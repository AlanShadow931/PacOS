/*
    SPDX-FileCopyrightText: 2014-2015 Eike Hein <hein@kde.org>
    SPDX-FileCopyrightText: 2026 Asomya

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// PacOS System Menu: the macOS Apple menu, drawn with the cascading menus of
// Plasma's Application Menu (Kicker, Plasma 6.3).

import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.ksvg as KSvg
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: kicker

    anchors.fill: parent

    signal reset

    switchWidth: !fullRepresentationItem ? 0 : fullRepresentationItem.Layout.minimumWidth
    switchHeight: !fullRepresentationItem ? 0 : fullRepresentationItem.Layout.minimumHeight

    compactRepresentation: CompactRepresentation {}
    fullRepresentation: MenuRepresentation {}

    readonly property Component itemListDialogComponent: Component {
        ItemListDialog {}
    }

    Plasmoid.icon: Plasmoid.configuration.useCustomButtonImage ? Plasmoid.configuration.customButtonImage : Plasmoid.configuration.icon

    function updateSvgMetrics() {
        lineSvg.horLineHeight = lineSvg.elementSize("horizontal-line").height;
        lineSvg.vertLineWidth = lineSvg.elementSize("vertical-line").width;
    }

    // The menu, in the order of the macOS Apple menu. The list view reads it
    // like a Kicker model: display/decoration roles plus trigger(),
    // modelForRow() and sorted.
    ListModel {
        id: menuModel

        readonly property bool sorted: false
        property int separatorCount: 0

        function entry(row) {
            return row >= 0 && row < count ? get(row) : null;
        }
        function trigger(row, actionId, argument) {
            const item = entry(row);
            if (!item || item.disabled) {
                return false;
            }
            if (item.kind === "app") {
                kicker.launchApplication(item.target);
            } else if (item.kind === "session") {
                kicker.runSessionAction(item.target);
            } else if (item.kind === "forceQuit") {
                Qt.callLater(kicker.forceQuit);
            }
            return true;
        }
        function modelForRow(row) {
            const item = entry(row);
            return item && item.kind === "recent" ? recentItems : null;
        }

        function rebuild() {
            const items = [
                { text: i18nd("pacos", "About This Computer"), icon: "help-about", kind: "app", target: "org.kde.kinfocenter.desktop" },
                null,
                { text: i18nd("pacos", "System Settings…"), icon: "preferences-system", kind: "app", target: "systemsettings.desktop" },
                { text: i18nd("pacos", "Software Center…"), icon: "plasmadiscover", kind: "app", target: "org.kde.discover.desktop" },
                null,
                { text: i18nd("pacos", "Recent Items"), icon: "document-open-recent", kind: "recent", target: "" },
                null,
                { text: i18nd("pacos", "Force Quit…"), icon: "process-stop", kind: "forceQuit", target: "" },
                null,
                { text: i18nd("pacos", "Sleep"), icon: "system-suspend", kind: "session", target: "suspend" },
                { text: i18nd("pacos", "Restart…"), icon: "system-reboot", kind: "session", target: "reboot" },
                { text: i18nd("pacos", "Shut Down…"), icon: "system-shutdown", kind: "session", target: "shutdown" },
                null,
                { text: i18nd("pacos", "Lock Screen"), icon: "system-lock-screen", kind: "session", target: "lock-screen" },
                { text: i18nd("pacos", "Log Out…"), icon: "system-log-out", kind: "session", target: "logout" },
            ];
            clear();
            separatorCount = 0;
            for (const item of items) {
                if (item === null) {
                    append({ display: "", decoration: "", kind: "", target: "", isSeparator: true, isParent: false, hasChildren: false, disabled: false });
                    ++separatorCount;
                    continue;
                }
                let available = true;
                if (item.kind === "app") {
                    available = kicker.applicationRow(item.target) >= 0;
                } else if (item.kind === "session") {
                    available = kicker.sessionRow(item.target) >= 0;
                } else if (item.kind === "recent") {
                    available = recentItems.count > 0;
                }
                append({ display: item.text, decoration: item.icon, kind: item.kind, target: item.target,
                         isSeparator: false, isParent: item.kind === "recent",
                         hasChildren: item.kind === "recent" && available, disabled: !available });
            }
        }
        Component.onCompleted: rebuild()
    }

    Kicker.RecentUsageModel {
        id: recentItems
        shownItems: Kicker.RecentUsageModel.AppsAndDocs
        ordering: Kicker.RecentUsageModel.Recent
        onCountChanged: Qt.callLater(menuModel.rebuild)
    }

    Kicker.SystemModel {
        id: sessionActions
    }
    Instantiator {
        id: sessionReader
        model: sessionActions
        onCountChanged: Qt.callLater(menuModel.rebuild)
        delegate: QtObject {
            required property var model
            readonly property string actionId: String(model.favoriteId || "")
        }
    }
    function sessionRow(id) {
        for (let row = 0; row < sessionReader.count; ++row) {
            const entry = sessionReader.objectAt(row);
            if (entry && entry.actionId === id) {
                return row;
            }
        }
        return -1;
    }
    function runSessionAction(id) {
        const row = sessionRow(id);
        if (row >= 0) {
            sessionActions.trigger(row, "", null);
        }
    }

    // Finds and launches applications by desktop file.
    property var applicationsModel: null
    function refreshApplications() {
        applicationsModel = null;
        for (let row = 0; row < applications.count; ++row) {
            const child = applications.modelForRow(row);
            if (child && child.description === "KICKER_ALL_MODEL") {
                applicationsModel = child;
                break;
            }
        }
    }
    function desktopId(value) {
        const url = String(value || "");
        return url.substring(Math.max(url.lastIndexOf("/"), url.lastIndexOf(":")) + 1);
    }
    function applicationRow(id) {
        for (let row = 0; row < applicationReader.count; ++row) {
            const entry = applicationReader.objectAt(row);
            if (entry && entry.desktopId === id) {
                return row;
            }
        }
        return -1;
    }
    function launchApplication(id) {
        const row = applicationRow(id);
        if (row >= 0 && applicationsModel) {
            applicationsModel.trigger(row, "", null);
        }
    }
    Kicker.RootModel {
        id: applications
        autoPopulate: true
        flat: true
        sorted: true
        showSeparators: false
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        appletInterface: kicker
        onCountChanged: Qt.callLater(kicker.refreshApplications)
        onModelReset: Qt.callLater(kicker.refreshApplications)
    }
    Instantiator {
        id: applicationReader
        model: kicker.applicationsModel
        onCountChanged: Qt.callLater(menuModel.rebuild)
        delegate: QtObject {
            required property var model
            readonly property string desktopId: kicker.desktopId(model.favoriteId || model.url)
        }
    }

    function forceQuit() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/KWin",
            iface: "org.kde.KWin",
            member: "killWindow"
        });
    }

    Kicker.DragHelper {
        id: dragHelper

        dragIconSize: Kirigami.Units.iconSizes.medium
    }

    Kicker.WindowSystem {
        id: windowSystem
    }

    KSvg.FrameSvgItem {
        id: highlightItemSvg

        visible: false

        imagePath: "widgets/viewitem"
        prefix: "hover"
    }

    KSvg.FrameSvgItem {
        id: listItemSvg

        visible: false

        imagePath: "widgets/listitem"
        prefix: "normal"
    }

    KSvg.Svg {
        id: lineSvg
        imagePath: "widgets/line"
        // PlasmaCore.Theme is gone in newer Plasma; the SVG itself reports
        // theme changes.
        onRepaintNeeded: kicker.updateSvgMetrics()

        property int horLineHeight
        property int vertLineWidth
    }

    Timer {
        id: justOpenedTimer

        repeat: false
        interval: 600
    }

    Connections {
        target: kicker

        function onExpandedChanged(expanded) {
            if (expanded) {
                windowSystem.monitorWindowVisibility(Plasmoid.fullRepresentationItem);
                justOpenedTimer.start();
            } else {
                kicker.reset();
            }
        }
    }

    function enableHideOnWindowDeactivate() {
        kicker.hideOnWindowDeactivate = true;
    }

    Component.onCompleted: {
        if (Plasmoid.hasOwnProperty("activationTogglesExpanded")) {
            Plasmoid.activationTogglesExpanded = true;
        }

        windowSystem.focusIn.connect(enableHideOnWindowDeactivate);
        kicker.hideOnWindowDeactivate = true;

        updateSvgMetrics();
        Qt.callLater(refreshApplications);
    }
}
