// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import org.kde.plasma.workspace.dbus as DBus

// One queue per source. SessionBus cannot retract a sent message. Keep its slot
// occupied across cancellation, but never decode or publish an obsolete reply.
QtObject {
    id: queue
    property int concurrency: 8
    property int budget: 4096
    property int timeout: 10000
    property var send: (msg, ok, bad) => DBus.SessionBus.asyncCall(msg, ok, bad)
    property bool running: false
    property int generation: 0
    property int inFlight: 0
    property var jobs: []
    property int next: 0
    signal failed(string reason)

    property Timer deadline: Timer {
        interval: queue.timeout
        onTriggered: queue.fail("D-Bus query timed out")
    }

    function stop() {
        deadline.stop()
        generation++
        jobs = []
        next = 0
        running = false
    }

    function start() {
        stop()
        running = true
        deadline.restart()
    }

    function fail(reason) {
        if (!running) return
        stop()
        failed(String(reason))
    }

    function enqueue(msg, done) {
        if (!running) return
        if (jobs.length >= budget) { fail("D-Bus query limit exceeded"); return }
        jobs.push({ msg, done })
        pump()
    }

    function pump() {
        while (running && inFlight < concurrency && next < jobs.length) {
            const job = jobs[next]
            jobs[next++] = null
            dispatch(job, generation)
        }
    }

    function dispatch(job, token) {
        inFlight++
        const finish = (reply, error) => {
            inFlight--
            if (token === generation && running) {
                try {
                    if (error) throw error
                    job.done(reply ? unwrap(reply.value) : null)
                } catch (e) { fail(e) }
            }
            pump()
        }
        try { send(job.msg, reply => finish(reply), () => finish(null)) }
        catch (e) { finish(null, e) }
    }

    // A D-Bus struct/list may be array-like, and a variant wraps its value.
    // Dictionaries (GetAll) are left intact: unwrap individual fields as needed.
    function unwrap(v, depth = 0) {
        if (v === null || typeof v !== "object") return v
        if (depth > 16) throw new Error("Excessive D-Bus nesting")
        if (typeof v.length === "number") {
            if (v.length > 16384) throw new Error("Excessive D-Bus list size")
            return Array.from(v, x => unwrap(x, depth + 1))
        }
        if (v.value !== undefined) return unwrap(v.value, depth + 1)
        return v
    }
}
