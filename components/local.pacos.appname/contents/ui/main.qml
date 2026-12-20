// SPDX-License-Identifier: GPL-3.0-or-later
// The bold name of the active app before Plasma's global menu, as in the
// macOS menu bar, with the app menu: hide, hide others, show all and quit.
// On the desktop it names the file manager, like Finder.
import QtCore
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.ksvg as KSvg
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.dbus as DBus
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    // Fill the panel height with no margins, as the global menu does, so
    // both highlights are the same size.
    Plasmoid.constraintHints: Plasmoid.CanFillArea

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        filterByScreen: false
        filterByVirtualDesktop: false
        filterByActivity: true
        filterHidden: false
    }

    // The app of the active window; empty on the desktop.
    readonly property var activeIndex: tasks.activeTask
    property string appId: ""
    property string appName: ""
    // While a popup of this panel is open (system menu, tray, calendar)
    // the popup holds the focus and no task is active: keep the last app
    // instead of naming the file manager. The panel's containment item
    // gives each widget's item, whose expanded property says whether its
    // popup is open.
    readonly property var containmentItem: {
        for (let item = root.parent; item; item = item.parent) {
            if (typeof item.itemFor === "function") {
                return item;
            }
        }
        return null;
    }
    Instantiator {
        id: panelPopups
        model: root.containmentItem && Plasmoid.containment ? Plasmoid.containment.applets : []
        delegate: QtObject {
            readonly property var item: root.containmentItem.itemFor(modelData)
            // A widget shown in full on the panel (global menu, pager) is
            // always expanded; only one shown as an icon opens a popup. The
            // system tray is shown in full and keeps the state of its own
            // popup in systemTrayState; in Plasma 6.3 the panel's item
            // is a wrapper that holds the tray in internalSystray.
            readonly property bool open: {
                if (item === null || item === root) {
                    return false;
                }
                const tray = item.systemTrayState ? item : item.internalSystray;
                if (tray) {
                    return tray.systemTrayState ? tray.systemTrayState.expanded === true
                                                : tray.expanded === true;
                }
                return item.expanded === true && item.compactRepresentationItem !== null
                    && item.compactRepresentationItem.visible;
            }
            onOpenChanged: root.updatePanelPopupOpen()
        }
        onObjectRemoved: root.updatePanelPopupOpen()
    }
    // The PacOS Dock's launchpad is a separate program: it owns this D-Bus
    // name while it is open.
    DBus.DBusServiceWatcher {
        id: launchpadWatcher
        busType: DBus.BusType.Session
        watchedService: "local.pacos.Launchpad"
        onRegisteredChanged: root.updatePanelPopupOpen()
    }
    property bool panelPopupOpen: false
    function updatePanelPopupOpen() {
        let open = launchpadWatcher.registered;
        for (let i = 0; i < panelPopups.count; ++i) {
            const entry = panelPopups.objectAt(i);
            if (entry && entry.open) {
                open = true;
            }
        }
        if (open !== panelPopupOpen) {
            panelPopupOpen = open;
            refresh();
        }
    }
    // The popup can take the focus before the panel reports it open, so
    // wait a moment before deciding that the desktop has the focus.
    Timer {
        id: desktopDelay
        interval: 250
        onTriggered: {
            if (!root.panelPopupOpen && !root.hasActiveWindow()) {
                root.appId = "";
                root.appName = "";
            }
        }
    }
    function hasActiveWindow() {
        const index = tasks.activeTask;
        return index && index.valid && tasks.data(index, TaskManager.AbstractTasksModel.IsWindow);
    }
    function refresh() {
        if (panelPopupOpen) {
            return;
        }
        const index = tasks.activeTask;
        if (!hasActiveWindow()) {
            desktopDelay.restart();
            return;
        }
        desktopDelay.stop();
        appId = String(tasks.data(index, TaskManager.AbstractTasksModel.AppId) || "");
        appName = String(tasks.data(index, TaskManager.AbstractTasksModel.AppName)
            || tasks.data(index, TaskManager.AbstractTasksModel.GenericName)
            || appId);
    }
    onActiveIndexChanged: refresh()
    Connections {
        target: tasks
        function onActiveTaskChanged() { root.refresh() }
        function onDataChanged() { root.refresh() }
        function onCountChanged() { root.refresh() }
    }
    Component.onCompleted: refresh()

    readonly property bool onDesktop: appId === ""
    readonly property string title: onDesktop ? i18nd("pacos", "File Manager") : appName

    // The app the menu acts on, fixed when it opens: opening the menu can
    // change the active window.
    property string menuAppId: ""
    property string menuAppName: ""

    function windowRows(match) {
        const rows = [];
        for (let row = 0; row < tasks.count; ++row) {
            const index = tasks.makeModelIndex(row);
            if (tasks.data(index, TaskManager.AbstractTasksModel.IsWindow) && match(index)) {
                rows.push(index);
            }
        }
        return rows;
    }
    function ofApp(id) {
        return index => String(tasks.data(index, TaskManager.AbstractTasksModel.AppId) || "") === id;
    }
    function setMinimized(indexes, minimized) {
        for (const index of indexes) {
            if (tasks.data(index, TaskManager.AbstractTasksModel.IsMinimized) !== minimized
                && tasks.data(index, TaskManager.AbstractTasksModel.IsMinimizable)) {
                tasks.requestToggleMinimized(index);
            }
        }
    }
    function hideApp() {
        setMinimized(windowRows(ofApp(menuAppId)), true);
    }
    function hideOthers() {
        const mine = ofApp(menuAppId);
        setMinimized(windowRows(index => !mine(index)), true);
    }
    function showAll() {
        setMinimized(windowRows(() => true), false);
    }
    function quitApp() {
        for (const index of windowRows(ofApp(menuAppId))) {
            if (tasks.data(index, TaskManager.AbstractTasksModel.IsClosable)) {
                tasks.requestClose(index);
            }
        }
    }

    // Drawn like the buttons of Plasma's global menu (its MenuDelegate), so
    // the name and the menus beside it highlight the same way.
    fullRepresentation: QQC2.AbstractButton {
        id: button

        Layout.fillHeight: true
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth

        readonly property bool menuOpen: menu.status === PlasmaExtras.Menu.Open
        // "pressed", "hover" or "normal": the menubaritem SVG's states.
        // As the global menu: pressed while its menu is open, hover only
        // while no menu is open.
        readonly property string state_: menuOpen ? "pressed" : (hovered ? "hover" : "normal")

        hoverEnabled: true
        text: root.title

        topPadding: rest.margins.top
        leftPadding: rest.margins.left
        rightPadding: rest.margins.right
        bottomPadding: rest.margins.bottom

        background: KSvg.FrameSvgItem {
            id: rest
            imagePath: "widgets/menubaritem"
            prefix: button.state_
        }

        contentItem: PlasmaComponents3.Label {
            text: button.text
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            font.bold: true
            color: button.state_ === "normal" ? Kirigami.Theme.textColor : Kirigami.Theme.highlightedTextColor
        }

        // Opens on press, like QMenu and the global menu.
        onPressed: {
            if (menuOpen) {
                menu.close();
                return;
            }
            root.menuAppId = root.appId;
            root.menuAppName = root.appName;
            menu.openRelative();
        }

        PlasmaExtras.Menu {
            id: menu
            visualParent: button
            placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup

            PlasmaExtras.MenuItem {
                visible: root.menuAppId === ""
                text: i18nd("pacos", "New File Manager Window")
                icon: "system-file-manager"
                onClicked: Qt.openUrlExternally(StandardPaths.writableLocation(StandardPaths.HomeLocation))
            }
            PlasmaExtras.MenuItem {
                visible: root.menuAppId === ""
                separator: true
            }
            PlasmaExtras.MenuItem {
                visible: root.menuAppId !== ""
                text: i18nd("pacos", "Hide %1", root.menuAppName)
                onClicked: root.hideApp()
            }
            PlasmaExtras.MenuItem {
                text: i18nd("pacos", "Hide Others")
                onClicked: root.hideOthers()
            }
            PlasmaExtras.MenuItem {
                text: i18nd("pacos", "Show All")
                onClicked: root.showAll()
            }
            PlasmaExtras.MenuItem {
                visible: root.menuAppId !== ""
                separator: true
            }
            PlasmaExtras.MenuItem {
                visible: root.menuAppId !== ""
                text: i18nd("pacos", "Quit %1", root.menuAppName)
                onClicked: root.quitApp()
            }
        }
    }
}
