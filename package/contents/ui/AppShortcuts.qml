// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// KXmlGui exports /<app>/<window>/actions/<name> as org.qtproject.Qt.QAction.
// Keep a bounded, in-memory snapshot per window, including successful empty results.
import QtQuick
import org.kde.kquickcontrols as KQC
import org.kde.plasma.workspace.dbus as DBus
import "safety.js" as Safety
import "sorting.js" as Sorting
import "chinese.js" as Chinese

Item {
    id: source
    visible: false

    property var cache: new Map()
    property bool chinese: false
    property string key: ""
    property var snapshot: null
    readonly property var entries: snapshot ? snapshot.entries : []
    readonly property string service: snapshot ? snapshot.service : ""
    readonly property string configurePath: snapshot ? snapshot.configurePath : ""
    readonly property bool ambiguous: snapshot ? snapshot.ambiguous : false
    readonly property bool loading: query.running
    property alias transport: query.send
    property bool failed: false
    property bool incomplete: false
    property string windowTitle: ""

    QueryQueue {
        id: query
        onFailed: reason => {
            console.warn("whatstheshortcut:", reason)
            source.failed = true
        }
    }

    KQC.KeySequenceItem { id: keyConv; visible: false }
    function keyText(code) {
        keyConv.keySequence = code
        return String(keyConv.keySequence)
    }

    function cancel() { query.stop() }

    function prune(liveKeys) {
        for (const k of cache.keys()) if (!liveKeys.has(k)) cache.delete(k)
    }

    function publish(service = "", entries = [], configurePath = "", ambiguous = false) {
        const result = { service, entries, configurePath, ambiguous }
        // A disappearing object must not hide the rest of the list, or turn a
        // partial response into a permanent cache hit. Preserve the last good snapshot.
        if (incomplete) {
            if (!snapshot) snapshot = result
            failed = true
            query.stop()
            return
        }
        cache.delete(key)
        if (cache.size >= 8) cache.delete(cache.keys().next().value)
        cache.set(key, result)
        snapshot = result
        query.stop()
    }

    function call(service, path, iface, member, args, done) {
        const msg = { service, path, iface, member }
        if (args) msg.arguments = args
        query.enqueue(msg, done)
    }

    function bus(member, name, done) {
        call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus",
             member, name ? [new DBus.string(name)] : null, done)
    }

    function load(windowKey, pid, title, force) {
        cancel()
        if (windowKey !== key || force || !snapshot) failed = false
        key = windowKey
        const cached = cache.get(key) || null
        if (snapshot !== cached) snapshot = cached
        if (!key || !pid) return
        if (snapshot && !force) {
            cache.delete(key)
            cache.set(key, snapshot)
            return
        }
        windowTitle = title
        incomplete = false
        query.start()
        bus("ListNames", "", names => {
            if (!Array.isArray(names)) { query.fail("ListNames failed"); return }
            const candidates = names.filter(n => n.startsWith("org.kde."))
            const direct = candidates.find(n => n.endsWith("-" + pid))
            if (direct) { source.readOwner(direct, pid); return }
            if (!candidates.length) { source.publish(); return }
            let pending = candidates.length, found = false, next = 0
            const probe = () => {
                if (found || next >= candidates.length || !query.running) return
                const n = candidates[next++]
                source.bus("GetConnectionUnixProcessID", n, owner => {
                    if (found) return
                    if (Number(owner) === pid) {
                        found = true
                        source.incomplete = false
                        source.readOwner(n, pid)
                        return
                    }
                    if (!owner) source.incomplete = true
                    if (--pending === 0) source.publish()
                    else probe()
                })
            }
            for (let i = 0; i < query.concurrency; ++i) probe()
        })
    }

    // Cache a unique connection, not a well-known name a different process could acquire.
    function readOwner(name, pid) {
        bus("GetNameOwner", name, owner => {
            if (!owner) { query.fail("Application disconnected"); return }
            source.bus("GetConnectionUnixProcessID", String(owner), actual => {
                if (Number(actual) !== pid) { query.fail("Application changed"); return }
                source.readService(String(owner))
            })
        })
    }

    function readService(service) {
        const windows = Object.create(null)
        let walking = 0
        const walk = (path, depth) => {
            walking++
            call(service, path, "org.freedesktop.DBus.Introspectable", "Introspect", null, xml => {
                if (!xml) {
                    source.incomplete = true
                    if (--walking === 0) source.pickWindow(service, windows)
                    return
                }
                if (xml.length > 1048576) { query.fail("Invalid introspection reply"); return }
                const kids = new Set()
                const re = /<node name="([a-zA-Z0-9_]+)"/g
                let m
                while ((m = re.exec(xml)) !== null) {
                    kids.add(m[1])
                    if (kids.size > query.budget) { query.fail("Too many children"); return }
                }
                if (path.endsWith("/actions")) {
                    windows[path.slice(0, -"/actions".length)] = kids
                } else if (depth < 4) {
                    for (const k of kids) {
                        if (!query.running) return
                        walk((path === "/" ? "" : path) + "/" + k, depth + 1)
                    }
                }
                if (--walking === 0) source.pickWindow(service, windows)
            })
        }
        walk("/", 0)
    }

    function pickWindow(service, windows) {
        const paths = Object.keys(windows).sort()
        if (!paths.length) { publish(); return }
        if (paths.length === 1) { readActions(service, paths[0], windows[paths[0]], false); return }
        const matches = []
        let pending = paths.length, missing = false
        for (const w of paths) {
            if (!query.running) return
            call(service, w, "org.freedesktop.DBus.Properties", "Get",
                 [new DBus.string("org.qtproject.Qt.QWidget"), new DBus.string("windowTitle")], t => {
                const title = String(t || "").replace("[*]", "").trim()
                if (!title) missing = true
                else if (source.windowTitle === title || source.windowTitle.startsWith(title + " — ")) matches.push(w)
                if (--pending > 0) return
                const chosen = matches.length === 1 ? matches[0] : paths[0]
                source.readActions(service, chosen, windows[chosen], missing || matches.length !== 1)
            })
        }
    }

    function readActions(service, windowPath, names, ambiguous) {
        if (!names.size) { publish(); return }
        const all = []
        let pending = names.size
        let configure = ""
        for (const n of names) {
            if (!query.running) return
            const path = windowPath + "/actions/" + n
            if (n === "options_configure_keybinding") configure = path
            call(service, path, "org.freedesktop.DBus.Properties", "GetAll",
                 [new DBus.string("org.qtproject.Qt.QAction")], props => {
                if (!props) { source.incomplete = true; props = {} }
                // The primary shortcut contains up to four successive chords, not alternatives.
                const chords = [].concat(...(query.unwrap(props.shortcut) || [])).filter(c => c).slice(0, 4)
                const text = String(query.unwrap(props.text) || "").replace(/&&/g, "\u0000")
                             .replace(/&/g, "").replace(/\u0000/g, "&")
                if (chords.length && text && query.unwrap(props.visible) !== false)
                    all.push({ service, path, originalName: text, name: source.chinese ? Chinese.appName(text) : text,
                               keys: [chords.map(source.keyText).join(", ")],
                               enabled: query.unwrap(props.enabled) !== false, blocked: Safety.isAppBlocked(n) })
                if (--pending === 0) {
                    all.sort((a, b) => Sorting.naturalCompare(a.name, b.name))
                    source.publish(service, all, configure, ambiguous)
                }
            })
        }
    }

    function trigger(service, path) {
        DBus.SessionBus.asyncCall({ service, path, iface: "org.qtproject.Qt.QAction", member: "trigger" },
            () => {}, () => console.warn("Application action failed:", path))
    }
}
