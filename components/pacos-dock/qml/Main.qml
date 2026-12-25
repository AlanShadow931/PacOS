// SPDX-License-Identifier: GPL-3.0-or-later
// PacOS Dock as a layer-shell surface. The surface spans one screen edge
// (bottom, left or right) at a fixed size and never resizes: hiding slides
// the content inside it, and the input region (only the glass plate, or a
// thin strip on the screen edge while hidden) decides where it takes the
// pointer. The content is laid out as a bottom Dock and turned onto the left
// or right edge, with its icons and labels turned back upright.
import QtQuick
import QtQuick.Window
import QtQuick.Controls as Controls
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as Extras
import org.kde.taskmanager as TM
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.private.kicker as Kicker
import org.kde.layershell as LayerShell
import org.pacos.dockapp
import "magnify.mjs" as Magnify

Window {
    id: win
    readonly property alias dock: dock
    color: "transparent"
    width: dock.vertical ? dock.dockHeight : Screen.width
    height: dock.vertical ? Screen.height : dock.dockHeight
    title: "PacOS Dock"
    visible: true

    // KWin types layer surfaces by scope: "dock" keeps the Dock out of Show
    // Desktop, Overview and window rules meant for normal windows.
    LayerShell.Window.scope: "dock"
    // Above the full-screen launchpad while it is open, so apps can be
    // dragged from it onto the Dock, and above the downloads.
    LayerShell.Window.layer: launchpad.visible || downloads.visible ? LayerShell.Window.LayerOverlay : LayerShell.Window.LayerTop
    LayerShell.Window.anchors: dock.edge === "left"
        ? LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
        : dock.edge === "right"
        ? LayerShell.Window.AnchorRight | LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom
        : LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    // A shown Dock keeps windows clear of the plate: maximized windows end
    // at its edge. On a Spaces desktop the window gets the whole screen.
    LayerShell.Window.exclusionZone: dock.reserves ? dock.reservedHeight : 0

    Item {
        id: dock
        // The screen edge, and the turn from a bottom Dock onto it: a
        // quarter turn clockwise puts the bottom of the content on the left
        // edge with its first icon at the top. For the right edge the
        // content is first mirrored top to bottom, so the first icon stays
        // at the top, as on macOS.
        readonly property string edge: DockConfig.position
        readonly property bool vertical: edge !== "bottom"
        readonly property bool mirrored: edge === "right"
        width: vertical ? win.height : win.width
        height: vertical ? win.width : win.height
        // Not rounded: turned about its centre, the content then keeps whole
        // pixels on whole pixels.
        x: (win.width - width) / 2
        y: (win.height - height) / 2
        // In this order: Qt Quick applies the rotation property before the
        // transform list, so both steps live in the list.
        transform: [
            Scale {
                origin.x: dock.width / 2
                origin.y: dock.height / 2
                yScale: dock.mirrored ? -1 : 1
            },
            Rotation {
                origin.x: dock.width / 2
                origin.y: dock.height / 2
                angle: dock.vertical ? 90 : 0
            }
        ]

        readonly property int recentLimit: DockConfig.showRecent ? 3 : 0
        onRecentLimitChanged: recentDelay.restart()
        // The icons at the end, apart from the apps: the downloads and the Trash.
        readonly property int endIcons: DockConfig.showDownloads ? 2 : 1
        readonly property int count: tasks.count + sideRecents.count + 1 + endIcons
        // Where the apps that are not kept in the Dock begin. As on macOS,
        // with recent apps shown a divider sets them apart with the recent
        // ones; otherwise they follow the kept apps.
        readonly property int splitSlot: taskOrder.pinnedRows.length + 1
        readonly property int dividerSlot: DockConfig.showRecent ? splitSlot : tasks.count + 1
        readonly property real gap: 7
        readonly property real separatorGap: 10
        readonly property real plateMargin: 0
        // Room above the magnified icons for an app's name; beside a Dock on
        // a side edge the upright name lies across this room.
        readonly property real labelSpace: vertical ? 220 : 34
        readonly property int reservedHeight: Math.ceil(plateHeight + plateMargin)
        readonly property real range: 2.2
        // Icons shrink when the row would not fit the screen, keeping room on
        // both sides and for the magnified icons. Magnifying widens the row by
        // about range * 16/15 slots of (peak - base).
        readonly property real sideMargin: 16
        readonly property real magnifyReserve: range * 16 / 15
        readonly property int slots: count + (dropping ? 1 : 0)
        readonly property real separatorsWidth: separatorGap * new Set([1, dividerSlot, count - endIcons]).size
        // Magnification is off when its size is not above the icon size,
        // as the settings page sets it; then a shrunken Dock must not grow
        // its icons back to the set size either.
        readonly property bool magnifies: DockConfig.magnificationSize > DockConfig.iconSize
        readonly property real fitSize: {
            const room = width - 2 * sideMargin - 24 - separatorsWidth + gap
            if (!magnifies) return Math.floor((room - slots * gap) / slots)
            const peak = DockConfig.magnificationSize
            if (slots <= magnifyReserve + 1) return DockConfig.iconSize
            return Math.floor((room - slots * gap - magnifyReserve * peak) / (slots - magnifyReserve))
        }
        readonly property real baseSize: Math.max(16, Math.min(DockConfig.iconSize, fitSize))
        readonly property real peakSize: magnifies ? Math.max(baseSize, DockConfig.magnificationSize) : baseSize
        readonly property real slot: baseSize + gap
        readonly property real baseWidth: slots * slot - gap + separatorsWidth
        // Room around the icons, as on macOS: a fifth of the icon size
        // between the icon and the plate's inner edge, and 2 px more at the
        // outer edge, where the open-app dot is. Beside a side Dock both
        // sides get the larger room, so the upright icon is centred.
        readonly property real iconGap: Math.max(7, Math.round(0.2 * baseSize))
        readonly property real footGap: iconGap + 2
        readonly property real plateHeight: baseSize + footGap + (vertical ? footGap : iconGap)
        // Concentric corners: the plate's corner is the corner of an app icon
        // (a rounded square, about a fifth of its size), grown by the room
        // between the icon and the plate's inner edge.
        readonly property real plateRadius: Math.min(plateHeight / 2, Math.round(0.2 * baseSize + iconGap))
        readonly property real dockHeight: Math.ceil(labelSpace + peakSize + iconGap + footGap + 8 + plateMargin)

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
            || dragging || settling || dropping || launchpad.visible || downloads.visible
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
            const lastCenter = firstCenter + (taskOrder.pinnedRows.length - 1) * slot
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
        // ---- bounce ---------------------------------------------------------
        // Bounces are kept here by app and computed from the clock, not in
        // the tiles: when an app's window appears, the task manager replaces
        // its startup row, and the new tile picks the bounce up where it is
        // now. A bounce that stops finishes its fall first.
        property var bounces: ({})
        property int bounceCount: 0
        property real bounceTime: 0
        property int nextTileId: 0
        readonly property int bounceRise: 280
        readonly property int bounceFall: 280
        function bouncePeriod(e) { return bounceRise + bounceFall + (e.launch ? 60 : 700) }
        function setBouncing(key, tileId, on, launch) {
            const now = Date.now()
            let e = bounces[key]
            if (on) {
                if (!e) {
                    e = {start: now, holders: {}, stopAt: -1, launch: launch}
                    bounces[key] = e
                    bounceCount++
                }
                e.holders[tileId] = true
                e.stopAt = -1
                e.launch = launch
            } else if (e) {
                delete e.holders[tileId]
                if (Object.keys(e.holders).length === 0 && e.stopAt < 0) {
                    const into = (now - e.start) % bouncePeriod(e)
                    e.stopAt = into >= bounceRise + bounceFall ? now : now - into + bounceRise + bounceFall
                }
            }
            bounceTime = now
        }
        function liftFor(key, time) {
            const e = bounces[key]
            if (!e) return 0
            const into = (time - e.start) % bouncePeriod(e)
            const height = Math.round(baseSize * 0.5)
            if (into < bounceRise) {
                const q = 1 - into / bounceRise
                return height * (1 - q * q)
            }
            if (into < bounceRise + bounceFall) {
                const q = (into - bounceRise) / bounceFall
                return height * (1 - q * q)
            }
            return 0
        }
        FrameAnimation {
            running: dock.bounceCount > 0
            onTriggered: {
                const now = Date.now()
                for (const key in dock.bounces) {
                    const e = dock.bounces[key]
                    if (e.stopAt >= 0 && now >= e.stopAt) {
                        delete dock.bounces[key]
                        dock.bounceCount--
                    }
                }
                dock.bounceTime = now
            }
        }
        property var contextMenu: null
        readonly property real hitMargin: 4
        readonly property bool pointerOverPlate: hover.hovered
            && hover.point.position.x >= plate.x - hitMargin
            && hover.point.position.x <= plate.x + plate.width + hitMargin
            && hover.point.position.y >= plate.y + slide.y - hitMargin
        property real amount: shown && !dragging && !settling && !dropping
            && (contextMenu !== null || hoveredTile !== null || pointerOverPlate) ? 1 : 0
        Behavior on amount { NumberAnimation { duration: 115; easing.type: Easing.OutCubic } }
        // Nothing magnified or moving: the row is on whole pixels.
        readonly property bool atRest: amount === 0 && !dragging && !settling && !dropping
        // The nearest place on a whole pixel of the screen, along the row and
        // across it. Across, a Dock on the left edge counts from its foot,
        // which the turn puts on the screen's edge.
        PixelRatio { id: pixelRatio }
        function wholePixels(at) { return Math.round(at * pixelRatio.value) / pixelRatio.value }
        function wholeDepth(at) { return edge === "left" ? height - wholePixels(height - at) : wholePixels(at) }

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

        function appIcon(icon) {
            void IconPlates.theme
            return DockConfig.iconPlates ? IconPlates.plated(icon) : IconPlates.plain(icon)
        }
        function separatorBefore(i) {
            return i === 1 || i === dividerSlot || i === count - endIcons
        }
        // The row at rest first, then the sizes: magnified, the row has one
        // width wherever the pointer is, so the plate opens once and only the
        // icons move on it.
        readonly property var metrics: {
            let positions = [], separators = [], baseline = 0
            const gapAt = dropping ? dropIndex + 1 : -1
            for (let i = 0; i < count; ++i) {
                // The landing gap goes after the first separator but before
                // the one that ends the task row.
                if (i === gapAt && i === dividerSlot) baseline += slot
                if (separatorBefore(i)) {
                    separators.push({before: i, x: baseline - gap / 2 + separatorGap / 2})
                    baseline += separatorGap
                }
                if (i === gapAt && i !== dividerSlot) baseline += slot
                positions.push(baseline)
                baseline += slot
            }
            const sizes = Magnify.iconSizes(positions.map(x => x + baseSize / 2), baseline - gap,
                                            baseSize, peakSize, range * slot, pointerX - width / 2, amount)
            // Each icon is moved by the growth of those before it.
            const shifts = [0]
            sizes.forEach((size, i) => shifts.push(shifts[i] + size - baseSize))
            return {
                positions: positions.map((x, i) => x + shifts[i]),
                sizes: sizes,
                separators: separators.map(line => line.x + shifts[line.before]),
                width: baseline - gap + shifts[count]
            }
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
        // The Dock's order: the apps kept in the Dock first, in their own
        // order, then the open apps that are not kept and the recent ones.
        // That second part keeps each app's place by its key: an app opened
        // from the recent apps takes over its recent icon's place, and one
        // that quits stays where it was as a recent app. slots[row] is a
        // task row's place; a recent app's place is in sideRecents, which
        // is changed one entry at a time so the other icons are kept.
        property var taskOrder: ({slots: [], pinnedRows: []})
        property var sideOrder: []
        ListModel { id: sideRecents }
        // Icons of the recent apps by key, read once by each icon.
        property var recentIcons: ({})
        function syncSideRecents(shown) {
            for (let i = sideRecents.count - 1; i >= 0; i--) {
                const key = sideRecents.get(i).key
                if (!shown.some(e => e.key === key)) sideRecents.remove(i)
            }
            shown.forEach((e, i) => {
                recentIcons[e.key] = e.icon
                let at = -1
                for (let j = i; j < sideRecents.count && at < 0; j++)
                    if (sideRecents.get(j).key === e.key) at = j
                if (at < 0) {
                    sideRecents.insert(i, {key: e.key, label: e.label, url: e.url, place: e.place})
                    return
                }
                if (at !== i) sideRecents.move(at, i, 1)
                const item = sideRecents.get(i)
                if (item.place !== e.place) sideRecents.setProperty(i, "place", e.place)
                if (item.label !== e.label) sideRecents.setProperty(i, "label", e.label)
                if (item.url !== e.url) sideRecents.setProperty(i, "url", e.url)
            })
        }
        // The apps after the divider are kept by the Dock itself, not only
        // from Plasma's recent-use history, which catches up later: an app
        // that quits becomes the newest recent app at once, and one that
        // opens takes the place of the oldest recent app at once, so the
        // count of icons never changes on the way.
        property var sideTasks: ({})
        property var appCache: ({})
        property var sessionRecent: []
        // Plasma can take the window of an app that has just started for a
        // hidden helper of it, such as Gwenview's for its importer. This
        // finds the app by the helper's key, so the app does not count as
        // closed while that window is open.
        function helpedApp(helper) {
            return Object.keys(appCache).filter(key => key && key !== helper && helper.startsWith(key))
                .sort((a, b) => b.length - a.length)[0] ?? ""
        }
        // They are saved as well, with the open apps first, so they are
        // still there after the Dock or the computer restarts.
        property bool recentLoaded: false
        function loadRecent() {
            recentLoaded = true
            sessionRecent = DockConfig.savedRecent().map(e => {
                const key = keyFor(e.url)
                appCache[key] = {key: key, label: e.label, icon: e.icon, url: e.url}
                return key
            })
        }
        function saveRecent(open) {
            const urls = open.map(o => {
                if (!o.info) return ""
                return o.info.hidden ? (appCache[helpedApp(o.key)]?.url ?? "") : o.info.url
            }).concat(sessionRecent.map(key => appCache[key]?.url ?? ""))
            DockConfig.saveRecent(DockConfig.showRecent ? urls.filter(url => url).slice(0, 20) : [])
        }
        function rebuildTaskOrder() {
            if (!recentLoaded) loadRecent()
            const pinnedRows = [], others = [], slots = [], kept = new Set()
            for (const url of tasks.launcherList) kept.add(keyFor(url))
            for (let r = 0; r < taskReader.count; r++) {
                const info = taskReader.objectAt(r)
                if (info && info.pinned) {
                    pinnedRows.push(r)
                    kept.add(info.key); kept.add(info.appKey)
                } else {
                    others.push({row: r, key: info ? (info.key || info.appKey || "task:" + r) : "task:" + r,
                                 info: info})
                }
            }
            const taskKeys = new Set(others.map(o => o.key))
            const tasksNow = {}
            for (const o of others) {
                if (o.info && !o.key.startsWith("task:"))
                    tasksNow[o.key] = {key: o.key, label: o.info.label, icon: o.info.icon, url: o.info.url,
                                       hidden: o.info.hidden}
            }
            const helped = new Set()
            for (const o of others) {
                if (!o.info || !o.info.hidden) continue
                const app = helpedApp(o.key), at = sideOrder.indexOf(app)
                if (!app) continue
                helped.add(app)
                if (at >= 0 && !sideOrder.includes(o.key)) sideOrder.splice(at + 1, 0, o.key)
            }
            let recentOrder = sessionRecent
            for (const key in sideTasks) {
                if (taskKeys.has(key) || helped.has(key)) continue
                const app = sideTasks[key].hidden ? helpedApp(key) : key
                if (!app) continue
                if (app === key) appCache[key] = sideTasks[key]
                else sideOrder = sideOrder.map(k => k === key ? app : k)
                recentOrder = [app].concat(recentOrder.filter(k => k !== app))
            }
            for (const key in tasksNow) appCache[key] = tasksNow[key]
            sessionRecent = recentOrder.slice(0, 20)
            sideTasks = tasksNow
            const fromHistory = {}
            for (const e of recentApps) fromHistory[e.key] = e
            const limit = Math.max(0, recentLimit - others.length)
            const recents = [], seen = new Set()
            for (const key of sessionRecent.concat(recentApps.map(e => e.key))) {
                if (recents.length >= limit) break
                if (!key || taskKeys.has(key) || helped.has(key) || kept.has(key) || seen.has(key)) continue
                const e = appCache[key] || fromHistory[key]
                if (!e) continue
                seen.add(key)
                recents.push(e)
            }
            const order = sideOrder.filter(key => taskKeys.has(key) || seen.has(key))
            for (const o of others) if (!order.includes(o.key)) order.push(o.key)
            for (const e of recents) if (!order.includes(e.key)) order.push(e.key)
            pinnedRows.forEach((row, place) => slots[row] = place)
            for (const o of others) slots[o.row] = pinnedRows.length + order.indexOf(o.key)
            const shown = recents.map(e => Object.assign({}, e, {place: pinnedRows.length + order.indexOf(e.key)}))
            sideOrder = order
            if (slots.join() !== taskOrder.slots.join() || pinnedRows.join() !== taskOrder.pinnedRows.join())
                taskOrder = {slots: slots, pinnedRows: pinnedRows}
            syncSideRecents(shown)
            saveRecent(others)
        }
        // The model row at a place among the kept apps.
        function pinnedRowAt(place) {
            const rows = taskOrder.pinnedRows
            return rows.length ? rows[Math.max(0, Math.min(rows.length - 1, place))] : 0
        }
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
            dropIndex = Math.max(0, Math.min(taskOrder.pinnedRows.length, Math.round(b / slot)))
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
            const target = pinnedRowAt(Math.max(0, Math.min(taskOrder.pinnedRows.length - 1, row < index ? index - 1 : index)))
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
            // The history, newest first; rebuildTaskOrder leaves out open and
            // kept apps and takes as many as there is room for.
            const list = [], seen = new Set()
            for (let i = 0; i < recentReader.count && list.length < 20; i++) {
                const info = recentReader.objectAt(i)
                if (!info || !info.key || seen.has(info.key)) continue
                seen.add(info.key)
                list.push({key: info.key, label: info.label, icon: info.icon, url: info.url})
            }
            if (list.map(x => x.key).join("|") !== recentApps.map(x => x.key).join("|"))
                recentApps = list
            rebuildTaskOrder()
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
                readonly property bool pinned: model.IsLauncher === true || model.HasLauncher === true
                readonly property string label: String(model.AppName || model.display || "")
                readonly property var icon: model.decoration
                readonly property string url: String(model.LauncherUrlWithoutIcon || model.LauncherUrl || "")
                readonly property bool hidden: DockConfig.isHiddenApp(url)
                onKeyChanged: { recentDelay.restart(); Qt.callLater(dock.rebuildTaskOrder) }
                onAppKeyChanged: recentDelay.restart()
                onPinnedChanged: Qt.callLater(dock.rebuildTaskOrder)
            }
            // At once, so the Dock never draws a frame with the app gone
            // and its recent icon not yet in its place.
            onObjectAdded: { recentDelay.restart(); dock.rebuildTaskOrder() }
            onObjectRemoved: { recentDelay.restart(); dock.rebuildTaskOrder() }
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
        onRecentAppsChanged: Qt.callLater(rebuildTaskOrder)
        Connections {
            target: DockConfig
            function onShowRecentChanged() { Qt.callLater(dock.rebuildTaskOrder) }
        }
        Connections {
            target: tasks
            function onLauncherListChanged() { recentDelay.restart(); Qt.callLater(dock.rebuildTaskOrder) }
            function onRowsMoved() { Qt.callLater(dock.rebuildTaskOrder) }
            function onModelReset() { Qt.callLater(dock.rebuildTaskOrder) }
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
        Downloads {
            id: downloads
            dock: dock
            tile: downloadsTile
        }
        EmptyTrash { id: emptyTrash }

        // ---- counts and progress on the icons -------------------------------
        LauncherBadges { id: badges }
        // Which apps may show a count is set where Plasma keeps it: System
        // Settings, Notifications.
        NotificationManager.Settings { id: notificationSettings }
        function badgeText(key) {
            const count = badges.entries[key]?.count ?? 0
            if (count <= 0 || !notificationSettings.badgesInTaskManager
                || notificationSettings.badgeBlacklistedApplications.some(app => app.toLowerCase() === key))
                return ""
            return count > 999 ? "999+" : String(count)
        }

        // ---- the windows of an app, in its menu -----------------------------
        FontMetrics {
            id: menuMetrics
            font: Kirigami.Theme.defaultFont
        }
        Component {
            id: windowItem
            Extras.MenuItem {}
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
            // Glass in the colours of the Plasma theme, with corners
            // concentric with the icons'.
            Rectangle {
                id: glass
                x: Math.floor(plate.x)
                y: Math.floor(plate.y)
                width: Math.ceil(plate.width)
                height: Math.ceil(plate.height)
                radius: dock.plateRadius
                Kirigami.Theme.colorSet: Kirigami.Theme.Window
                Kirigami.Theme.inherit: false
                color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g,
                               Kirigami.Theme.backgroundColor.b, DockConfig.glassOpacity / 100)
                WindowBlur {
                    anchors.fill: parent
                    radius: glass.radius
                }
                FrostedSheen {
                    radius: glass.radius
                    strength: DockConfig.glassHighlight / 100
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
                // Its extent along the row and toward the screen, once
                // turned upright.
                readonly property real across: dock.vertical ? height : width
                readonly property real depth: dock.vertical ? width : height
                readonly property real centerX: tile
                    ? Math.max(4 + across / 2, Math.min(dock.width - across / 2 - 4, tile.x + tile.width / 2)) : 0
                readonly property real centerY: tile ? Math.max(2 + depth / 2, tile.y - 6 - depth / 2) : 0
                x: centerX - width / 2
                y: centerY - height / 2
                transform: [UprightTurn { target: nameLabel }, UprightMirror { target: nameLabel }]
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
                label: i18n("Launchpad")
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
                    slotIndex: 1 + (dock.taskOrder.slots[index] ?? index)
                    appKey: dock.keyFor(model.LauncherUrlWithoutIcon || model.LauncherUrl || model.AppId)
                    canReorder: pinned
                    iconSource: dock.appIcon(model.decoration)
                    label: model.AppName || model.display || ""
                    running: model.IsWindow === true || model.IsGroupParent === true
                    active: model.IsActive === true
                    starting: model.IsStartup === true
                    attention: model.IsDemandingAttention === true
                    onActivate: (button, px, py) => {
                        if (button === Qt.RightButton) {
                            app.listWindows()
                            dock.openContextMenu(menu, app, px, py)
                        } else if (button === Qt.MiddleButton || model.IsLauncher === true) {
                            if (!app.running) app.bounceLaunch()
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
                        if (pinned && tasks.move(index, dock.pinnedRowAt(target))) tasks.syncLaunchers()
                    }
                    takesFiles: () => true
                    onUrlsDropped: urls => tasks.requestOpenUrls(taskIndex, urls)
                    // The app's windows, first in its menu as on macOS: the
                    // active one ticked, minimized ones with their icon.
                    property var windowItems: []
                    function windowIndexes() {
                        if (model.IsGroupParent === true)
                            return Array.from({length: tasks.rowCount(taskIndex)}, (_, i) => tasks.makeModelIndex(index, i))
                        return model.IsWindow === true ? [taskIndex] : []
                    }
                    function windowIds(at) { return tasks.data(at, TM.AbstractTasksModel.WinIdList) }
                    function listWindows() {
                        for (const item of windowItems) {
                            menu.removeMenuItem(item)
                            item.destroy()
                        }
                        windowItems = windowIndexes().map(at => {
                            const id = String(windowIds(at))
                            const title = tasks.data(at, Qt.DisplayRole) || app.label
                            const item = windowItem.createObject(menu, {
                                // A lone & would mark a shortcut letter.
                                text: menuMetrics.elidedText(title, Qt.ElideMiddle, 320).replace(/&/g, "&&"),
                                icon: tasks.data(at, TM.AbstractTasksModel.IsActive) === true ? "checkmark"
                                    : tasks.data(at, TM.AbstractTasksModel.IsMinimized) === true ? "window-minimize" : ""
                            })
                            // Found again by its id: windows may close meanwhile.
                            item.clicked.connect(() => {
                                const now = app.windowIndexes().find(other => String(app.windowIds(other)) === id)
                                if (now) tasks.requestActivate(now)
                            })
                            menu.addMenuItem(item, windowsEnd)
                            return item
                        })
                        showAll.visible = windowItems.length > 1 && DockConfig.canShowWindows()
                    }
                    Extras.Menu {
                        id: menu
                        onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(menu)
                        Component.onDestruction: dock.closeContextMenu(menu)
                        Extras.MenuItem { id: windowsEnd; separator: true; visible: app.windowItems.length > 0 }
                        Extras.MenuItem {
                            id: showAll
                            text: i18n("Show All Windows")
                            icon: "window-duplicate"
                            onClicked: DockConfig.showWindows([].concat(...app.windowIndexes().map(at => app.windowIds(at))))
                        }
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
                        Extras.MenuItem { text: app.model.IsGroupParent === true ? i18n("Close All Windows") : i18n("Close"); visible: app.running; onClicked: tasks.requestClose(app.taskIndex) }
                    }
                    // Where minimized windows fly to: the icon at rest, in the surface.
                    Timer {
                        id: publish
                        interval: 250
                        onTriggered: {
                            if (dock.amount < 0.01 && dock.shown) {
                                const r = app.mapToItem(null, Qt.rect(0, 0, app.width, app.height))
                                tasks.requestPublishDelegateGeometry(app.taskIndex, r, app)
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
                model: sideRecents
                delegate: Tile {
                    id: recentApp
                    required property var model
                    slotIndex: 1 + model.place
                    appKey: model.key
                    iconSource: dock.appIcon(dock.recentIcons[model.key])
                    label: model.label
                    onActivate: (button, px, py) => {
                        if (button === Qt.RightButton) {
                            dock.openContextMenu(recentPinMenu, recentApp, px, py)
                            return
                        }
                        let row = -1
                        for (let i = 0; i < recentReader.count && row < 0; i++) {
                            const entry = recentReader.objectAt(i)
                            if (entry && entry.key === recentApp.model.key) row = i
                        }
                        if (row >= 0) {
                            recentApp.bounceLaunch()
                            recentModel.trigger(row, "", null)
                        } else if (DockConfig.launchApp(recentApp.model.url)) {
                            recentApp.bounceLaunch()
                        }
                    }
                    Extras.Menu {
                        id: recentPinMenu
                        onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(recentPinMenu)
                        Component.onDestruction: dock.closeContextMenu(recentPinMenu)
                        Extras.MenuItem {
                            text: i18n("Add to Dock")
                            enabled: !!recentApp.model.url
                            onClicked: {
                                const url = dock.appLauncherUrl(recentApp.model.url)
                                if (url && !dock.pinnedLauncher(url)) tasks.requestAddLauncher(url)
                            }
                        }
                    }
                }
            }
            Tile {
                id: downloadsTile
                visible: DockConfig.showDownloads
                slotIndex: dock.count - 2
                iconSource: downloadsIcon.icon
                ThemeIcon { id: downloadsIcon; name: "folder-downloads"; size: dock.baseSize }
                // The open files are over the place of the name.
                label: downloads.opened ? "" : i18n("Downloads")
                onActivate: (button, px, py) => {
                    if (button === Qt.RightButton) {
                        dock.openContextMenu(downloadsMenu, downloadsTile, px, py)
                    } else {
                        launchpad.visible = false
                        downloads.toggle()
                    }
                }
                Extras.Menu {
                    id: downloadsMenu
                    onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(downloadsMenu)
                    Extras.MenuItem { text: i18n("Open in File Manager"); icon: "folder-open"; onClicked: downloads.openFolder() }
                    Extras.MenuItem { text: i18n("Remove from Dock"); onClicked: DockConfig.showDownloads = false }
                    Extras.MenuItem { text: i18n("Dock Settings…"); icon: "configure"; onClicked: DockConfig.openSettings() }
                }
            }
            Tile {
                id: trashTile
                slotIndex: dock.count - 1
                iconSource: trashIcon.icon
                ThemeIcon { id: trashIcon; name: Trash.full ? "user-trash-full" : "user-trash"; size: dock.baseSize }
                label: i18n("Trash")
                onActivate: (button, px, py) => {
                    if (button === Qt.RightButton) dock.openContextMenu(trashMenu, trashTile, px, py)
                    else DockConfig.openFile("trash:/", win)
                }
                // Files only, no links dragged out of a web page.
                takesFiles: urls => urls.every(url => String(url).startsWith("file:"))
                onUrlsDropped: urls => Trash.move(urls)
                Extras.Menu {
                    id: trashMenu
                    onStatusChanged: if (status === Extras.Menu.Closed) dock.closeContextMenu(trashMenu)
                    Extras.MenuItem { text: i18n("Open in File Manager"); icon: "folder-open"; onClicked: DockConfig.openFile("trash:/", win) }
                    Extras.MenuItem {
                        text: i18n("Empty Trash…")
                        icon: "trash-empty"
                        enabled: Trash.full
                        onClicked: {
                            launchpad.visible = false
                            downloads.close()
                            emptyTrash.ask()
                        }
                    }
                }
            }
        }

        // Undoes the Dock's turn (and mirror) for an icon or label: a
        // quarter turn back, then the mirror, about the item's centre.
        component UprightTurn: Rotation {
            required property Item target
            origin.x: target.width / 2
            origin.y: target.height / 2
            angle: dock.vertical ? -90 : 0
        }
        component UprightMirror: Scale {
            required property Item target
            origin.x: target.width / 2
            origin.y: target.height / 2
            yScale: dock.mirrored ? -1 : 1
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
            // Whether files, given by their URLs, may be dropped on the icon.
            property var takesFiles: () => false
            signal urlsDropped(var urls)
            readonly property real visualSize: dock.metrics.sizes[slotIndex] ?? dock.baseSize
            readonly property bool beingDragged: dock.dragTile === tile
            readonly property int positionedSlot: dock.positionedSlot(slotIndex)
            x: {
                if (beingDragged) return dock.dragCenter - visualSize / 2
                const at = (dock.width - dock.metrics.width) / 2 + (dock.metrics.positions[positionedSlot] ?? 0)
                return dock.atRest ? Math.round(at) : at
            }
            Behavior on x {
                enabled: !tile.beingDragged && (dock.dropping
                    || (tile.slotIndex > 0 && tile.slotIndex < dock.splitSlot && (dock.dragging || dock.settling)))
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }
            z: beingDragged ? 20 : 0
            width: visualSize
            height: visualSize + dock.footGap - 2
            y: dock.height - 2 - dock.plateMargin - height - (beingDragged ? 6 : 0)
            Behavior on y {
                enabled: dock.dragging || dock.settling
                NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
            }
            // ---- bounce -----------------------------------------------------
            // An app bounces while it starts, as on macOS: while the task
            // manager reports its startup, or for a few seconds after its
            // launcher is clicked, for apps that send no startup notice. An
            // open app that asks for attention bounces, with a rest between
            // bounces, until it gets it.
            property bool launching: false
            function bounceLaunch() {
                launching = true
                launchTimeout.restart()
            }
            Timer {
                id: launchTimeout
                interval: 3000
                onTriggered: tile.launching = false
            }
            onRunningChanged: if (running) launching = false
            readonly property bool bouncingLaunch: (starting || launching) && !running
            readonly property bool bouncing: bouncingLaunch || attention
            property string appKey: ""
            readonly property string bounceKey: appKey || "slot:" + slotIndex
            property int tileId: -1
            onBouncingChanged: if (tileId >= 0) dock.setBouncing(bounceKey, tileId, bouncing, bouncingLaunch)
            onBouncingLaunchChanged: if (tileId >= 0 && bouncing) dock.setBouncing(bounceKey, tileId, true, bouncingLaunch)
            Component.onCompleted: {
                tileId = dock.nextTileId++
                if (bouncing) dock.setBouncing(bounceKey, tileId, true, bouncingLaunch)
            }
            Component.onDestruction: if (bouncing) dock.setBouncing(bounceKey, tileId, false, false)
            readonly property real lift: dock.liftFor(bounceKey, dock.bounceTime)

            // Drawn anew at each size, not scaled, and on whole pixels of the
            // screen, so a magnified icon is as sharp as one at rest. It
            // grows from its foot; the icon inside is turned upright about
            // its own centre, so it stays over its slot.
            Item {
                id: picture
                readonly property real size: dock.wholePixels(tile.visualSize)
                width: size
                height: size
                x: dock.wholePixels(tile.x + (tile.width - size) / 2) - tile.x
                y: dock.wholeDepth(tile.y + tile.height - dock.footGap + 2 - tile.lift) - size - tile.y
                Kirigami.Icon {
                    id: tileIcon
                    anchors.fill: parent
                    source: tile.iconSource
                    roundToIconSize: false
                    transform: [UprightTurn { target: tileIcon }, UprightMirror { target: tileIcon }]
                    opacity: hit.pressed || filesOver.containsDrag ? 0.75 : 1

                    Rectangle {
                        id: badge
                        visible: badgeLabel.text !== ""
                        anchors.right: parent.right
                        anchors.top: parent.top
                        height: Math.max(13, Math.round(parent.height * 0.36))
                        width: Math.max(height, Math.ceil(badgeLabel.implicitWidth + height * 0.6))
                        radius: height / 2
                        color: "#ff3b30"
                        Text {
                            id: badgeLabel
                            anchors.centerIn: parent
                            text: dock.badgeText(tile.appKey)
                            color: "white"
                            font.family: Kirigami.Theme.defaultFont.family
                            font.pixelSize: Math.round(badge.height * 0.68)
                            renderType: Text.NativeRendering
                        }
                    }
                    Rectangle {
                        readonly property real progress: badges.entries[tile.appKey]?.progress ?? -1
                        visible: progress >= 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(parent.height * 0.1)
                        width: Math.round(parent.width * 0.8)
                        height: Math.max(5, Math.round(parent.height * 0.12))
                        radius: height / 2
                        color: Qt.rgba(0, 0, 0, 0.55)
                        border.color: Qt.rgba(1, 1, 1, 0.7)
                        Rectangle {
                            x: 1
                            y: 1
                            height: parent.height - 2
                            width: Math.max(height, (parent.width - 2) * parent.progress)
                            radius: height / 2
                            color: "white"
                        }
                    }
                }
            }
            Rectangle {
                width: 5
                height: 5
                radius: 2.5
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 1
                anchors.horizontalCenter: parent.horizontalCenter
                visible: DockConfig.showIndicators && (tile.running || tile.starting || tile.attention)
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
                onClicked: mouse => {
                    if (moved) return
                    // Another icon closes the open downloads.
                    if (tile !== downloadsTile) downloads.close()
                    tile.activate(mouse.button, mouse.x, mouse.y)
                }
            }
            // Files open with the app, or go to the Trash; app launchers fall
            // through to the Dock, which pins them.
            DropArea {
                id: filesOver
                anchors.fill: parent
                onEntered: drag => {
                    // Qt may say there are files and have none, when the
                    // desktop portal they come through does not work.
                    if (drag.urls.length === 0 || drag.urls.some(url => dock.isAppUrl(url)) || !tile.takesFiles(drag.urls))
                        drag.accepted = false
                }
                onDropped: drop => {
                    tile.urlsDropped(drop.urls)
                    drop.acceptProposedAction()
                }
            }
        }
    }
}
