// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.extras as Extras
import org.kde.taskmanager as TM
import org.kde.plasma.private.kicker as Kicker

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.constraintHints: Plasmoid.CanFillArea
    readonly property real dockPreferredWidth: fullRepresentationItem?.reservedWidth || ((Plasmoid.configuration.launchers.length + 5) * 55 + 140)
    Layout.minimumWidth: dockPreferredWidth
    Layout.preferredWidth: dockPreferredWidth
    Layout.maximumWidth: dockPreferredWidth
    implicitWidth: dockPreferredWidth

    fullRepresentation: Item {
        id: dock
        readonly property int recentLimit: 3
        readonly property int count: tasks.count + recentApps.length + 2
        readonly property real gap: 7
        readonly property real separatorGap: 10
        readonly property real padding: 5
        readonly property real baseSize: Math.max(32, Math.min(64, Plasmoid.configuration.iconSize))
        readonly property real peakSize: Math.max(baseSize, Math.min(96, Plasmoid.configuration.magnificationSize))
        readonly property real slot: baseSize + gap
        readonly property real baseWidth: count * slot - gap + separatorGap * (recentApps.length ? 3 : 2)
        readonly property real range: 2.2
        readonly property real extraWidth: (peakSize - baseSize) * 3.3
        readonly property real reservedWidth: (tasks.count + 2 + recentLimit) * slot - gap + 3 * separatorGap + extraWidth + 2 * padding
        readonly property real dockHeight: Math.ceil(peakSize + padding * 2 + 14)
        readonly property int idlePlateWidth: Math.ceil(Math.min(reservedWidth, baseWidth + 24))
        readonly property bool needsHoverSpace: hover.hovered || hoveredTile !== null || contextMenu !== null || amount > 0 || dragging || settling
        Layout.minimumWidth: reservedWidth
        Layout.preferredWidth: reservedWidth
        Layout.maximumWidth: reservedWidth
        Layout.fillHeight: true

        // Measure against the screen-centered panel rather than the moving
        // applet's local origin. The native panel changes width on edge reveal.
        property real pointerOffset: 0
        readonly property real cursor: pointerOffset + baseWidth / 2
        property bool hoverReady: false
        property real lastSceneX: NaN
        property real lastSampleWidth: 0
        Timer {
            id: revealPointerDelay
            interval: 85
            onTriggered: if (hover.hovered) dock.hoverReady = true
        }
        property Item dragTile: null
        readonly property bool dragging: dragTile !== null
        property int dragFrom: -1
        property int dragTarget: -1
        property real dragCenter: 0
        property real dragGrabOffset: 0
        property bool settling: false
        Timer {
            id: settleDelay
            interval: 165
            onTriggered: dock.settling = false
        }
        function beginDrag(tile, pointerX) {
            if (dragging || !tile.canReorder) return
            settleDelay.stop()
            settling = false
            dragFrom = tile.slotIndex
            dragTarget = dragFrom
            dragGrabOffset = Math.max(-baseSize / 2, Math.min(baseSize / 2,
                pointerX - (tile.x + tile.width / 2)))
            dragCenter = pointerX - dragGrabOffset
            dragTile = tile
            updateDrag(pointerX)
        }
        function updateDrag(pointerX) {
            if (!dragging) return
            const firstCenter = (width - baseWidth) / 2 + slot + separatorGap + baseSize / 2
            const lastCenter = firstCenter + (tasks.count - 1) * slot
            dragCenter = Math.max(firstCenter, Math.min(lastCenter, pointerX - dragGrabOffset))
            dragTarget = 1 + Math.round((dragCenter - firstCenter) / slot)
        }
        function positionedSlot(slotIndex) {
            if (!dragging || slotIndex === dragFrom) return slotIndex
            if (dragFrom < dragTarget && slotIndex > dragFrom && slotIndex <= dragTarget) return slotIndex - 1
            if (dragTarget < dragFrom && slotIndex >= dragTarget && slotIndex < dragFrom) return slotIndex + 1
            return slotIndex
        }
        function finishDrag(tile, commit) {
            if (dragTile !== tile) return
            const target = dragTarget - 1
            settling = true
            if (commit && dragFrom !== dragTarget) tile.reorder(target)
            dragTile = null
            settleDelay.restart()
        }
        property Item hoveredTile: null
        property var contextMenu: null
        // The panel is wider and taller than the glass plate (headroom for magnified icons),
        // so only the plate itself, with a small margin, starts the magnification. Raised
        // icons are covered by hoveredTile once the pointer is on them.
        readonly property real hitMargin: 4
        readonly property bool pointerOverPlate: hover.hovered
            && hover.point.position.x >= plate.x - hitMargin
            && hover.point.position.x <= plate.x + plate.width + hitMargin
            && hover.point.position.y >= plate.y - hitMargin
        property real amount: !dragging && !settling && (contextMenu !== null || hoveredTile !== null
            || (hoverReady && pointerOverPlate)) ? 1 : 0
        Behavior on amount { NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }
        function updateCursor(point) {
            if (contextMenu !== null) return
            if (panelHost) pointerOffset = mapToItem(panelHost, point.x, point.y).x - panelHost.width / 2
            else pointerOffset = point.x - width / 2
        }
        function sampleHover() {
            if (!hover.hovered || contextMenu !== null) return
            if (!panelHost) {
                updateCursor(hover.point.position)
                return
            }
            const sceneX = panelHost.mapFromItem(null, hover.point.scenePosition.x, hover.point.scenePosition.y).x
            const panelWidth = panelHost.width
            // A geometry change can emit pointChanged with the previous
            // scene coordinate. Keep the last screen-relative cursor until
            // a fresh event has arrived in the resized window.
            if (panelWidth !== lastSampleWidth && sceneX === lastSceneX) return
            lastSceneX = sceneX
            lastSampleWidth = panelWidth
            pointerOffset = sceneX - panelWidth / 2
        }
        function trackTilePointer(tile, x, y) {
            if (contextMenu !== null || hover.hovered) return
            hoveredTile = tile
            updateCursor(tile.mapToItem(dock, x, y))
        }
        function clearTilePointer(tile) {
            if (hoveredTile === tile) hoveredTile = null
        }
        function openContextMenu(menu, tile, x, y) {
            // A native popup takes the pointer grab. Preserve the current
            // magnification and window width until the popup closes.
            updateCursor(tile.mapToItem(dock, x, y))
            contextMenu = menu
            hoveredTile = null
            menu.visualParent = tile
            menu.open(x, y)
            Qt.callLater(function() {
                if (contextMenu === menu && menu.status === Extras.Menu.Closed) closeContextMenu(menu)
            })
        }
        function closeContextMenu(menu) {
            if (contextMenu !== menu) return
            contextMenu = null
            if (hover.hovered) sampleHover()
        }
        HoverHandler {
            id: hover
            blocking: false
            onHoveredChanged: {
                dock.hoveredTile = null
                if (hovered) {
                    dock.lastSceneX = NaN
                    dock.lastSampleWidth = 0
                    dock.sampleHover()
                    if (dock.panelHost?.dockCompactEdge) {
                        dock.hoverReady = false
                        revealPointerDelay.restart()
                    } else {
                        dock.hoverReady = true
                    }
                } else {
                    revealPointerDelay.stop()
                    dock.hoverReady = false
                }
            }
            onPointChanged: if (hovered) dock.sampleHover()
        }
        Connections {
            target: dock.panelHost
            function onWidthChanged() {
                if (revealPointerDelay.running) revealPointerDelay.restart()
            }
        }

        // A compact polynomial is continuous at the edge. Positions are computed
        // from the unscaled slots, so the moving icons cannot shift the pointer reference.
        function separatorBefore(i) {
            return i === 1 || i === tasks.count + 1 || i === count - 1
        }
        readonly property var metrics: {
            let positions = [], sizes = [], separators = [], total = 0, baseline = 0
            for (let i = 0; i < count; ++i) {
                if (separatorBefore(i)) {
                    separators.push(total-gap/2 + separatorGap/2)
                    total += separatorGap
                    baseline += separatorGap
                }
                const d = Math.min(1, Math.abs(cursor - (baseline + baseSize / 2)) / (range * slot))
                const f = (1 - d*d) * (1 - d*d)
                const size = baseSize + (peakSize - baseSize) * f * amount
                positions.push(total)
                sizes.push(size)
                total += size + gap
                baseline += slot
            }
            return {positions:positions, sizes:sizes, separators:separators, width:total-gap}
        }

        TM.VirtualDesktopInfo { id: desktops }
        TM.ActivityInfo { id: activities }
        TM.TasksModel {
            id: tasks
            groupMode: TM.TasksModel.GroupApplications
            sortMode: TM.TasksModel.SortManual
            separateLaunchers: false
            launchInPlace: true
            filterByVirtualDesktop: false
            filterByScreen: false
            filterByActivity: true
            activity: activities.currentActivity
            virtualDesktop: desktops.currentDesktop
            launcherList: Plasmoid.configuration.launchers
            onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
        }
        // Recents come from KDE's activity history and are filtered against the live task model.
        property var recentApps: []
        function keyFor(value) {
            let key = String(value || "").split("?")[0].replace(/^(applications:|file:\/\/)/,"")
            key = key.substring(key.lastIndexOf("/")+1)
            return key.replace(/\.desktop$/,"").toLowerCase()
        }
        function appLauncherUrl(value) {
            const url = String(value || "")
            if (url && !url.includes(":") && url.endsWith(".desktop"))
                return "applications:" + url
            return url
        }
        function pinnedLauncher(value) {
            const url = appLauncherUrl(value)
            if (!url) return ""
            const position = tasks.launcherPosition(url)
            if (position >= 0) return tasks.launcherList[position] || url
            const key = keyFor(url)
            return tasks.launcherList.find(launcher => keyFor(launcher) === key) || ""
        }
        function togglePin(value) {
            const url = appLauncherUrl(value)
            if (!url) return
            const existing = pinnedLauncher(url)
            if (existing) tasks.requestRemoveLauncher(existing)
            else tasks.requestAddLauncher(url)
        }
        function rebuildRecent() {
            if (amount > 0.02 || dragging || settling) { recentDelay.restart(); return }
            const blocked = new Set()
            for (const url of tasks.launcherList) blocked.add(keyFor(url))
            for (let i=0;i<taskReader.count;i++) {
                const info = taskReader.objectAt(i)
                if (info) { blocked.add(info.key); blocked.add(info.appKey) }
            }
            const list = []
            for (let i=0;i<recentReader.count && list.length<recentLimit;i++) {
                const info = recentReader.objectAt(i)
                if (!info || !info.key || blocked.has(info.key)) continue
                blocked.add(info.key)
                list.push({row:info.row,key:info.key,label:info.label,icon:info.icon,url:info.url})
            }
            if (list.map(x=>x.key+":"+x.row).join("|") !== recentApps.map(x=>x.key+":"+x.row).join("|"))
                recentApps = list
        }
        Timer {
            id: recentDelay
            interval: 200
            onTriggered: dock.rebuildRecent()
        }
        Kicker.RecentUsageModel {
            id: recentModel
            shownItems: Kicker.RecentUsageModel.OnlyApps
        }
        Instantiator {
            id: taskReader
            model: tasks
            delegate: QtObject {
                required property var model
                readonly property string key: dock.keyFor(model.LauncherUrlWithoutIcon || model.LauncherUrl)
                readonly property string appKey: dock.keyFor(model.AppId)
                onKeyChanged: recentDelay.restart()
                onAppKeyChanged: recentDelay.restart()
            }
            onObjectAdded: recentDelay.restart()
            onObjectRemoved: recentDelay.restart()
        }
        Instantiator {
            id: recentReader
            model: recentModel
            delegate: QtObject {
                required property int index
                required property var model
                readonly property int row: index
                readonly property string url: String(model.favoriteId || model.url || "")
                readonly property string key: dock.keyFor(url)
                readonly property string label: String(model.display || "")
                readonly property var icon: model.decoration
                onKeyChanged: recentDelay.restart()
                onRowChanged: recentDelay.restart()
            }
            onObjectAdded: recentDelay.restart()
            onObjectRemoved: recentDelay.restart()
        }
        Connections {
            target: tasks
            function onLauncherListChanged() { recentDelay.restart() }
        }
        Connections {
            target: recentModel
            function onDataChanged() { recentDelay.restart() }
            function onModelReset() { recentDelay.restart() }
            function onRowsMoved() { recentDelay.restart() }
            ignoreUnknownSignals: true
        }

        function toggleLauncher() {
            if (launcherDialog.visible) {
                launcherDialog.visible = false
                return
            }
            // Keep an autohiding panel available while the separate popup is opening.
            Plasmoid.status = PlasmaCore.Types.RequiresAttentionStatus
            launcherDialog.hideOnWindowDeactivate = false
            launcherDialog.centerOnScreen()
            launcherDialog.visible = true
            launcherDialog.centerOnScreen()
            launcherDialog.requestActivate()
            launcherFocusDelay.restart()
        }
        Timer {
            id: launcherFocusDelay
            interval: 250
            onTriggered: if (launcherDialog.visible) launcherDialog.hideOnWindowDeactivate = true
        }
        PlasmaCore.Dialog {
            id: launcherDialog
            type: PlasmaCore.Dialog.AppletPopup
            location: PlasmaCore.Types.Floating
            visualParent: null
            readonly property rect launchScreen: Plasmoid.containment.screenGeometry
            readonly property real preferredWidth: Math.min(1040, launchScreen.width - 80)
            readonly property real preferredHeight: Math.min(640, launchScreen.height - 100)
            function centerOnScreen() {
                x = Math.round(launchScreen.x + (launchScreen.width - (width || preferredWidth)) / 2)
                y = Math.round(launchScreen.y + (launchScreen.height - (height || preferredHeight)) / 2)
            }
            onWidthChanged: if (visible) Qt.callLater(centerOnScreen)
            onHeightChanged: if (visible) Qt.callLater(centerOnScreen)
            hideOnWindowDeactivate: false
            visible: false
            onVisibleChanged: {
                if (!visible) {
                    launcherFocusDelay.stop()
                    Plasmoid.status = PlasmaCore.Types.PassiveStatus
                }
            }
            mainItem: Item {
                implicitWidth: launcherDialog.preferredWidth
                implicitHeight: launcherDialog.preferredHeight
                width: implicitWidth
                height: implicitHeight
                focus: true
                Keys.onEscapePressed: launcherDialog.visible = false
                Loader {
                    anchors.fill: parent
                    active: launcherDialog.visible
                    sourceComponent: Item {
                        id: launcherPage
                        property var pageModel: null
                        property var allAppsModel: null
                        readonly property bool searching: searchField.text.trim().length > 0
                        property bool categoriesMode: Plasmoid.configuration.launcherCategories === true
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
                                launcherDialog.visible = false
                        }
                        function setMode(categories) {
                            if (categoriesMode === categories) {
                                if (categoryStack.length > 0) refreshApplications()
                                return
                            }
                            Plasmoid.configuration.launcherCategories = categories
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
                                categoryStack = categoryStack.concat([{model:pageModel,title:categoryTitle}])
                                pageModel = child
                                categoryTitle = label
                                appGrid.positionViewAtBeginning()
                            } else if (pageModel.trigger(row,"",null)) {
                                launcherDialog.visible = false
                            }
                        }
                        function back() {
                            if (!categoryStack.length) return
                            const previous = categoryStack[categoryStack.length-1]
                            categoryStack = categoryStack.slice(0,-1)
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
                            showRecentFolders: false
                            showPowerSession: false
                            showFavoritesPlaceholder: false
                            appletInterface: root
                            onCountChanged: Qt.callLater(launcherPage.refreshApplications)
                            onModelReset: Qt.callLater(launcherPage.refreshApplications)
                        }
                        Kicker.AppsModel {
                            id: categoriesModel
                            autoPopulate: true
                            flat: true
                            sorted: true
                            showSeparators: false
                            appletInterface: root
                            onModelReset: if (launcherPage.categoriesMode) Qt.callLater(launcherPage.refreshApplications)
                        }
                        KItemModels.KSortFilterProxyModel {
                            id: searchResults
                            sourceModel: launcherPage.allAppsModel
                            filterRoleName: "display"
                            filterCaseSensitivity: Qt.CaseInsensitive
                            filterString: searchField.text.trim()
                        }
                        Component.onCompleted: {
                            Qt.callLater(refreshApplications)
                            Qt.callLater(function() { searchField.forceActiveFocus() })
                        }
                        Item {
                            id: launcherHeader
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 12
                            height: 44
                            Controls.ToolButton {
                                visible: launcherPage.categoryStack.length > 0 && !launcherPage.searching
                                icon.name: "go-previous"
                                text: launcherPage.categoryTitle
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                onClicked: launcherPage.back()
                            }
                            Controls.TextField {
                                id: searchField
                                width: Math.min(340, Math.max(140, parent.width - 2 * (categorySwitch.implicitWidth + 24)))
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                placeholderText: i18nd("pacos", "Search Apps")
                                selectByMouse: true
                                onTextChanged: appGrid.positionViewAtBeginning()
                                onAccepted: if (launcherPage.searching) launcherPage.launchSearchResult(0)
                            }
                            Controls.Switch {
                                id: categorySwitch
                                text: i18nd("pacos", "Show Categories")
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                checked: launcherPage.categoriesMode
                                onToggled: launcherPage.setMode(checked)
                            }
                        }
                        GridView {
                            id: appGrid
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: launcherHeader.bottom
                            anchors.bottom: parent.bottom
                            anchors.margins: 8
                            anchors.bottomMargin: 18
                            cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 110)))
                            cellHeight: 106
                            clip: true
                            model: launcherPage.searching ? searchResults : launcherPage.pageModel
                            delegate: Item {
                                id: launcherApp
                                required property int index
                                required property var model
                                width: appGrid.cellWidth
                                height: appGrid.cellHeight
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: 8
                                    color: area.containsMouse ? Qt.rgba(Kirigami.Theme.highlightColor.r,Kirigami.Theme.highlightColor.g,Kirigami.Theme.highlightColor.b,0.18) : "transparent"
                                }
                                Kirigami.Icon {
                                    id: launcherIcon
                                    source: launcherApp.model.decoration
                                    width: 56; height: 56
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 9
                                }
                                Controls.Label {
                                    anchors.top: launcherIcon.bottom
                                    anchors.topMargin: 8
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.leftMargin: 4
                                    anchors.rightMargin: 4
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    text: launcherApp.model.display || ""
                                }
                                readonly property string launcherUrl: model.hasChildren || model.isParent ? "" :
                                    dock.appLauncherUrl(model.favoriteId || model.url)
                                Controls.Menu {
                                    id: appPinMenu
                                    popupType: Controls.Popup.Item
                                    Controls.MenuItem {
                                        text: dock.pinnedLauncher(launcherApp.launcherUrl) ? i18nd("pacos", "Remove from Dock") : i18nd("pacos", "Add to Dock")
                                        onTriggered: dock.togglePin(launcherApp.launcherUrl)
                                    }
                                }
                                MouseArea {
                                    id: area
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.RightButton) {
                                            if (launcherApp.launcherUrl) appPinMenu.popup(mouse.x, mouse.y)
                                        } else {
                                            launcherPage.select(launcherApp.index,launcherApp.model.display || "")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: plate
            // Reserve expansion space in the invisible panel, not in the glass.
            // The plate follows the row with only a small symmetric inset.
            width: Math.min(dock.width, dock.metrics.width + 24)
            height: dock.baseSize + 2*dock.padding + 6
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
        }

        // The panel window is wider and taller than the plate, to leave room for
        // magnified icons. Let only the plate take the pointer, so resting in the
        // transparent area counts as leaving the panel and autohide can hide it.
        // The edge reveal still lands on the plate: when hidden, the panel is
        // only as wide as the plate, and the plate sits on the screen edge.
        Loader {
            id: inputRegion
            anchors.fill: parent
            source: "DockInputRegion.qml"
            readonly property bool wide: dock.dragging || dock.settling || dock.contextMenu !== null
                || Plasmoid.userConfiguring || (Plasmoid.containment?.corona?.editMode ?? false)
            readonly property bool raised: dock.amount > 0 || dock.hoveredTile !== null
            readonly property real margin: 4
        }
        Binding {
            target: inputRegion.item
            when: inputRegion.status === Loader.Ready
            property: "active"
            value: !inputRegion.wide
        }
        Binding {
            target: inputRegion.item
            when: inputRegion.status === Loader.Ready
            property: "rects"
            value: [
                Qt.rect(plate.x - inputRegion.margin, inputRegion.raised ? 0 : plate.y - inputRegion.margin,
                        plate.width + 2 * inputRegion.margin, dock.height)
            ]
        }

        component Tile: Item {
            id: tile
            required property int slotIndex
            property var iconSource
            property string label
            property bool running: false
            property bool attention: false
            property bool active: false
            property bool starting: false
            property bool canReorder: false
            signal activate(int button, real px, real py)
            signal reorder(int target)
            signal urlsDropped(var urls)
            readonly property real visualSize: dock.metrics.sizes[slotIndex] ?? dock.baseSize
            readonly property bool beingDragged: dock.dragTile === tile
            readonly property int positionedSlot: dock.positionedSlot(slotIndex)
            x: beingDragged ? dock.dragCenter - visualSize / 2 :
                (dock.width - dock.metrics.width)/2 + (dock.metrics.positions[positionedSlot] ?? 0)
            // Only animate positions while reordering. Normal magnification
            // continues to follow the continuous pointer calculation directly.
            Behavior on x {
                enabled: !tile.beingDragged && tile.slotIndex > 0 && tile.slotIndex <= tasks.count
                    && (dock.dragging || dock.settling)
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
            z: beingDragged ? 20 : 0
            width: visualSize
            height: visualSize + 7
            y: dock.height - 2 - height - (beingDragged ? 6 : 0)
            Behavior on y {
                enabled: dock.dragging || dock.settling
                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
            }
            Kirigami.Icon {
                id: artwork
                source: tile.iconSource
                // Cache the icon at its maximum display size, so magnification
                // never stretches a texture rendered at the smaller idle size.
                width: dock.peakSize
                height: dock.peakSize
                roundToIconSize: false
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                transformOrigin: Item.Bottom
                scale: tile.visualSize / dock.peakSize
                opacity: hit.pressed ? 0.75 : 1
                layer.enabled: true
                layer.smooth: true
                layer.mipmap: true
            }
            Rectangle {
                width: 5
                height: 5
                radius: 2.5
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 1
                anchors.horizontalCenter: parent.horizontalCenter
                visible: tile.running || tile.starting || tile.attention
                color: tile.attention ? "#ffb35c" : Kirigami.Theme.textColor
                opacity: tile.active ? 1 : 0.72
            }
            MouseArea {
                id: hit
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                property real downX: 0
                property bool moved: false
                onPressed: mouse => { downX = mapToItem(dock, mouse.x, mouse.y).x; moved = false }
                onEntered: dock.trackTilePointer(tile, mouseX, mouseY)
                onExited: dock.clearTilePointer(tile)
                onPositionChanged: mouse => {
                    if (!pressed) dock.trackTilePointer(tile, mouse.x, mouse.y)
                    const pointerX = mapToItem(dock, mouse.x, mouse.y).x
                    if (pressed && (pressedButtons & Qt.LeftButton) && tile.canReorder) {
                        if (!moved && Math.abs(pointerX-downX)>11) {
                            moved = true
                            dock.beginDrag(tile, pointerX)
                        }
                        if (dock.dragTile === tile) dock.updateDrag(pointerX)
                    }
                }
                onReleased: mouse => {
                    if (moved) dock.finishDrag(tile, true)
                }
                onCanceled: dock.finishDrag(tile, false)
                onClicked: mouse => { if (!moved) tile.activate(mouse.button, mouse.x, mouse.y) }
            }
            Controls.ToolTip.visible: hit.containsMouse && !hit.pressed && !dock.dragging
            Controls.ToolTip.delay: 650
            Controls.ToolTip.text: label
            DropArea {
                anchors.fill: parent
                onDropped: drop => {
                    if (drop.hasUrls) { tile.urlsDropped(drop.urls); drop.acceptProposedAction() }
                }
            }
        }

        Repeater {
            model: dock.metrics.separators
            delegate: Rectangle {
                required property real modelData
                x: (dock.width-dock.metrics.width)/2 + modelData
                y: plate.y + (plate.height - height) / 2
                width: 1
                height: dock.baseSize - 4
                color: Kirigami.Theme.textColor
                opacity: 0.26
            }
        }
        Tile {
            id: launcher
            slotIndex: 0
            iconSource: Qt.resolvedUrl("../images/launchpad.svg")
            label: i18nd("pacos", "PacOS Launchpad")
            onActivate: dock.toggleLauncher()
        }
        Repeater {
            model: tasks
            delegate: Tile {
                id: app
                required property int index
                required property var model
                readonly property var taskIndex: tasks.makeModelIndex(index)
                readonly property bool pinned: model.IsLauncher === true || model.HasLauncher === true
                slotIndex: index + 1
                canReorder: pinned
                iconSource: model.decoration
                label: model.AppName || model.display || ""
                running: model.IsWindow === true || model.IsGroupParent === true
                active: model.IsActive === true
                starting: model.IsStartup === true
                attention: model.IsDemandingAttention === true
                onActivate: (button, px, py) => {
                    if (button === Qt.RightButton) {
                        dock.openContextMenu(menu, app, px, py)
                    } else if (button === Qt.MiddleButton || model.IsLauncher === true) {
                        tasks.requestNewInstance(taskIndex)
                    } else if (model.IsGroupParent === true) {
                        const n = tasks.rowCount(taskIndex)
                        let selected = 0
                        for (let j=0; j<n; j++) {
                            if (tasks.data(tasks.makeModelIndex(index,j), TM.AbstractTasksModel.IsActive)) {
                                selected = (j+1)%n
                                break
                            }
                        }
                        if (n>0) tasks.requestActivate(tasks.makeModelIndex(index,selected))
                    } else {
                        tasks.requestActivate(taskIndex)
                    }
                }
                onReorder: target => {
                    if (pinned && tasks.move(index, Math.max(0,Math.min(tasks.count-1,target)))) tasks.syncLaunchers()
                }
                onUrlsDropped: urls => {
                    const desktopFiles = urls.filter(url => String(url).endsWith(".desktop"))
                    if (desktopFiles.length) for (const url of desktopFiles) tasks.requestAddLauncher(url)
                    else tasks.requestOpenUrls(taskIndex, urls)
                }
                Extras.Menu {
                    id: menu
                    onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(menu)
                    Component.onDestruction: dock.closeContextMenu(menu)
                    Extras.MenuItem { text: i18nd("pacos", "Open New Window"); icon: "window-new"; onClicked: tasks.requestNewInstance(app.taskIndex) }
                    Extras.MenuItem {
                        text: app.pinned ? i18nd("pacos", "Remove from Dock") : i18nd("pacos", "Add to Dock")
                        enabled: !!(app.model.LauncherUrlWithoutIcon || app.model.LauncherUrl)
                        onClicked: {
                            const url = app.model.LauncherUrlWithoutIcon || app.model.LauncherUrl
                            if (app.pinned) tasks.requestRemoveLauncher(dock.pinnedLauncher(url) || url)
                            else if (!dock.pinnedLauncher(url)) tasks.requestAddLauncher(url)
                        }
                    }
                    Extras.MenuItem { text: i18nd("pacos", "Minimize"); visible: app.running && app.model.IsGroupParent !== true; onClicked: tasks.requestToggleMinimized(app.taskIndex) }
                    Extras.MenuItem { text: i18nd("pacos", "Close"); visible: app.running; onClicked: tasks.requestClose(app.taskIndex) }
                }
                Timer {
                    id: publish
                    interval: 250
                    onTriggered: {
                        if (dock.amount < 0.01) {
                            const pos = app.mapToGlobal(0,0)
                            tasks.requestPublishDelegateGeometry(app.taskIndex,Qt.rect(pos.x,pos.y,app.width,app.height),app)
                        }
                    }
                }
                onXChanged: publish.restart()
                onYChanged: publish.restart()
                Connections { target: dock; function onAmountChanged() { if(dock.amount < 0.01) publish.restart() } }
                Component.onCompleted: publish.restart()
            }
        }
        Repeater {
            model: dock.recentApps
            delegate: Tile {
                id: recentApp
                required property int index
                required property var modelData
                slotIndex: tasks.count + 1 + index
                iconSource: modelData.icon
                label: modelData.label
                onActivate: (button, px, py) => {
                    if (button === Qt.RightButton) {
                        dock.openContextMenu(recentPinMenu, recentApp, px, py)
                        return
                    }
                    // Use the current row only if the history item is still the same app.
                    const entry = recentReader.objectAt(modelData.row)
                    if (entry && entry.key === modelData.key) recentModel.trigger(modelData.row,"",null)
                    else dock.rebuildRecent()
                }
                Extras.Menu {
                    id: recentPinMenu
                    onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(recentPinMenu)
                    Component.onDestruction: dock.closeContextMenu(recentPinMenu)
                    Extras.MenuItem {
                        text: i18nd("pacos", "Add to Dock")
                        enabled: !!recentApp.modelData.url
                        onClicked: {
                            const url = dock.appLauncherUrl(recentApp.modelData.url)
                            if (url && !dock.pinnedLauncher(url)) tasks.requestAddLauncher(url)
                        }
                    }
                }
            }
        }
        Tile {
            slotIndex: dock.count - 1
            iconSource: "user-trash"
            label: i18nd("pacos", "Trash")
            onActivate: Qt.openUrlExternally("trash:/")
        }
        // Panel view exposes a separate background rectangle for the dock.
        property Item panelHost: null
        function syncPanel() {
            let item = parent
            while (item && typeof item.pacosSetDockGeometry !== "function") item = item.parent
            if (!item) return
            panelHost = item
            const point = plate.mapToItem(item,0,0)
            // Round the opposing edges together, so the background and mask share one pixel grid.
            const left = Math.floor(point.x)
            const top = Math.floor(point.y)
            const right = Math.ceil(point.x + plate.width)
            const bottom = Math.ceil(point.y + plate.height)
            item.pacosSetDockGeometry(Qt.rect(left,top,right-left,bottom-top),dockHeight,
                                       idlePlateWidth,needsHoverSpace)
        }
        Connections {
            target: plate
            function onXChanged() { Qt.callLater(dock.syncPanel) }
            function onYChanged() { Qt.callLater(dock.syncPanel) }
            function onWidthChanged() { Qt.callLater(dock.syncPanel) }
            function onHeightChanged() { Qt.callLater(dock.syncPanel) }
        }
        onIdlePlateWidthChanged: Qt.callLater(syncPanel)
        onNeedsHoverSpaceChanged: Qt.callLater(syncPanel)
        onHeightChanged: Qt.callLater(syncPanel)
        onWidthChanged: Qt.callLater(syncPanel)
        Component.onCompleted: { Qt.callLater(syncPanel); recentDelay.restart() }
        Component.onDestruction: { if (panelHost) panelHost.pacosSetDockGeometry(Qt.rect(0,0,0,0),0,0,false) }
    }
}
