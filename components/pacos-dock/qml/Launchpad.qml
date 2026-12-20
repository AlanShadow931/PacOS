// SPDX-License-Identifier: GPL-3.0-or-later
// The app grid, as a glass panel in the middle of the screen: clicking beside it or
// pressing Escape closes it.
import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.private.kicker as Kicker
import org.kde.layershell as LayerShell
import org.pacos.dockapp

Window {
    id: launcher
    required property Item dock
    color: "transparent"
    visible: false
    title: i18n("PacOS Launchpad")
    // main.cpp owns the local.pacos.Launchpad D-Bus name while this is
    // open, so the App name widget in the top bar keeps the last app.
    objectName: "pacosLaunchpad"

    // Full screen, under the Dock, which rises above it while it is open
    // so apps can be dragged onto it.
    LayerShell.Window.scope: "pacos-launchpad"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
        | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
    width: Screen.width
    height: Screen.height

    function toggle() {
        visible = !visible
    }

    // The surface covers the screen only to catch clicks beside the panel,
    // which close it; nothing but the panel is drawn.
    MouseArea {
        anchors.fill: parent
        onClicked: launcher.visible = false
    }

    // A blurred glass panel in the middle of the free screen area.
    Rectangle {
        id: frame
        // KWin already keeps the surface clear of the panels' reserved
        // strips, so its own middle is the middle of the free area.
        width: Math.min(1100, launcher.width - 80)
        height: Math.min(740, launcher.height - 80)
        x: Math.round((launcher.width - width) / 2)
        y: Math.round((launcher.height - height) / 2)
        // Glass like the Dock's, with the window decoration's corner radius.
        radius: DockConfig.cornerRadius
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.inherit: false
        color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                       Kirigami.Theme.backgroundColor.b, DockConfig.glassOpacity / 100)
        border.width: 1
        border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                              Kirigami.Theme.textColor.b, 0.14)
        readonly property real inset: Math.round(radius / 2)

        WindowBlur {
            anchors.fill: parent
            active: launcher.visible
            radius: frame.radius
        }
        // Clicks inside the panel do not close it.
        MouseArea {
            anchors.fill: parent
        }

        Loader {
            anchors.fill: parent
            anchors.margins: frame.inset
            active: launcher.visible
            focus: true
            sourceComponent: Item {
                id: page
                focus: true
                Keys.onEscapePressed: launcher.visible = false
                property var pageModel: null
                property var allAppsModel: null
                readonly property bool searching: searchField.text.trim().length > 0
                readonly property bool categoriesMode: DockConfig.launcherCategories
                property var categoryStack: []
                property string categoryTitle: ""
                function refreshApplications() {
                    allAppsModel = null
                    for (let i = 0; i < allApps.count; ++i) {
                        const child = allApps.modelForRow(i)
                        if (child && child.description === "KICKER_ALL_MODEL") {
                            allAppsModel = child
                            break
                        }
                    }
                    categoryStack = []
                    categoryTitle = ""
                    pageModel = categoriesMode ? categoriesModel : allAppsModel
                    appGrid.positionViewAtBeginning()
                }
                function launchSearchResult(row) {
                    if (!allAppsModel || row < 0 || row >= searchResults.count) return
                    const sourceIndex = searchResults.mapToSource(searchResults.index(row, 0))
                    if (sourceIndex.valid && allAppsModel.trigger(sourceIndex.row, "", null))
                        launcher.visible = false
                }
                onCategoriesModeChanged: Qt.callLater(refreshApplications)
                function select(row, label) {
                    if (searching) {
                        launchSearchResult(row)
                        return
                    }
                    if (!pageModel) return
                    const child = categoriesMode ? pageModel.modelForRow(row) : null
                    if (child) {
                        categoryStack = categoryStack.concat([{model: pageModel, title: categoryTitle}])
                        pageModel = child
                        categoryTitle = label
                        appGrid.positionViewAtBeginning()
                    } else if (pageModel.trigger(row, "", null)) {
                        launcher.visible = false
                    }
                }
                function back() {
                    if (!categoryStack.length) return
                    const previous = categoryStack[categoryStack.length - 1]
                    categoryStack = categoryStack.slice(0, -1)
                    pageModel = previous.model
                    categoryTitle = previous.title
                    appGrid.positionViewAtBeginning()
                }
                Kicker.RootModel {
                    id: allApps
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
                    onCountChanged: Qt.callLater(page.refreshApplications)
                    onModelReset: Qt.callLater(page.refreshApplications)
                }
                Kicker.AppsModel {
                    id: categoriesModel
                    // Stays empty without an applet interface; any object will do.
                    appletInterface: page
                    autoPopulate: true
                    flat: true
                    sorted: true
                    showSeparators: false
                    onModelReset: if (page.categoriesMode) Qt.callLater(page.refreshApplications)
                }
                KItemModels.KSortFilterProxyModel {
                    id: searchResults
                    sourceModel: page.allAppsModel
                    filterRoleName: "display"
                    filterCaseSensitivity: Qt.CaseInsensitive
                    filterString: searchField.text.trim()
                }
                Component.onCompleted: {
                    Qt.callLater(refreshApplications)
                    Qt.callLater(function() { searchField.forceActiveFocus() })
                }
                Item {
                    id: header
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    height: 44
                    Controls.ToolButton {
                        visible: page.categoryStack.length > 0 && !page.searching
                        icon.name: "go-previous"
                        text: page.categoryTitle
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        onClicked: page.back()
                    }
                    Controls.TextField {
                        id: searchField
                        width: Math.min(340, Math.max(140, parent.width - 2 * (categorySwitch.implicitWidth + 24)))
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        placeholderText: i18n("Search Apps")
                        selectByMouse: true
                        onTextChanged: appGrid.positionViewAtBeginning()
                        onAccepted: if (page.searching) page.launchSearchResult(0)
                        Keys.onEscapePressed: launcher.visible = false
                    }
                    Controls.Switch {
                        id: categorySwitch
                        text: i18n("Show Categories")
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: page.categoriesMode
                        onToggled: {
                            if (DockConfig.launcherCategories === checked && page.categoryStack.length > 0)
                                page.refreshApplications()
                            DockConfig.launcherCategories = checked
                        }
                    }
                }
                GridView {
                    id: appGrid
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: header.bottom
                    anchors.bottom: parent.bottom
                    anchors.margins: 8
                    anchors.bottomMargin: 18
                    cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 110)))
                    cellHeight: 106
                    clip: true
                    model: page.searching ? searchResults : page.pageModel
                    delegate: Item {
                        id: entry
                        required property int index
                        required property var model
                        width: appGrid.cellWidth
                        height: appGrid.cellHeight
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 3
                            radius: 8
                            color: area.containsMouse ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.18) : "transparent"
                        }
                        Kirigami.Icon {
                            id: entryIcon
                            source: entry.model.decoration
                            width: 56; height: 56
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            anchors.topMargin: 9
                        }
                        Controls.Label {
                            anchors.top: entryIcon.bottom
                            anchors.topMargin: 8
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 4
                            anchors.rightMargin: 4
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: entry.model.display || ""
                        }
                        readonly property string launcherUrl: model.hasChildren || model.isParent ? ""
                            : launcher.dock.appLauncherUrl(model.favoriteId || model.url)
                        Controls.Menu {
                            id: pinMenu
                            Controls.MenuItem {
                                text: launcher.dock.pinnedLauncher(entry.launcherUrl) ? i18n("Remove from Dock") : i18n("Add to Dock")
                                onTriggered: launcher.dock.togglePin(entry.launcherUrl)
                            }
                        }
                        // Dragging an app out of the grid carries its launcher
                        // URL; the Dock pins it where it is dropped.
                        property url dragImage
                        Item {
                            id: dragProxy
                            width: 56
                            height: 56
                            Drag.active: area.drag.active && entry.launcherUrl !== ""
                            Drag.dragType: Drag.Automatic
                            Drag.supportedActions: Qt.CopyAction
                            Drag.mimeData: ({"text/uri-list": entry.launcherUrl})
                            Drag.imageSource: entry.dragImage
                            Drag.hotSpot.x: 28
                            Drag.hotSpot.y: 28
                        }
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            drag.target: entry.launcherUrl ? dragProxy : null
                            onPressed: mouse => {
                                if (entry.launcherUrl && mouse.button === Qt.LeftButton)
                                    entryIcon.grabToImage(result => entry.dragImage = result.url, Qt.size(56, 56))
                            }
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    if (entry.launcherUrl) pinMenu.popup(mouse.x, mouse.y)
                                } else {
                                    page.select(entry.index, entry.model.display || "")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
