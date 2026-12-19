// SPDX-License-Identifier: GPL-3.0-or-later
// PacOS Dock as a layer-shell surface. The surface spans the bottom of the
// screen at a fixed size and never resizes: hiding slides the content inside
// it, and the input region (only the glass plate, or a thin strip on the
// screen edge while hidden) decides where it takes the pointer.
import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as Extras
import org.kde.taskmanager as TM
import org.kde.plasma.private.kicker as Kicker
import org.kde.layershell as LayerShell
import org.pacos.dockapp

Window {
    id: win
    readonly property alias dock: dock
    color: "transparent"
    width: Screen.width
    height: dock.dockHeight
    title: "PacOS Dock"
    visible: true

    // KWin types layer surfaces by scope: "dock" keeps the Dock out of Show
    // Desktop, Overview and window rules meant for normal windows.
    LayerShell.Window.scope: "dock"
    // Above the full-screen launchpad while it is open, so apps can be
    // dragged from it onto the Dock.
    LayerShell.Window.layer: launchpad.visible ? LayerShell.Window.LayerOverlay : LayerShell.Window.LayerTop
    LayerShell.Window.anchors: LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false
    // A shown Dock keeps windows clear of the plate: maximized windows end
    // at its top. On a Spaces desktop the window gets the whole screen.
    LayerShell.Window.exclusionZone: dock.reserves ? dock.reservedHeight : 0

    Item {
        id: dock
        anchors.fill: parent

        readonly property int recentLimit: 3
        readonly property int count: tasks.count + recentApps.length + 2
        readonly property real gap: 7
        readonly property real separatorGap: 10
        readonly property real padding: 5
        readonly property real plateMargin: 0
        // Room above the magnified icons for an app's name.
        readonly property real labelSpace: 34
        readonly property int reservedHeight: Math.ceil(plateHeight + plateMargin)
        readonly property real range: 2.2
        // Icons shrink when the row would not fit the screen, keeping room on
        // both sides and for the magnified icons. Magnifying widens the row by
        // about range * 16/15 slots of (peak - base).
        readonly property real sideMargin: 16
        readonly property real magnifyReserve: range * 16 / 15
        readonly property int slots: count + (dropping ? 1 : 0)
        readonly property real separatorsWidth: separatorGap * (recentApps.length ? 3 : 2)
        readonly property real fitSize: {
            const room = width - 2 * sideMargin - 24 - separatorsWidth + gap
            const peak = DockConfig.magnificationSize
            if (slots <= magnifyReserve + 1) return DockConfig.iconSize
            return Math.floor((room - slots * gap - magnifyReserve * peak) / (slots - magnifyReserve))
        }
        readonly property real baseSize: Math.max(16, Math.min(DockConfig.iconSize, fitSize))
        readonly property real peakSize: Math.max(baseSize, DockConfig.magnificationSize)
        readonly property real slot: baseSize + gap
        readonly property real baseWidth: slots * slot - gap + separatorsWidth
        readonly property real plateHeight: baseSize + 2 * padding + 6
        readonly property real dockHeight: Math.ceil(labelSpace + peakSize + padding * 2 + 14 + plateMargin)

        // ---- visibility -----------------------------------------------------
        // PacOS Spaces (a KWin script) moves a maximized window to a desktop
        // of its own named with this prefix. There the Dock steps aside and
        // comes back while the pointer is on the screen edge; elsewhere it
        // stays up.
        // Every name the PacOS Spaces script may have given a Space.
        readonly property var spacePrefixes: ["獨享 · ", "独享 · ", "Space · "]
            .concat(DockConfig.spacePrefix ? [DockConfig.spacePrefix] : [])
        readonly property bool onSpace: {
            const i = desktops.desktopIds.indexOf(desktops.currentDesktop)
            const name = String(i >= 0 ? desktops.desktopNames[i] || "" : "")
            return i >= 0 && spacePrefixes.some(p => name.startsWith(p))
        }
        readonly property bool covered: DockConfig.visibility === "autohide"
            || (DockConfig.visibility === "spaces" && onSpace)
        readonly property bool reserves: DockConfig.visibility === "always"
            || (DockConfig.visibility === "spaces" && !onSpace)
        property bool revealed: true
        readonly property bool shown: slide.y === 0
        readonly property bool keepOpen: hover.hovered || hoveredTile !== null || contextMenu !== null
            || dragging || settling || dropping || launchpad.visible
        function updateRevealed() {
            if (keepOpen || !covered) {
                hideDelay.stop()
                revealed = true
            } else {
                hideDelay.restart()
            }
        }
        onKeepOpenChanged: updateRevealed()
        onCoveredChanged: updateRevealed()
        Timer {
            id: hideDelay
            interval: 350
            onTriggered: if (!dock.keepOpen && dock.covered) dock.revealed = false
        }

        // ---- pointer and magnification -------------------------------------
        property real pointerX: width / 2
        readonly property real cursor: pointerX - width / 2 + baseWidth / 2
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
        function beginDrag(tile, x) {
            if (dragging || !tile.canReorder) return
            settleDelay.stop()
            settling = false
            dragFrom = tile.slotIndex
            dragTarget = dragFrom
            dragGrabOffset = Math.max(-baseSize / 2, Math.min(baseSize / 2, x - (tile.x + tile.width / 2)))
            dragCenter = x - dragGrabOffset
            dragTile = tile
            updateDrag(x)
        }
        function updateDrag(x) {
            if (!dragging) return
            const firstCenter = (width - baseWidth) / 2 + slot + separatorGap + baseSize / 2
            const lastCenter = firstCenter + (tasks.count - 1) * slot
            dragCenter = Math.max(firstCenter, Math.min(lastCenter, x - dragGrabOffset))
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
        readonly property real hitMargin: 4
        readonly property bool pointerOverPlate: hover.hovered
            && hover.point.position.x >= plate.x - hitMargin
            && hover.point.position.x <= plate.x + plate.width + hitMargin
            && hover.point.position.y >= plate.y + slide.y - hitMargin
        property real amount: shown && !dragging && !settling && !dropping
            && (contextMenu !== null || hoveredTile !== null || pointerOverPlate) ? 1 : 0
        Behavior on amount { NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }

        function trackTilePointer(tile, x, y) {
            if (contextMenu !== null) return
            hoveredTile = tile
            pointerX = tile.mapToItem(dock, x, y).x
        }
        function clearTilePointer(tile) {
            if (hoveredTile === tile) hoveredTile = null
        }
        function openContextMenu(menu, tile, x, y) {
            pointerX = tile.mapToItem(dock, x, y).x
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
        }
        HoverHandler {
            id: hover
            blocking: false
            onHoveredChanged: dock.hoveredTile = null
            onPointChanged: if (hovered && dock.contextMenu === null) dock.pointerX = point.position.x
        }

        function separatorBefore(i) {
            return i === 1 || i === tasks.count + 1 || i === count - 1
        }
        // Sizes follow the pointer over the unscaled row, so moving icons
        // never shift the reference they are measured against.
        readonly property var metrics: {
            let positions = [], sizes = [], separators = [], total = 0, baseline = 0
            const gapAt = dropping ? dropIndex + 1 : -1
            for (let i = 0; i < count; ++i) {
                // The landing gap goes after the first separator but before
                // the one that ends the task row.
                if (i === gapAt && i === tasks.count + 1) { total += slot; baseline += slot }
                if (separatorBefore(i)) {
                    separators.push(total - gap / 2 + separatorGap / 2)
                    total += separatorGap
                    baseline += separatorGap
                }
                if (i === gapAt && i !== tasks.count + 1) { total += slot; baseline += slot }
                const d = Math.min(1, Math.abs(cursor - (baseline + baseSize / 2)) / (range * slot))
                const f = (1 - d * d) * (1 - d * d)
                const size = baseSize + (peakSize - baseSize) * f * amount
                positions.push(total)
                sizes.push(size)
                total += size + gap
                baseline += slot
            }
            return {positions: positions, sizes: sizes, separators: separators, width: total - gap}
        }

        // ---- tasks and recents ----------------------------------------------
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
            launcherList: DockConfig.launchers
            onLauncherListChanged: DockConfig.launchers = launcherList
        }
        property var recentApps: []
        function keyFor(value) {
            let key = String(value || "").split("?")[0].replace(/^(applications:|file:\/\/)/, "")
            key = key.substring(key.lastIndexOf("/") + 1)
            return key.replace(/\.desktop$/, "").toLowerCase()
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
        // ---- pinning by drag and drop -------------------------------------
        property bool dropping: false
        property int dropIndex: 0
        function isAppUrl(url) {
            const u = String(url)
            return u.endsWith(".desktop") || u.startsWith("applications:") || u.startsWith("preferred:")
        }
        function updateDropIndex(x) {
            // Measured on the row without the gap, so the gap cannot move it.
            const rowLeft = (width - (count * slot - gap + separatorsWidth)) / 2
            const b = x - rowLeft - slot - separatorGap
            dropIndex = Math.max(0, Math.min(tasks.count, Math.round(b / slot)))
        }
        function launcherRow(url) {
            const key = keyFor(url)
            for (let r = 0; r < tasks.count; ++r) {
                const idx = tasks.makeModelIndex(r)
                const launcher = tasks.data(idx, TM.AbstractTasksModel.LauncherUrlWithoutIcon)
                if (keyFor(launcher) === key) return r
            }
            return -1
        }
        function moveLauncher(url, index) {
            const row = launcherRow(url)
            if (row < 0) return
            const target = Math.max(0, Math.min(tasks.count - 1, row < index ? index - 1 : index))
            if (row !== target && tasks.move(row, target)) tasks.syncLaunchers()
        }
        function pinAt(urls, index) {
            for (const value of urls) {
                const url = appLauncherUrl(String(value))
                if (!isAppUrl(url)) continue
                const existing = pinnedLauncher(url)
                if (!existing) tasks.requestAddLauncher(url)
                const at = index++
                Qt.callLater(function() { dock.moveLauncher(existing || url, at) })
            }
        }
        DropArea {
            anchors.fill: parent
            onEntered: drag => {
                if (!drag.hasUrls || !drag.urls.some(url => dock.isAppUrl(url))) {
                    drag.accepted = false
                    return
                }
                drag.accept(Qt.CopyAction)
                dock.dropping = true
                dock.updateDropIndex(drag.x)
            }
            onPositionChanged: drag => dock.updateDropIndex(drag.x)
            onExited: {
                dock.settling = true
                settleDelay.restart()
                dock.dropping = false
            }
            onDropped: drop => {
                dock.updateDropIndex(drop.x)
                const index = dock.dropIndex
                dock.settling = true
                settleDelay.restart()
                dock.dropping = false
                dock.pinAt(drop.urls, index)
                drop.accept(Qt.CopyAction)
            }
        }

        function rebuildRecent() {
            if (amount > 0.02 || dragging || settling) { recentDelay.restart(); return }
            const blocked = new Set()
            for (const url of tasks.launcherList) blocked.add(keyFor(url))
            for (let i = 0; i < taskReader.count; i++) {
                const info = taskReader.objectAt(i)
                if (info) { blocked.add(info.key); blocked.add(info.appKey) }
            }
            const list = []
            for (let i = 0; i < recentReader.count && list.length < recentLimit; i++) {
                const info = recentReader.objectAt(i)
                if (!info || !info.key || blocked.has(info.key)) continue
                blocked.add(info.key)
                list.push({row: info.row, key: info.key, label: info.label, icon: info.icon, url: info.url})
            }
            if (list.map(x => x.key + ":" + x.row).join("|") !== recentApps.map(x => x.key + ":" + x.row).join("|"))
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
        Component.onCompleted: { recentDelay.restart(); updateRevealed() }

        Launchpad {
            id: launchpad
            dock: dock
        }

        // ---- input region ---------------------------------------------------
        // Shown: the plate, raised to the top while icons are magnified.
        // Hidden: a strip on the screen edge under the plate, to reveal it.
        WindowInputRegion {
            anchors.fill: parent
            readonly property real margin: 4
            readonly property bool raised: dock.amount > 0 || dock.hoveredTile !== null
            active: !dock.dragging && !dock.settling && !dock.dropping && dock.contextMenu === null
            rects: dock.revealed
                ? [Qt.rect(plate.x - margin, raised ? dock.labelSpace : plate.y - margin, plate.width + 2 * margin, dock.height)]
                : [Qt.rect(plate.x, dock.height - 2, plate.width, 2)]
        }

        // ---- content, slid out of the surface while hidden ------------------
        Item {
            id: slide
            width: parent.width
            height: parent.height
            y: dock.revealed ? 0 : dock.height
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            Item {
                id: plate
                width: Math.min(dock.width, dock.metrics.width + 24)
                height: dock.plateHeight
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: dock.plateMargin
            }
            // Glass in the colours of the Plasma theme, with the window
            // decoration's corner radius.
            Rectangle {
                id: glass
                x: Math.floor(plate.x)
                y: Math.floor(plate.y)
                width: Math.ceil(plate.width)
                height: Math.ceil(plate.height)
                radius: Math.min(DockConfig.cornerRadius, height / 2)
                Kirigami.Theme.colorSet: Kirigami.Theme.Window
                Kirigami.Theme.inherit: false
                color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                               Kirigami.Theme.backgroundColor.b, DockConfig.glassOpacity / 100)
                border.width: 1
                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                      Kirigami.Theme.textColor.b, 0.14)
                WindowBlur {
                    anchors.fill: parent
                    radius: glass.radius
                }
            }

            Repeater {
                model: dock.metrics.separators
                delegate: Rectangle {
                    required property real modelData
                    x: (dock.width - dock.metrics.width) / 2 + modelData
                    y: plate.y + (plate.height - height) / 2
                    width: 1
                    height: dock.baseSize - 4
                    color: Kirigami.Theme.textColor
                    opacity: 0.26
                }
            }
            // The hovered app's name, above its icon. Drawn in the Dock's own
            // surface, which leaves room for it.
            Rectangle {
                id: nameLabel
                readonly property Item tile: dock.hoveredTile
                visible: tile !== null && tile.label !== "" && !dock.dragging && dock.contextMenu === null
                    && dock.shown
                width: nameText.implicitWidth + 20
                height: nameText.implicitHeight + 8
                radius: height / 2
                color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                               Kirigami.Theme.backgroundColor.b, 0.92)
                border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                      Kirigami.Theme.textColor.b, 0.12)
                x: tile ? Math.max(4, Math.min(dock.width - width - 4, tile.x + tile.width / 2 - width / 2)) : 0
                y: tile ? Math.max(2, tile.y - height - 6) : 0
                z: 30
                Text {
                    id: nameText
                    anchors.centerIn: parent
                    text: nameLabel.tile ? nameLabel.tile.label : ""
                    color: Kirigami.Theme.textColor
                    font: Kirigami.Theme.defaultFont
                }
            }
            Tile {
                slotIndex: 0
                iconSource: Qt.resolvedUrl("launchpad.svg")
                id: launcherTile
                label: i18n("PacOS Launchpad")
                onActivate: (button, px, py) => {
                    if (button === Qt.RightButton)
                        dock.openContextMenu(launcherMenu, launcherTile, px, py)
                    else
                        launchpad.toggle()
                }
                Extras.Menu {
                    id: launcherMenu
                    onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(launcherMenu)
                    Extras.MenuItem { text: i18n("Dock Settings…"); icon: "configure"; onClicked: DockConfig.openSettings() }
                }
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
                            for (let j = 0; j < n; j++) {
                                if (tasks.data(tasks.makeModelIndex(index, j), TM.AbstractTasksModel.IsActive)) {
                                    selected = (j + 1) % n
                                    break
                                }
                            }
                            if (n > 0) tasks.requestActivate(tasks.makeModelIndex(index, selected))
                        } else {
                            tasks.requestActivate(taskIndex)
                        }
                    }
                    onReorder: target => {
                        if (pinned && tasks.move(index, Math.max(0, Math.min(tasks.count - 1, target)))) tasks.syncLaunchers()
                    }
                    onUrlsDropped: urls => tasks.requestOpenUrls(taskIndex, urls)
                    Extras.Menu {
                        id: menu
                        onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(menu)
                        Component.onDestruction: dock.closeContextMenu(menu)
                        Extras.MenuItem { text: i18n("Open New Window"); icon: "window-new"; onClicked: tasks.requestNewInstance(app.taskIndex) }
                        Extras.MenuItem {
                            text: app.pinned ? i18n("Remove from Dock") : i18n("Add to Dock")
                            enabled: !!(app.model.LauncherUrlWithoutIcon || app.model.LauncherUrl)
                            onClicked: {
                                const url = app.model.LauncherUrlWithoutIcon || app.model.LauncherUrl
                                if (app.pinned) tasks.requestRemoveLauncher(dock.pinnedLauncher(url) || url)
                                else if (!dock.pinnedLauncher(url)) tasks.requestAddLauncher(url)
                            }
                        }
                        Extras.MenuItem { text: i18n("Minimize"); visible: app.running && app.model.IsGroupParent !== true; onClicked: tasks.requestToggleMinimized(app.taskIndex) }
                        Extras.MenuItem { text: i18n("Close"); visible: app.running; onClicked: tasks.requestClose(app.taskIndex) }
                    }
                    // Where minimized windows fly to: the icon at rest, in the surface.
                    Timer {
                        id: publish
                        interval: 250
                        onTriggered: {
                            if (dock.amount < 0.01 && dock.shown) {
                                const pos = app.mapToItem(null, 0, 0)
                                tasks.requestPublishDelegateGeometry(app.taskIndex, Qt.rect(pos.x, pos.y, app.width, app.height), app)
                            }
                        }
                    }
                    onXChanged: publish.restart()
                    onYChanged: publish.restart()
                    Connections {
                        target: dock
                        function onAmountChanged() { if (dock.amount < 0.01) publish.restart() }
                        function onShownChanged() { publish.restart() }
                    }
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
                        const entry = recentReader.objectAt(modelData.row)
                        if (entry && entry.key === modelData.key) recentModel.trigger(modelData.row, "", null)
                        else dock.rebuildRecent()
                    }
                    Extras.Menu {
                        id: recentPinMenu
                        onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(recentPinMenu)
                        Component.onDestruction: dock.closeContextMenu(recentPinMenu)
                        Extras.MenuItem {
                            text: i18n("Add to Dock")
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
                label: i18n("Trash")
                onActivate: Qt.openUrlExternally("trash:/")
            }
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
            x: beingDragged ? dock.dragCenter - visualSize / 2
                : (dock.width - dock.metrics.width) / 2 + (dock.metrics.positions[positionedSlot] ?? 0)
            Behavior on x {
                enabled: !tile.beingDragged && (dock.dropping
                    || (tile.slotIndex > 0 && tile.slotIndex <= tasks.count && (dock.dragging || dock.settling)))
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
            z: beingDragged ? 20 : 0
            width: visualSize
            height: visualSize + 7
            y: dock.height - 2 - dock.plateMargin - height - (beingDragged ? 6 : 0)
            Behavior on y {
                enabled: dock.dragging || dock.settling
                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
            }
            Kirigami.Icon {
                source: tile.iconSource
                // Rendered at the largest size, so magnifying never stretches it.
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
                    const x = mapToItem(dock, mouse.x, mouse.y).x
                    if (pressed && (pressedButtons & Qt.LeftButton) && tile.canReorder) {
                        if (!moved && Math.abs(x - downX) > 11) {
                            moved = true
                            dock.beginDrag(tile, x)
                        }
                        if (dock.dragTile === tile) dock.updateDrag(x)
                    }
                }
                onReleased: mouse => { if (moved) dock.finishDrag(tile, true) }
                onCanceled: dock.finishDrag(tile, false)
                onClicked: mouse => { if (!moved) tile.activate(mouse.button, mouse.x, mouse.y) }
            }
            // Files open with the app; app launchers fall through to the Dock,
            // which pins them.
            DropArea {
                anchors.fill: parent
                onEntered: drag => {
                    if (!drag.hasUrls || drag.urls.some(url => dock.isAppUrl(url))) drag.accepted = false
                }
                onDropped: drop => {
                    if (drop.hasUrls) { tile.urlsDropped(drop.urls); drop.acceptProposedAction() }
                }
            }
        }
    }
}
