// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// What's the Shortcut? — one list of shortcuts: the desktop's (KGlobalAccel), plus those of
// the active application (KXmlGui apps, read over D-Bus) merged into that app's section,
// shown first, then the Essentials (essentials.js), then the desktop groups and finally
// the cheat sheets (cheatsheets.js): grouped, read-only references that are never run.
// Open it with the widget's own global shortcut (widget settings -> Keyboard Shortcuts).
// Opt in to run actions by click or Enter; right-click (or Menu key) to change a
// shortcut. A key bound twice, or an app key taken by a desktop shortcut, is flagged.
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import org.kde.taskmanager as TaskManager
import "essentials.js" as Essentials
import "chinese.js" as Chinese
import "cheatsheets.js" as Cheatsheets

PlasmoidItem {
    id: root

    // A pinned popup remains visible but does not scan other apps while unfocused.
    // For one opening only: unpinned at every opening (user's choice, 06/12: a pin remembered
    // from the last time was forgotten, and the popup then did not close on a click elsewhere).
    property bool pinned: false
    property bool allowExecution: false
    readonly property bool chinese: Chinese.simplified(Qt.uiLanguage || Qt.locale().name)
    // Cheat sheet JSON configured in the widget settings; empty uses the built-in list.
    readonly property string cheatsheetConfig: (Plasmoid.configuration && Plasmoid.configuration.cheatsheets) || ""
    hideOnWindowDeactivate: !pinned

    GlobalShortcuts {
        id: shortcuts
        chinese: root.chinese
        // Section titles for KWin's themes (see kwingroups.js).
        kwinTitles: ({
            switching:  i18n("Switch Between Windows"),
            desktops:   i18n("Virtual Desktops and Screens"),
            windows:    i18n("Windows"),
            tiling:     i18n("Tiling"),
            sendWindow: i18n("Move Window to Desktop or Screen"),
            overview:   i18n("Overview and Effects"),
            zoom:       i18n("Zoom and Pointer"),
            other:      i18n("Window Manager: Other")
        })
        launchLabel: app => i18nc("@item global shortcut that starts an app", "Launch %1", app)
    }

    AppShortcuts { id: appShortcuts; chinese: root.chinese }

    // ===== Which application was the user in? =====
    // Once our popup is open, the active window is no longer the user's application. So
    // the last active window that is not ours is remembered on every change, all along.
    // (TasksModel's LastActivated role is not enough: it is only set for windows activated
    // since the model was created.)
    property int lastPid: 0
    property string lastAppId: ""        // e.g. "org.kde.dolphin"
    property string lastAppName: ""      // e.g. "Dolphin"
    // Which window exactly (two Kate windows share one process, hence one pid).
    property string lastWindow: ""
    // Our own windows: plasmashell's popup is not a task; the test window never showed up
    // as the active task either, but is excluded anyway.
    readonly property var ownAppIds: ["org.kde.plasmashell", "org.kde.plasmawindowed", "plasmawindowed"]

    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupDisabled
        onActiveTaskChanged: { root.rememberActive(); root.runIfTargetActive() }
        // Filled about one second after creation: take the active window once it is there.
        // Afterwards, a window was opened or closed: forget the remembered one if it is gone.
        onCountChanged: {
            if (root.lastPid === 0) root.rememberActive()
            else root.forgetClosedWindow()
        }
    }
    // The remembered window was closed (e.g. "Close Window" on the last Kate window): KWin may
    // then activate no window at all, so nothing else would replace it, and its section would
    // stay at the top of the list with actions sent to a window that no longer exists.
    function forgetClosedWindow() {
        if (lastWindow === "" || taskOfWindow(lastWindow, lastPid)) return
        lastPid = 0
        lastAppId = ""
        lastAppName = ""
        lastWindow = ""
    }
    function rememberActive() {
        const idx = tasks.activeTask
        if (!idx || idx.row < 0) return       // invalid index: no active task
        const appId = String(tasks.data(idx, TaskManager.AbstractTasksModel.AppId) || "")
        if (ownAppIds.includes(appId)) return
        const pid = Number(tasks.data(idx, TaskManager.AbstractTasksModel.AppPid) || 0)
        if (!pid) return
        lastAppId = appId
        lastAppName = String(tasks.data(idx, TaskManager.AbstractTasksModel.AppName) || appId)
        lastPid = pid
        lastWindow = String(tasks.data(idx, TaskManager.AbstractTasksModel.WinIdList) || "")
    }
    function pruneCache() {
        if (!appShortcuts.cache.size) return
        const live = new Set()
        for (let row = 0; row < tasks.count; ++row) {
            const idx = tasks.index(row, 0)
            const pid = Number(tasks.data(idx, TaskManager.AbstractTasksModel.AppPid) || 0)
            const win = String(tasks.data(idx, TaskManager.AbstractTasksModel.WinIdList) || "")
            if (pid && win) live.add(pid + ":" + win)
        }
        appShortcuts.prune(live)
    }

    // Only task identity is tracked in the background. The popup has its own window:
    // root.Window is the panel, not the window whose activation we need here.
    readonly property string windowKey: lastPid && lastWindow ? lastPid + ":" + lastWindow : ""
    readonly property bool viewActive: expanded && !!fullRepresentationItem
        && fullRepresentationItem.visible && fullRepresentationItem.Window.active
    readonly property bool busy: settle.running || shortcuts.loading || appShortcuts.loading
    property bool scrollPending: false
    function load(force) {
        if (!viewActive) return
        settle.stop()
        pruneCache()
        const idx = windowKey ? taskOfWindow(lastWindow, lastPid) : null
        if (windowKey && !idx) { forgetClosedWindow(); return }
        const title = idx ? String(tasks.data(idx, Qt.DisplayRole) || "") : ""
        shortcuts.load(force)
        appShortcuts.load(idx ? windowKey : "", idx ? lastPid : 0, title, force)
    }
    Timer {
        id: settle
        interval: 160
        onTriggered: root.load(false)
    }
    onViewActiveChanged: {
        if (viewActive) settle.restart()
        else {
            settle.stop()
            shortcuts.cancel()
            appShortcuts.cancel()
        }
    }
    onWindowKeyChanged: {
        if (!viewActive) return
        appShortcuts.cancel()
        scrollPending = true
        settle.restart()
    }
    // Not when the popup comes back by itself after a window action (see runLater).
    onExpandedChanged: {
        if (root.reopening) return
        toggles++
        if (root.expanded) {
            pinned = false
            allowExecution = false
            scrollPending = true
            if (pending) dropPending("popup reopened")
        }
    }

    // ===== Actions =====
    // An action runs once the popup is closed, so it acts on the window as the user left
    // it, not while our popup still has focus. Pinned: the popup stays open (user's choice),
    // except for actions on the active window (safety.js, pinnedBehaviour): the pinned popup
    // IS the active window, so it hides first, then comes back ("reopen") — or not ("hide":
    // a menu or a mouse move would be cancelled by the popup taking the focus back).
    property var pending: null
    property bool reopenAfter: false
    property bool reopening: false
    // Opened/closed by anything but the reopen below; compared before reopening, so that a
    // popup closed (or opened) by the user meanwhile is left as the user put it.
    property int toggles: 0
    property int togglesAtRun: 0
    // Window actions (maximize, close, tile…) act on KWin's active window. When the popup
    // closes, KWin gives the focus back to a window of the screen under the mouse, which is
    // not always the user's window (seen 06/12: Kate selected on screen 2, popup on screen 1,
    // "Minimize Window" minimized the Kate of screen 1). So the remembered window is made
    // active first, and the action waits until KWin says it is.
    property bool pendingWindowAction: false
    property string waitingFor: ""       // WinIdList of the window being activated, "" = none
    // The user's window, taken at the click: lastWindow follows the active window, and KWin
    // activates another one as soon as the popup closes (that is the very bug).
    property string targetWindow: ""
    property int targetPid: 0
    function runLater(fn, behaviour) {
        pending = fn
        const windowAction = behaviour === "reopen" || behaviour === "hide"
        pendingWindowAction = windowAction
        targetWindow = lastWindow
        targetPid = lastPid
        waitingFor = ""                  // a new click replaces an action still waiting
        activationTimeout.stop()
        reopenAfter = root.pinned && behaviour === "reopen"
        if (!root.pinned || windowAction) root.expanded = false
        togglesAtRun = toggles
        runTimer.restart()
    }
    function taskOfWindow(winIds, pid) {
        for (let row = 0; row < tasks.count; ++row) {
            const idx = tasks.index(row, 0)
            if (String(tasks.data(idx, TaskManager.AbstractTasksModel.WinIdList) || "") === winIds
                && Number(tasks.data(idx, TaskManager.AbstractTasksModel.AppPid)) === pid)
                return idx
        }
        return null
    }
    function activeWindow() {
        const idx = tasks.activeTask
        return idx && idx.row >= 0 ? String(tasks.data(idx, TaskManager.AbstractTasksModel.WinIdList) || "") : ""
    }
    function runPending() {
        if (pendingWindowAction && (!targetWindow || activeWindow() !== targetWindow
            || !taskOfWindow(targetWindow, targetPid))) {
            dropPending("target window not confirmed")
            return
        }
        waitingFor = ""
        activationTimeout.stop()
        if (pending) { const fn = pending; pending = null; fn() }
        if (reopenAfter) { reopenAfter = false; reopenTimer.restart() }
    }
    // Nothing is run, but a pinned popup still comes back: it must not seem to vanish.
    function dropPending(why) {
        console.warn("What's the Shortcut?: window action not run:", why)
        runTimer.stop()
        waitingFor = ""
        activationTimeout.stop()
        pending = null
        if (reopenAfter) { reopenAfter = false; reopenTimer.restart() }
    }
    // A window the user can see: not minimized, on the current virtual desktop. Activating
    // any other one would switch desktop or unminimize it, to act on a window out of sight
    // (e.g. "Close Window" opened from an empty desktop).
    function isVisibleWindow(idx) {
        if (tasks.data(idx, TaskManager.AbstractTasksModel.IsMinimized)) return false
        if (tasks.data(idx, TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops)) return true
        const onDesktops = tasks.data(idx, TaskManager.AbstractTasksModel.VirtualDesktops) || []
        for (let i = 0; i < onDesktops.length; ++i)
            if (String(onDesktops[i]) === String(desktops.currentDesktop)) return true
        return false
    }
    // Called on every change of the active window: runs the waiting action once its
    // window is active.
    function runIfTargetActive() {
        if (waitingFor !== "" && activeWindow() === waitingFor) runPending()
    }
    Timer {
        id: runTimer
        interval: 250
        onTriggered: {
            if (!root.pendingWindowAction) { root.runPending(); return }
            if (!root.targetWindow) { root.dropPending("no target window"); return }
            const idx = root.taskOfWindow(root.targetWindow, root.targetPid)
            // The window is gone: better do nothing than act on another one.
            if (!idx) { root.dropPending("the window is closed"); return }
            if (!root.isVisibleWindow(idx)) { root.dropPending("the window is minimized or on another desktop"); return }
            if (root.activeWindow() === root.targetWindow) { root.runPending(); return }
            root.waitingFor = root.targetWindow
            activationTimeout.restart()
            tasks.requestActivate(idx)
        }
    }
    Timer {
        id: activationTimeout
        interval: 500
        onTriggered: if (root.waitingFor !== "") root.dropPending("the window could not be activated")
    }
    Timer {
        id: reopenTimer
        interval: 300              // let KWin finish the action on the user's window
        onTriggered: {
            if (!root.pinned || root.toggles !== root.togglesAtRun) return
            root.forgetClosedWindow()
            root.reopening = true  // keep the search text and the scroll position
            root.expanded = true
            root.reopening = false
            if (root.lastWindow !== root.targetWindow) root.scrollPending = true
        }
    }

    // Opens System Settings > Shortcuts on the component (kcm_keys selects the component
    // whose unique name is given as argument; checked in plasma-desktop kcms/keys/kcm_keys.cpp).
    function changeDesktopShortcut(component) {
        if (!root.pinned) root.expanded = false
        KCMUtils.KCMLauncher.openSystemSettings("kcm_keys", [component])
    }

    fullRepresentation: PlasmaExtras.Representation {
        id: full
        collapseMarginsHint: true
        Layout.preferredWidth: Kirigami.Units.gridUnit * 34
        // At most 80 % of the screen: 36 grid units do not fit a 768 px screen at 125 %.
        Layout.preferredHeight: Math.min(Kirigami.Units.gridUnit * 36, Screen.desktopAvailableHeight * 0.8)
        Layout.minimumWidth: Kirigami.Units.gridUnit * 22
        Layout.minimumHeight: Kirigami.Units.gridUnit * 18

        property int conflictCount: 0
        // Title of the active application's section, "" when it has no shortcut at all.
        property string appSection: ""
        property string cheatsheetError: ""
        property var rows: []
        property var matches: []
        property bool dirty: true

        // A row's identity, to find the selected action again after a rebuild (the section
        // is part of it: an Essentials row repeats a row found further down).
        function rowKey(i) {
            if (i < 0 || i >= shown.count) return ""
            const e = shown.get(i)
            return e.kind + "|" + e.section + "|" + e.path + "|" + e.actionId
        }

        // Both sources are already sorted. Merge their sections once per data change,
        // not once per keystroke. Keep Essentials separate so searches never duplicate hits.
        function rebuild() {
            const conflictWord = i18nc("@info search keyword", "conflict").toLowerCase()
            const displayKeys = e => (root.chinese ? e.keys.map(Chinese.keyText) : e.keys).join("\n")
            const searchable = (e, section, app, keys, conflict) => (e.name + " " + section + " " + app
                + " " + keys + (root.chinese ? " " + (e.originalName || "") + " " + e.keys.join(" ") : "")
                + (conflict ? " " + conflictWord + " conflict" : "")).toLowerCase()

            // The active app's section: the one of its desktop shortcuts if it has some
            // (KGlobalAccel component "<appId>.desktop", e.g. "Launch Dolphin"), else a
            // section named after the app.
            const appComponent = root.lastAppId ? root.lastAppId + ".desktop" : ""
            const own = shortcuts.entries.find(e => e.component === appComponent)
            const hasApp = appShortcuts.entries.length > 0 || !!own
            const appTitle = hasApp ? (own ? own.section : root.lastAppName) : ""
            const essentialsTitle = i18nc("@title section of the most useful desktop shortcuts", "Essentials")

            // Desktop keys, to spot app keys that never reach the app: the desktop
            // shortcut is caught first.
            const globalByKey = Object.create(null)
            for (const e of shortcuts.entries) {
                for (const k of e.keys) {
                    const names = globalByKey[k] || (globalByKey[k] = [])
                    if (names.length < 8) names.push(e.name)
                    else if (names.length === 8) names.push("…")
                }
            }

            // Why a row cannot be run from the list ("" = it can). The key always works.
            const irreversible = i18n("Press its key to use it. It cannot be run from here: its effect cannot be undone.")
            const onSelection = i18n("Press its key in the window to use it. It cannot be run from here: it acts on what is selected there, which cannot be seen from here.")
            const severalWindows = i18n("Several %1 windows are open: press the key in the window you want.", root.lastAppName)
            const unavailable = i18n("Not available right now in %1.", root.lastAppName)

            const first = [], essentials = [], rest = []
            let count = shortcuts.conflictCount
            for (const e of shortcuts.entries) {
                const inApp = !!own && e.component === appComponent
                const keysText = displayKeys(e)
                const row = { kind: "desktop",
                              section: inApp ? appTitle : e.section, name: e.name,
                               keysText,
                               conflictTip: e.conflicts.length ? i18n("Same key as: %1", e.conflicts.join(", ")) : "",
                               hay: searchable(e, e.section, e.componentName, keysText, e.conflicts.length),
                               path: e.path, actionId: e.action,
                              component: e.component, service: "",
                              blockedTip: e.blocked ? irreversible : "",
                              pinnedBehaviour: e.pinnedBehaviour }
                if (inApp) first.push(row)
                else rest.push(row)
                // Essentials: the same row again, at the top (a summary, hence a copy).
                const order = Essentials.essentialIndex(e.component, e.action)
                if (order >= 0)
                    essentials[order] = Object.assign({}, row, { essential: true, section: essentialsTitle })
            }
            for (const e of appShortcuts.entries) {
                const takenBy = [].concat(...e.keys.map(k => globalByKey[k] || []))
                const keysText = displayKeys(e)
                if (takenBy.length) count++
                first.push({ kind: "app", section: appTitle, name: e.name,
                             keysText,
                             conflictTip: takenBy.length ? i18n("Taken by the desktop shortcut: %1", takenBy.join(", ")) : "",
                             hay: searchable(e, appTitle, root.lastAppName, keysText, takenBy.length), path: e.path, actionId: "",
                            component: "", service: e.service,
                            blockedTip: e.blocked ? onSelection
                                      : appShortcuts.ambiguous ? severalWindows
                                      : !e.enabled ? unavailable : "",
                            // Triggered over D-Bus in the app: the focus does not matter.
                            pinnedBehaviour: "none" })
            }
            // Cheat sheets: lookup-only rows, grouped by configured sections. They do not
            // take part in conflict detection: their keys only act inside their application.
            const sheets = Cheatsheets.parse(root.cheatsheetConfig, root.chinese)
            cheatsheetError = sheets.error
            const sheetTip = i18n("Cheat sheet entry: press its key in the application. It cannot be run from here.")
            for (const s of sheets.entries) {
                const keysText = root.chinese ? s.keys.map(Chinese.keyText).join("\n") : s.keys.join("\n")
                const hay = [s.name, s.originalName, s.app, s.group, s.groupOriginal,
                             s.section, s.keys.join(" "), keysText].join(" ").toLowerCase()
                rest.push({ kind: "sheet", section: s.section, name: s.name,
                            keysText,
                            conflictTip: "", hay,
                            path: "", actionId: s.id,
                            component: "", service: "",
                            blockedTip: sheetTip,
                            pinnedBehaviour: "none" })
            }
            rows = first.concat(essentials.filter(e => e), rest)
            conflictCount = count
            appSection = appTitle
            dirty = false
            refilter(searchDelay.running)
        }

        function refilter(fromSearch) {
            searchDelay.stop()
            const selectedKey = fromSearch ? "" : rowKey(list.currentIndex)
            const words = search.text.toLowerCase().split(/\s+/).filter(w => w)
            const next = words.length ? rows.filter(r => !r.essential && words.every(w => r.hay.includes(w))) : rows
            // Replacing the whole model makes ListView construct all visible delegates
            // synchronously on selection. Update changed slots and resize only the tail.
            const shared = Math.min(next.length, shown.count)
            for (let i = 0; i < shared; ++i)
                if (matches[i] !== next[i]) shown.set(i, next[i])
            if (shared < shown.count) shown.remove(shared, shown.count - shared)
            if (shared < next.length) shown.append(next.slice(shared))
            matches = next
            let selected = -1
            if (!fromSearch && selectedKey !== "")
                for (let i = 0; i < shown.count && selected < 0; ++i)
                    if (rowKey(i) === selectedKey) selected = i
            list.currentIndex = selected >= 0 ? selected : shown.count > 0 ? 0 : -1
        }

        Timer {
            id: searchDelay
            interval: 70
            onTriggered: full.refilter(true)
        }

        function acceptSearch() {
            if (searchDelay.running) refilter(true)
            if (search.text.trim() !== "") run(0)
        }

        // Once both sources have answered after opening: back to the top (the active app's
        // section is there), whatever moved while the rows arrived.
        function sync() {
            if (!root.viewActive || settle.running || appShortcuts.key !== root.windowKey) return
            if (dirty) rebuild()
            if (!root.scrollPending || root.busy) return
            root.scrollPending = false
            if (search.text === "" && shown.count > 0)
                Qt.callLater(list.showIndex, 0)   // after the view has laid out the new rows
        }

        Connections {
            target: shortcuts
            function onEntriesChanged() { full.dirty = true; Qt.callLater(full.sync) }
        }
        Connections {
            target: appShortcuts
            function onSnapshotChanged() { full.dirty = true; Qt.callLater(full.sync) }
            function onKeyChanged() { full.dirty = true; Qt.callLater(full.sync) }
        }
        Connections {
            target: root
            function onBusyChanged() { Qt.callLater(full.sync) }
            function onViewActiveChanged() { if (root.viewActive) Qt.callLater(full.sync) }
            function onCheatsheetConfigChanged() { full.dirty = true; Qt.callLater(full.sync) }
            function onExpandedChanged() {
                if (!root.expanded) return
                if (!root.reopening) search.text = ""
                search.forceActiveFocus()
            }
        }

        function run(i) {
            if (!root.allowExecution || !root.viewActive || root.busy || dirty || searchDelay.running
                || appShortcuts.key !== root.windowKey || i < 0 || i >= shown.count) return
            const e = shown.get(i)
            if (e.kind !== "desktop" && e.kind !== "app") return   // cheat sheets are lookup-only
            if (e.blockedTip !== "") return       // the row's tooltip says why
            const kind = e.kind, path = e.path, actionId = e.actionId, service = e.service
            if (kind === "app" && (appShortcuts.failed || !service || appShortcuts.ambiguous)) return
            if (kind === "desktop" && shortcuts.error) return
            if (e.pinnedBehaviour !== "none" && !root.windowKey) return
            root.runLater(() => {
                if (!root.allowExecution) return
                if (kind === "app") {
                    if (root.taskOfWindow(root.targetWindow, root.targetPid)) appShortcuts.trigger(service, path)
                } else shortcuts.invoke(path, actionId)
            }, e.pinnedBehaviour)
        }

        header: PlasmaExtras.PlasmoidHeading {
            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing
                PlasmaExtras.SearchField {
                    id: search
                    Layout.fillWidth: true
                    placeholderText: i18n("Search actions and keys…")
                    onTextChanged: searchDelay.restart()
                    // Enter runs the first result, the highlighted one (defaultIndex). Not
                    // currentIndex: hovering the list moves it, without a highlight while the
                    // focus is here. An empty search runs nothing.
                    Keys.onDownPressed: {
                        if (searchDelay.running) full.refilter(true)
                        list.focusList()
                    }
                    Keys.onReturnPressed: full.acceptSearch()
                    Keys.onEnterPressed: full.acceptSearch()
                }
                // Click: show only the conflicting shortcuts (fills the search with the keyword).
                PlasmaComponents.ToolButton {
                    visible: full.conflictCount > 0
                    icon.name: "dialog-warning"
                    text: i18np("%1 conflict", "%1 conflicts", full.conflictCount)
                    onClicked: search.text = i18nc("@info search keyword", "conflict")
                    PlasmaComponents.ToolTip.text: i18n("Keys bound to more than one action. Click to list them.")
                    PlasmaComponents.ToolTip.visible: hovered
                }
                // How many rows match, only while searching.
                PlasmaComponents.Label {
                    visible: search.text !== ""
                    text: i18np("%1 result", "%1 results", shown.count)
                    opacity: 0.7
                }
                PlasmaComponents.ToolButton {
                    enabled: root.viewActive && !root.busy
                    icon.name: "view-refresh"
                    text: i18n("Refresh shortcuts")
                    display: PlasmaComponents.AbstractButton.IconOnly
                    onClicked: root.load(true)
                    PlasmaComponents.ToolTip.text: text
                    PlasmaComponents.ToolTip.visible: hovered
                }
                PlasmaComponents.ToolButton {
                    checkable: true
                    checked: root.allowExecution
                    icon.name: "media-playback-start"
                    text: i18n("Allow running actions by click or Enter until closed")
                    display: PlasmaComponents.AbstractButton.IconOnly
                    onToggled: root.allowExecution = checked
                    PlasmaComponents.ToolTip.text: text
                    PlasmaComponents.ToolTip.visible: hovered
                }
                PlasmaComponents.ToolButton {
                    checkable: true
                    checked: root.pinned
                    icon.name: "window-pin"
                    display: PlasmaComponents.AbstractButton.IconOnly
                    text: i18nc("@info:tooltip", "Keep Open")
                    onToggled: root.pinned = checked
                    Keys.onReturnPressed: animateClick()
                    Keys.onEnterPressed: animateClick()
                    PlasmaComponents.ToolTip.text: text
                    PlasmaComponents.ToolTip.visible: hovered
                }
            }
        }

        contentItem: ColumnLayout {
            spacing: 0

            ListModel { id: shown }

            // A native menu (its own window, like the desktop's right-click menu), not
            // PlasmaComponents.Menu: that one is drawn inside the popup, so it stayed open
            // when the popup closed (and showed up again with it), and left an empty strip
            // under its single item (both seen 06/12).
            PlasmaExtras.Menu {
                id: rowMenu
                onStatusChanged: if (status === PlasmaExtras.Menu.Closed) list.menuIndex = -1
                property bool forApp: false
                property string component
                // Copied when the menu opens: if the active app changes before the click
                // (pinned popup), the dialog must still be the one of the row's app.
                property string service
                property string configurePath
                property string windowKey
                PlasmaExtras.MenuItem {
                    icon: "configure-shortcuts"
                    text: i18n("Change Shortcut…")
                    // App row: the app's own "Configure Keyboard Shortcuts…" dialog (if any).
                    enabled: !rowMenu.forApp || rowMenu.configurePath !== ""
                    onClicked: {
                        if (rowMenu.forApp) {
                            const service = rowMenu.service, path = rowMenu.configurePath
                            if (rowMenu.windowKey !== root.windowKey || !path) return
                            root.runLater(() => {
                                if (root.taskOfWindow(root.targetWindow, root.targetPid)) appShortcuts.trigger(service, path)
                            })
                        } else {
                            root.changeDesktopShortcut(rowMenu.component)
                        }
                    }
                }
            }

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                type: Kirigami.MessageType.Warning
                visible: !root.busy && (appShortcuts.failed || shortcuts.error !== "")
                text: i18n("Some shortcuts could not be read. Refresh to try again.")
            }

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                type: Kirigami.MessageType.Warning
                visible: !root.busy && full.cheatsheetError !== ""
                text: i18n("Cheat sheet configuration is invalid: %1", full.cheatsheetError)
            }

            ShortcutList {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: shown
                loading: root.busy
                activeSection: full.appSection
                defaultIndex: root.allowExecution && search.activeFocus && search.text !== "" && shown.count > 0 ? 0 : -1
                emptyIcon: shortcuts.error ? "dialog-error" : "search"
                emptyText: shortcuts.error ? i18n("Could not read the shortcuts")
                                           : i18n("No matching shortcut")
                emptyExplanation: shortcuts.error
                onActivated: i => full.run(i)
                onMenuRequested: (i, from, at) => {
                    if (!root.viewActive || full.dirty || searchDelay.running || i < 0 || i >= shown.count) return
                    const e = shown.get(i)
                    if (e.kind !== "desktop" && e.kind !== "app") return   // no shortcut to change
                    rowMenu.forApp = e.kind === "app"
                    rowMenu.windowKey = root.windowKey
                    rowMenu.component = e.component
                    rowMenu.service = appShortcuts.service
                    rowMenu.configurePath = (appShortcuts.key === root.windowKey && !appShortcuts.ambiguous
                                             && !appShortcuts.failed) ? appShortcuts.configurePath : ""
                    rowMenu.visualParent = from
                    list.menuIndex = i
                    rowMenu.open(at.x, at.y)
                }
                onLeaveUp: search.forceActiveFocus()
                onTyped: t => { search.forceActiveFocus(); search.insert(search.cursorPosition, t) }
            }
        }
    }
}
