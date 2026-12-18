// SPDX-License-Identifier: GPL-3.0-or-later

// Offline test of package/contents/ui/cheatsheets.js (no D-Bus):
// node tests/test_cheatsheets.js
const assert = require("node:assert/strict");
const sheets = require("../package/contents/ui/cheatsheets.js");

// Built-in sheets: both editors are present, every entry has keys, and sections are grouped.
for (const chinese of [false, true]) {
    const parsed = sheets.parse("", chinese);
    assert.equal(parsed.error, "");
    assert.ok(parsed.entries.length > 40, "built-in sheets should be populated");
    assert.ok(parsed.entries.some(e => e.app === "micro"));
    assert.ok(parsed.entries.some(e => e.app === "nvim"));
    for (const entry of parsed.entries) {
        assert.ok(entry.app && entry.group && entry.section && entry.name, JSON.stringify(entry));
        assert.ok(entry.keys.length > 0 && entry.keys.every(k => typeof k === "string" && k));
        assert.ok(entry.section.startsWith(entry.app + " · "));
    }
    assert.equal(new Set(parsed.entries.map(e => e.id)).size, parsed.entries.length);
    // Groups stay contiguous so the ListView draws one section header per configured group.
    const seen = new Set();
    let previous = "";
    for (const entry of parsed.entries) {
        if (entry.section !== previous) {
            assert.ok(!seen.has(entry.section), "section repeated: " + entry.section);
            seen.add(entry.section);
            previous = entry.section;
        }
    }
}

// Language selection: Chinese shows the Chinese names and keeps the English ones searchable.
const zh = sheets.parse("", true).entries;
const en = sheets.parse("", false).entries;
assert.deepEqual(zh.map(e => e.app), en.map(e => e.app));
const zhSave = zh.find(e => e.app === "micro" && e.name === "保存");
assert.ok(zhSave);
assert.equal(zhSave.originalName, "Save");
assert.ok(zhSave.section.includes("文件与标签页"));
const enSave = en.find(e => e.app === "micro" && e.name === "Save");
assert.ok(enSave);
assert.equal(enSave.originalName, "保存");

// The configuration editor prefills this text; it must round-trip without errors.
for (const chinese of [false, true]) {
    const text = sheets.defaultConfigText(chinese);
    const parsed = sheets.parse(text, chinese);
    assert.equal(parsed.error, "");
    assert.equal(parsed.entries.length, sheets.defaults(chinese).length);
    assert.equal(sheets.parse(text, !chinese).error, "");
}
assert.ok(sheets.defaultConfigText(false).includes("\"Save\""));
assert.ok(sheets.defaultConfigText(true).includes("\"保存\""));

// Custom JSON: keys as a string or list, trims strings, and supports nameZh/groupZh.
const custom = JSON.stringify([
    {
        app: "  myapp ",
        group: " General ",
        groupZh: " 常规 ",
        entries: [
            { name: " Save ", nameZh: " 保存 ", keys: [" Ctrl+S ", "", "F2"] },
            { name: "Quit", keys: "Ctrl+Q" }
        ]
    }
]);
const customZh = sheets.parse(custom, true);
assert.equal(customZh.error, "");
assert.equal(customZh.entries.length, 2);
assert.equal(customZh.entries[0].section, "myapp · 常规");
assert.equal(customZh.entries[0].groupOriginal, "General");
assert.equal(customZh.entries[0].name, "保存");
assert.equal(customZh.entries[0].originalName, "Save");
assert.deepEqual(customZh.entries[0].keys, ["Ctrl+S", "F2"]);
assert.equal(customZh.entries[1].name, "Quit");
assert.equal(customZh.entries[1].originalName, "");
assert.deepEqual(customZh.entries[1].keys, ["Ctrl+Q"]);

const customEn = sheets.parse(custom, false);
assert.equal(customEn.entries[0].section, "myapp · General");
assert.equal(customEn.entries[0].name, "Save");
assert.equal(customEn.entries[0].originalName, "保存");
assert.equal(customEn.entries[0].groupOriginal, "常规");

// Explicit empty list means "no cheat sheets"; blank text means built-ins.
const empty = sheets.parse("[]", true);
assert.equal(empty.error, "");
assert.deepEqual(empty.entries, []);

// Malformed input always falls back to the built-ins and reports an error.
const goodCount = sheets.defaults(true).length;
for (const bad of [
    "{",
    "{}",
    "[{\"app\":\"x\"}]",
    "[{\"app\":\"x\",\"group\":\"g\",\"entries\":{}}]",
    "[{\"app\":\"x\",\"group\":\"g\",\"entries\":[{\"keys\":[\"a\"]}]}]",
    "[{\"app\":\"x\",\"group\":\"g\",\"entries\":[{\"name\":\"n\",\"keys\":[]}]}]",
    "[{\"app\":\"x\",\"group\":\"g\",\"entries\":[{\"name\":\"n\",\"keys\":[42]}]}]",
    "[{\"app\":\"\",\"group\":\"g\",\"entries\":[{\"name\":\"n\",\"keys\":\"a\"}]}]",
    "[{\"app\":\"x\",\"group\":\"\",\"entries\":[{\"name\":\"n\",\"keys\":\"a\"}]}]",
]) {
    const parsed = sheets.parse(bad, true);
    assert.ok(parsed.error, "expected an error for " + bad);
    assert.equal(parsed.entries.length, goodCount);
}

console.log("OK: cheat sheet data, language selection, parsing and fallback");
