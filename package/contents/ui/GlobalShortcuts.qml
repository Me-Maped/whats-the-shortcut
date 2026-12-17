// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Desktop-wide shortcuts, read from KGlobalAccel over D-Bus (read-only, except invoke()).
//
// org.kde.kglobalaccel /kglobalaccel  org.kde.KGlobalAccel.allComponents() -> ao
// <component path>  org.kde.kglobalaccel.Component.allShortcutInfos() -> a(ssssssaiai):
//   (actionUnique, actionFriendly, componentUnique, componentFriendly,
//    contextUnique, contextFriendly, keys, defaultKeys)
// Each int in `keys` is one whole alternative shortcut (Qt key | modifiers).
import QtQuick
import org.kde.kquickcontrols as KQC
import org.kde.plasma.workspace.dbus as DBus
import "kwingroups.js" as KWinGroups
import "safety.js" as Safety
import "sorting.js" as Sorting
import "chinese.js" as Chinese

Item {
    id: source
    visible: false

    // [{ path, component, componentName, section, rank, action, name, keys: ["Meta+Tab", …],
    // conflicts, blocked, pinnedBehaviour }], only actions with keys, sorted by rank, then
    // section, then name. `path` is the D-Bus object path from allComponents(): it is
    // NOT "/component/" + the component's unique name (dots become "_": org.kde.dolphin.desktop
    // -> org_kde_dolphin_desktop).
    property var entries: []
    property bool chinese: false

    // Titles of KWin's themes (keys: KWinGroups.ORDER), given translated by main.qml.
    // A missing title falls back to the theme key, so this item also works on its own.
    property var kwinTitles: ({})
    // Label of an app's "_launch" action, given translated by main.qml ("Launch %1").
    property var launchLabel: app => app
    readonly property bool loading: query.running
    property alias transport: query.send
    property bool cached: false
    property string error: ""

    QueryQueue {
        id: query
        concurrency: 4
        budget: 512
        onFailed: reason => {
            console.warn("whatstheshortcut:", reason)
            source.error = i18n("The KGlobalAccel service did not answer.")
        }
    }

    // Qt key int -> readable text. Shortcut.nativeText returns "" for an int; this item does not.
    KQC.KeySequenceItem { id: keyConv; visible: false }
    function keyText(code) {
        keyConv.keySequence = code
        return String(keyConv.keySequence)
    }

    function cancel() { query.stop() }

    function load(force) {
        if (loading || (cached && !force)) return
        error = ""
        query.start()
        query.enqueue({ service: "org.kde.kglobalaccel", path: "/kglobalaccel",
                        iface: "org.kde.KGlobalAccel", member: "allComponents" }, paths => {
            if (!Array.isArray(paths)) { query.fail("allComponents failed"); return }
            if (paths.length === 0) { publish([]); return }
            const all = []
            let pending = paths.length, incomplete = false
            for (const p of paths) {
                if (!query.running) break
                query.enqueue({ service: "org.kde.kglobalaccel", path: String(p),
                                iface: "org.kde.kglobalaccel.Component", member: "allShortcutInfos" }, infos => {
                    if (!Array.isArray(infos)) { incomplete = true; infos = [] }
                    for (const i of infos) {
                        if (all.length >= 4096) { query.fail("Too many shortcuts"); return }
                        const keys = (i[6] || []).filter(k => k).map(keyText).filter(t => t)
                        if (!keys.length) continue
                        const action = String(i[0]), component = String(i[2])
                        const componentName = String(i[3] || i[2])
                        const group = component === "kwin" ? KWinGroups.groupOf(action) : ""
                        const originalName = String(i[1] || i[0])
                        let name = source.chinese ? Chinese.desktopName(component, action, originalName) : originalName
                        if (action === "_launch" && name === componentName) name = source.launchLabel(name)
                        all.push({ path: String(p), component, componentName,
                                   section: group ? source.kwinTitles[group] || group : componentName,
                                   rank: group ? KWinGroups.ORDER.indexOf(group) : 100,
                                   action, name, originalName, keys, conflicts: [],
                                   blocked: Safety.isBlocked(component, action),
                                   pinnedBehaviour: Safety.pinnedBehaviour(component, action, group) })
                    }
                    if (--pending === 0) {
                        if (!incomplete || !source.cached) source.publish(all, incomplete)
                        else query.fail("Incomplete desktop shortcuts")
                    }
                })
            }
        })
    }

    function publish(all, incomplete = false) {
        all.sort((a, b) => a.rank - b.rank || a.section.localeCompare(b.section)
                           || Sorting.naturalCompare(a.name, b.name))
        markConflicts(all)
        cached = !incomplete
        entries = all
        if (incomplete) query.fail("Incomplete desktop shortcuts")
        else query.stop()
    }

    // Fills each entry's `conflicts` with the other actions bound to one of its keys,
    // as "Action (Component)" strings. Sets conflictCount = number of keys used twice or more
    // (main.qml adds one per application action whose key a desktop shortcut takes).
    property int conflictCount: 0
    function markConflicts(list) {
        const byKey = Object.create(null)
        for (const e of list)
            for (const k of e.keys) (byKey[k] = byKey[k] || []).push(e)
        let count = 0
        for (const k in byKey) {
            const users = byKey[k]
            if (users.length < 2) continue
            count++
            // Bound both the work and the size of the tooltip for a crowded key.
            const labels = new Map()
            for (const o of users) {
                const label = o.name + " (" + o.componentName + ")"
                labels.set(label, (labels.get(label) || 0) + 1)
                if (labels.size > 9) break
            }
            for (const e of users) {
                const own = e.name + " (" + e.componentName + ")"
                for (const label of labels.keys()) {
                    if ((label === own && labels.get(label) === 1) || e.conflicts.includes(label)) continue
                    if (e.conflicts.length >= 8) {
                        if (e.conflicts.length === 8) e.conflicts.push("…")
                        break
                    }
                    e.conflicts.push(label)
                }
            }
        }
        conflictCount = count
    }

    // Runs the action, as if its shortcut had been pressed.
    function invoke(path, action) {
        DBus.SessionBus.asyncCall({ service: "org.kde.kglobalaccel", path: path,
            iface: "org.kde.kglobalaccel.Component", member: "invokeShortcut",
            arguments: [new DBus.string(action)] }, () => {}, () => console.warn("Shortcut failed:", action))
    }
}
