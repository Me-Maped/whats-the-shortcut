// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtTest
import "../package/contents/ui" as UI

TestCase {
    id: test
    name: "ShortcutQueries"
    property var calls: []
    function record(msg, ok, bad) { calls.push({ msg, ok, bad }) }
    function reply(member, value) {
        verify(calls.length > 0, "Expected " + member)
        const call = calls.shift()
        compare(call.msg.member, member)
        call.ok({ value })
    }
    function init() { calls = [] }

    Component { id: queue; UI.QueryQueue { concurrency: 2; send: test.record } }
    Component { id: app; UI.AppShortcuts { transport: test.record } }
    Component { id: desktop; UI.GlobalShortcuts { transport: test.record } }

    function test_limitAcrossCancellation() {
        const q = createTemporaryObject(queue, test)
        const seen = []
        q.start()
        for (let i = 0; i < 300; ++i) q.enqueue({ member: "old" }, v => seen.push(v))
        compare(calls.length, 2)
        q.stop()
        q.start()
        q.enqueue({ member: "new" }, v => seen.push(v))
        compare(calls.length, 2)
        reply("old", 1)
        reply("old", 2)
        reply("new", 3)
        compare(seen, [3])
        compare(q.inFlight, 0)
        q.stop()
    }

    function test_timeoutAndMalformedReply() {
        const q = createTemporaryObject(queue, test, { timeout: 40 })
        let errors = 0, published = 0
        q.failed.connect(() => ++errors)
        q.start()
        q.enqueue({ member: "slow" }, () => ++published)
        tryCompare(q, "running", false, 1000)
        reply("slow", 1)
        q.start()
        q.enqueue({ member: "bad" }, () => ++published)
        reply("bad", { length: 1000000 })
        compare(errors, 2)
        compare(published, 0)
        verify(!q.running)
        q.start()
        q.enqueue({ member: "good" }, () => ++published)
        reply("good", 2)
        compare(published, 1)
        q.stop()
    }

    function test_desktopCacheAndRefresh() {
        const d = createTemporaryObject(desktop, test)
        compare(calls.length, 0)
        d.load(false)
        reply("allComponents", ["/component/kwin"])
        reply("allShortcutInfos", [["Window Close", "Close", "kwin", "KWin", "", "", [65], []]])
        compare(d.entries.length, 1)
        compare(d.entries[0].action, "Window Close")
        d.load(false)
        compare(calls.length, 0)
        d.load(true)
        reply("allComponents", [])
        d.load(false)
        compare(d.entries.length, 0)
        compare(calls.length, 0)
    }

    function test_windowCacheAndRefresh() {
        const a = createTemporaryObject(app, test)
        a.load("12:A", 12, "notes", false)
        reply("ListNames", ["org.kde.test-12"])
        reply("GetNameOwner", ":1.42")
        reply("GetConnectionUnixProcessID", 12)
        reply("Introspect", '<node><node name="window"/></node>')
        reply("Introspect", '<node><node name="actions"/></node>')
        reply("Introspect", '<node><node name="file_new"/><node name="options_configure_keybinding"/></node>')
        reply("GetAll", { shortcut: [[65, 0]], text: "&New", enabled: true })
        reply("GetAll", { shortcut: [], text: "Settings" })
        compare(a.entries.length, 1)
        compare(a.entries[0].name, "New")
        compare(a.service, ":1.42")
        compare(a.configurePath, "/window/actions/options_configure_keybinding")
        a.load("12:B", 12, "other", false)
        compare(a.entries.length, 0)
        reply("ListNames", [])
        a.load("12:B", 12, "other", false)
        a.load("12:A", 12, "notes", false)
        compare(a.entries.length, 1)
        compare(calls.length, 0)
        a.load("12:A", 12, "notes", true)
        a.cancel()
        reply("ListNames", [])
        compare(a.entries.length, 1)
        a.prune(new Set(["12:B"]))
        a.load("12:A", 12, "notes", false)
        reply("ListNames", [])
        compare(a.entries.length, 0)
    }

    function test_conflictBound() {
        const d = createTemporaryObject(desktop, test)
        const rows = []
        for (let i = 0; i < 200; ++i)
            rows.push({ name: "Action " + i, componentName: "App", keys: ["Ctrl+K"], conflicts: [] })
        d.markConflicts(rows)
        compare(d.conflictCount, 1)
        verify(rows.every(r => r.conflicts.length === 9 && r.conflicts[8] === "…"))
    }

    function test_stopProbingOnMatch() {
        const a = createTemporaryObject(app, test)
        a.load("12:A", 12, "notes", false)
        const names = []
        for (let i = 0; i < 60; ++i) names.push("org.kde.app" + i)
        reply("ListNames", names)
        compare(calls.length, 8)
        reply("GetConnectionUnixProcessID", 12)
        for (let i = 0; i < 7; ++i) reply("GetConnectionUnixProcessID", 100)
        reply("GetNameOwner", ":1.42")
        reply("GetConnectionUnixProcessID", 12)
        reply("Introspect", "<node/>")
        compare(calls.length, 0)
        verify(!a.loading && !a.failed)
    }

    function test_ambiguousAndIncomplete() {
        const a = createTemporaryObject(app, test, { chinese: true })
        a.load("12:A", 12, "notes-long — Kate", false)
        reply("ListNames", ["org.kde.test-12"])
        reply("GetNameOwner", ":1.42")
        reply("GetConnectionUnixProcessID", 12)
        reply("Introspect", '<node><node name="a"/><node name="b"/></node>')
        for (let i = 0; i < 2; ++i) reply("Introspect", '<node><node name="actions"/></node>')
        for (let i = 0; i < 2; ++i) reply("Introspect", '<node><node name="copy"/><node name="old"/></node>')
        reply("Get", "notes")
        reply("Get", null)
        reply("GetAll", { shortcut: [[65]], text: "&Copy" })
        reply("GetAll", null)
        verify(a.ambiguous && a.failed && !a.loading)
        compare(a.entries[0].name, "复制")
        compare(a.entries[0].originalName, "Copy")
        compare(a.cache.size, 0)
    }

    function test_boundedCache() {
        const a = createTemporaryObject(app, test)
        for (let i = 0; i < 9; ++i) {
            a.load("1:" + i, 1, "", false)
            reply("ListNames", [])
        }
        compare(a.cache.size, 8)
        verify(!a.cache.has("1:0"))
        verify(a.cache.has("1:8"))
    }
}
