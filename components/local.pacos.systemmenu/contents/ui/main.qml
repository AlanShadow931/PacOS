// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.extras as Extras
import org.kde.plasma.private.kicker as Kicker
import org.kde.plasma.workspace.dbus as DBus

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Layout.minimumWidth: 34
    Layout.preferredWidth: 38
    Layout.maximumWidth: 42
    Layout.fillHeight: true

    property var applicationsModel: null
    function refreshApplications() {
        applicationsModel = null
        for (let row = 0; row < applications.count; ++row) {
            const child = applications.modelForRow(row)
            if (child && child.description === "KICKER_ALL_MODEL") {
                applicationsModel = child
                break
            }
        }
    }
    function desktopId(value) {
        const url = String(value || "")
        return url.substring(Math.max(url.lastIndexOf("/"), url.lastIndexOf(":")) + 1)
    }
    function applicationRow(id) {
        for (let row = 0; row < applicationReader.count; ++row) {
            const entry = applicationReader.objectAt(row)
            if (entry && entry.desktopId === id) return row
        }
        return -1
    }
    function launchApplication(id) {
        const row = applicationRow(id)
        if (row >= 0 && applicationsModel) applicationsModel.trigger(row, "", null)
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
        showRecentFolders: false
        showPowerSession: false
        showFavoritesPlaceholder: false
        appletInterface: root
        onCountChanged: Qt.callLater(root.refreshApplications)
        onModelReset: Qt.callLater(root.refreshApplications)
    }
    Instantiator {
        id: applicationReader
        model: root.applicationsModel
        delegate: QtObject {
            required property var model
            readonly property string desktopId: root.desktopId(model.favoriteId || model.url)
        }
    }
    Kicker.SystemModel { id: sessionActions }
    Kicker.RecentUsageModel {
        id: recentItems
        shownItems: Kicker.RecentUsageModel.AppsAndDocs
        ordering: Kicker.RecentUsageModel.Recent
    }
    function forceQuit() {
        DBus.SessionBus.asyncCall({
            service: "org.kde.KWin",
            path: "/KWin",
            iface: "org.kde.KWin",
            member: "killWindow"
        })
    }
    Component.onCompleted: Qt.callLater(refreshApplications)

    fullRepresentation: Item {
        id: button
        Layout.fillHeight: true
        Layout.preferredWidth: 38
        activeFocusOnTab: true
        function toggleMenu() {
            if (systemMenu.status === Extras.Menu.Open) systemMenu.close()
            else systemMenu.openRelative()
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            source: "start-here-kde-symbolic"
            width: Math.min(22, button.height)
            height: width
            color: Kirigami.Theme.textColor
        }
        MouseArea {
            id: pointer
            anchors.fill: parent
            onClicked: button.toggleMenu()
        }
        Keys.onReturnPressed: toggleMenu()
        Keys.onSpacePressed: toggleMenu()
        Accessible.role: Accessible.Button
        Accessible.name: i18nd("pacos", "PacOS System Menu")
        Accessible.onPressAction: toggleMenu()
        Extras.Menu {
            id: systemMenu
            visualParent: button
            placement: Extras.Menu.BottomPosedLeftAlignedPopup
            minimumWidth: 220
            Extras.MenuItem {
                text: i18nd("pacos", "About This Computer")
                icon: "computer-symbolic"
                enabled: root.applicationRow("org.kde.kinfocenter.desktop") >= 0
                onClicked: root.launchApplication("org.kde.kinfocenter.desktop")
            }
            Extras.MenuItem { separator: true }
            Extras.MenuItem {
                text: i18nd("pacos", "System Settings…")
                icon: "preferences-system"
                enabled: root.applicationRow("systemsettings.desktop") >= 0
                onClicked: root.launchApplication("systemsettings.desktop")
            }
            Extras.MenuItem {
                text: i18nd("pacos", "Software Center…")
                icon: "system-software-install"
                enabled: root.applicationRow("org.kde.discover.desktop") >= 0
                onClicked: root.launchApplication("org.kde.discover.desktop")
            }
            Extras.MenuItem {
                text: i18nd("pacos", "System Monitor…")
                icon: "utilities-system-monitor"
                enabled: root.applicationRow("org.kde.plasma-systemmonitor.desktop") >= 0
                onClicked: root.launchApplication("org.kde.plasma-systemmonitor.desktop")
            }
            Extras.MenuItem { separator: true }
            Extras.MenuItem {
                text: i18nd("pacos", "Recent Items…")
                icon: "document-open-recent"
                onClicked: Qt.callLater(function() { recentMenu.openRelative() })
            }
            Extras.MenuItem {
                text: i18nd("pacos", "Force Quit App…")
                icon: "process-stop"
                onClicked: Qt.callLater(root.forceQuit)
            }
            Extras.MenuItem { separator: true }
        }
        Extras.Menu {
            id: recentMenu
            visualParent: button
            placement: Extras.Menu.BottomPosedLeftAlignedPopup
            minimumWidth: 250
            Extras.MenuItem {
                text: i18nd("pacos", "Back to System Menu")
                icon: "go-previous"
                onClicked: Qt.callLater(function() { systemMenu.openRelative() })
            }
            Extras.MenuItem { separator: true }
            Extras.MenuItem {
                text: i18nd("pacos", "No Recent Items")
                enabled: false
                visible: recentItems.count === 0
            }
        }
        Instantiator {
            model: recentItems
            delegate: Extras.MenuItem {
                required property int index
                required property var model
                text: model.display || ""
                icon: model.decoration
                visible: index < 12
                onClicked: recentItems.trigger(index, "", null)
            }
            onObjectAdded: (index, object) => recentMenu.addMenuItem(object)
            onObjectRemoved: (index, object) => recentMenu.removeMenuItem(object)
        }
        Instantiator {
            model: sessionActions
            delegate: Extras.MenuItem {
                required property int index
                required property var model
                text: model.display || ""
                icon: model.decoration
                visible: !/hibernate|hibernation|休眠|冬眠/i.test(String(model.favoriteId || "") + " " + text)
                enabled: model.disabled !== true
                onClicked: sessionActions.trigger(index, "", null)
            }
            onObjectAdded: (index, object) => systemMenu.addMenuItem(object)
            onObjectRemoved: (index, object) => systemMenu.removeMenuItem(object)
        }
    }
}
