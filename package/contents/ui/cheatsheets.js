// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Cheat sheets: grouped shortcuts of applications that do not expose their key bindings
// over KXmlGui/D-Bus (terminal editors such as micro and nvim). They are lookup-only:
// rows built from them are never run and their shortcuts are not edited from the widget.
// The same format is accepted from the widget's "Cheat Sheets" configuration page (JSON):
//
//   [
//     {
//       "app": "micro",
//       "group": "Files & Tabs",
//       "groupZh": "文件与标签页",
//       "entries": [
//         { "name": "Save", "nameZh": "保存", "keys": ["Ctrl+S", "F2"] }
//       ]
//     }
//   ]
//
// `groupZh`/`nameZh` are optional and used when the interface is Chinese. `keys` is a
// string or an array of strings: each array item is an alternative, and ", " separates
// successive keys of one shortcut (the same notation as desktop shortcuts).
// Built-in values are used while the configuration is empty or invalid.
//
// Plain JS (no .pragma library) so that node can load it: tests/test_cheatsheets.js.

var MAX_GROUPS = 100;
var MAX_ENTRIES = 2000;

function e(name, nameZh, keys) {
    return { name: name, nameZh: nameZh, keys: keys };
}

var DEFAULTS = [
    {
        app: "micro", group: "Files & Tabs", groupZh: "文件与标签页",
        entries: [
            e("Save", "保存", ["Ctrl+S", "F2"]),
            e("Open file", "打开文件", ["Ctrl+O"]),
            e("Close current file", "关闭当前文件", ["Ctrl+Q", "F4"]),
            e("New tab", "新建标签页", ["Ctrl+T"]),
            e("Previous tab", "上一个标签页", ["Alt+,"]),
            e("Next tab", "下一个标签页", ["Alt+."]),
        ]
    },
    {
        app: "micro", group: "Navigation", groupZh: "导航",
        entries: [
            e("Arrow keys", "方向键", ["Up", "Down", "Left", "Right"]),
            e("Start of line", "行首", ["Home", "Alt+A"]),
            e("End of line", "行尾", ["End", "Alt+E"]),
            e("Move by word", "按词移动", ["Ctrl+Left", "Ctrl+Right"]),
            e("Jump to line", "跳转到指定行", ["Ctrl+L"]),
            e("Start of file", "文档开头", ["Ctrl+Home", "Ctrl+Up"]),
            e("End of file", "文档末尾", ["Ctrl+End", "Ctrl+Down"]),
            e("Page up or down", "向上或向下翻页", ["PageUp", "PageDown"]),
            e("Cycle splits", "在拆分窗口间切换", ["Ctrl+W"]),
            e("Previous/next empty line", "上一个/下一个空行", ["Alt+{", "Alt+}"]),
        ]
    },
    {
        app: "micro", group: "Find", groupZh: "查找",
        entries: [
            e("Find", "查找", ["Ctrl+F", "F3", "F7"]),
            e("Find next", "下一个匹配", ["Ctrl+N"]),
            e("Find previous", "上一个匹配", ["Ctrl+P"]),
        ]
    },
    {
        app: "micro", group: "Editing", groupZh: "编辑",
        entries: [
            e("Copy", "复制", ["Ctrl+C"]),
            e("Cut", "剪切", ["Ctrl+X"]),
            e("Paste", "粘贴", ["Ctrl+V"]),
            e("Cut current line", "剪切当前行", ["Ctrl+K"]),
            e("Duplicate current line", "复制当前行", ["Ctrl+D"]),
            e("Select all", "全选", ["Ctrl+A"]),
            e("Undo", "撤销", ["Ctrl+Z"]),
            e("Redo", "重做", ["Ctrl+Y"]),
            e("Move line up or down", "上移或下移当前行", ["Alt+Up", "Alt+Down"]),
            e("Indent", "缩进", ["Tab"]),
            e("Unindent", "取消缩进", ["Shift+Tab"]),
            e("Delete word left", "删除前一个词", ["Alt+Backspace", "Ctrl+Alt+H"]),
            e("Select to line start or end", "选中到行首或行尾", ["Shift+Home", "Shift+End"]),
        ]
    },
    {
        app: "micro", group: "Commands & Help", groupZh: "命令与帮助",
        entries: [
            e("Command mode", "打开命令提示符", ["Ctrl+E"]),
            e("Run shell command", "运行 shell 命令", ["Ctrl+B"]),
            e("Open help", "打开帮助", ["Ctrl+G", "F1"]),
            e("Toggle line numbers", "切换行号", ["Ctrl+R"]),
            e("Record macro", "开始或停止录制宏", ["Ctrl+U"]),
            e("Run macro", "运行最近录制的宏", ["Ctrl+J"]),
        ]
    },
    {
        app: "micro", group: "Multiple Cursors", groupZh: "多光标",
        entries: [
            e("Add cursor at selection", "在选区或当前词处添加光标", ["Alt+N"]),
            e("Add cursor above/below", "在上方/下方添加光标", ["Alt+Shift+Up", "Alt+Shift+Down"]),
            e("Remove latest cursor", "移除最近的光标", ["Alt+P"]),
            e("Clear cursors", "清除所有光标", ["Alt+C"]),
            e("Skip cursor", "跳过当前光标", ["Alt+X"]),
            e("Cursor on each selected line", "在选中内容的每一行行首添加光标", ["Alt+M"]),
        ]
    },
    {
        app: "nvim", group: "Modes", groupZh: "模式",
        entries: [
            e("Normal mode", "普通模式", ["Esc", "Ctrl+["]),
            e("Insert before/after cursor", "在光标前/后插入", ["i", "a"]),
            e("Insert on line below/above", "在下方/上方新行插入", ["o", "O"]),
            e("Visual character/line/block", "字符/行/块可视模式", ["v", "V", "Ctrl+V"]),
            e("Command-line mode", "命令行模式", [":"]),
            e("Replace mode", "替换模式", ["R"]),
        ]
    },
    {
        app: "nvim", group: "Movement", groupZh: "移动",
        entries: [
            e("Left/down/up/right", "左/下/上/右移动", ["h", "j", "k", "l"]),
            e("Word forward/back/end", "按词向前/向后/到词尾", ["w", "b", "e"]),
            e("Line start/end", "行首/行尾", ["0", "^", "$"]),
            e("File start/end", "文档开头/末尾", ["gg", "G"]),
            e("Go to line", "跳到第 N 行", [":N"]),
            e("Page or half-page up/down", "整页或半页翻页", ["Ctrl+F", "Ctrl+B", "Ctrl+D", "Ctrl+U"]),
            e("Find char right/left", "向右/向左查找字符", ["f{字符}", "F{字符}"]),
            e("Matching bracket", "跳到匹配的括号", ["%"]),
            e("Screen top/middle/bottom", "屏幕顶部/中部/底部", ["H", "M", "L"]),
        ]
    },
    {
        app: "nvim", group: "Editing", groupZh: "编辑",
        entries: [
            e("Delete character", "删除字符", ["x"]),
            e("Delete to line end", "删除到行尾", ["D"]),
            e("Delete line", "删除当前行", ["dd"]),
            e("Change line", "修改当前行", ["cc"]),
            e("Yank line", "复制当前行", ["yy"]),
            e("Paste after/before", "在光标后/前粘贴", ["p", "P"]),
            e("Undo", "撤销", ["u"]),
            e("Redo", "重做", ["Ctrl+R"]),
            e("Repeat last change", "重复上次修改", ["."]),
            e("Replace character", "替换字符", ["r{字符}"]),
            e("Indent", "增加缩进", [">>"]),
            e("Unindent", "减少缩进", ["<<"]),
            e("Join lines", "合并行", ["J"]),
            e("Toggle case", "切换大小写", ["~"]),
            e("Delete word", "删除一个词", ["dw"]),
        ]
    },
    {
        app: "nvim", group: "Search & Replace", groupZh: "搜索与替换",
        entries: [
            e("Search down/up", "向下/向上搜索", ["/", "?"]),
            e("Next/previous match", "下一个/上一个匹配", ["n", "N"]),
            e("Search word under cursor", "搜索光标下的词", ["*", "#"]),
            e("Replace in current line", "替换当前行", [":s/旧/新/"]),
            e("Replace in file", "在全部行中替换", [":%s/旧/新/g"]),
            e("Repeat substitute", "重复上次替换", ["&"]),
        ]
    },
    {
        app: "nvim", group: "Windows, Buffers & Tabs", groupZh: "窗口、缓冲区与标签页",
        entries: [
            e("Split horizontal", "水平拆分窗口", [":sp"]),
            e("Split vertical", "垂直拆分窗口", [":vs"]),
            e("Switch left/down/up/right window", "切换到左/下/上/右窗口",
              ["Ctrl+W, h", "Ctrl+W, j", "Ctrl+W, k", "Ctrl+W, l"]),
            e("Cycle windows", "循环切换窗口", ["Ctrl+W, w"]),
            e("Close window", "关闭当前窗口", ["Ctrl+W, q"]),
            e("Next/previous buffer", "下一个/上一个缓冲区", [":bn", ":bp"]),
            e("Delete buffer", "关闭缓冲区", [":bd"]),
            e("New/close tab", "新建/关闭标签页", [":tabnew", ":tabclose"]),
            e("Next/previous tab", "下一个/上一个标签页", ["gt", "gT"]),
        ]
    },
    {
        app: "nvim", group: "Insert Mode & Command Line", groupZh: "插入模式与命令行",
        entries: [
            e("Delete word before cursor", "删除前一个词", ["Ctrl+W"]),
            e("Delete to line start", "删除到行首", ["Ctrl+U"]),
            e("Insert register", "插入寄存器内容", ["Ctrl+R"]),
            e("Run one normal command", "临时执行一条普通模式命令", ["Ctrl+O"]),
            e("Complete", "补全", ["Ctrl+N", "Ctrl+P"]),
            e("Command history", "命令行历史", ["Up", "Down"]),
            e("Complete command", "命令行补全", ["Tab"]),
        ]
    },
    {
        app: "nvim", group: "Marks & Jumps", groupZh: "标记与跳转",
        entries: [
            e("Set mark", "设置标记", ["m{a-z}"]),
            e("Jump to line mark", "跳到行内标记", ["'{a-z}"]),
            e("Jump back", "跳回上一个位置", ["Ctrl+O"]),
            e("Jump forward", "跳到下一个位置", ["Ctrl+I"]),
        ]
    },
    {
        app: "nvim", group: "Macros", groupZh: "宏",
        entries: [
            e("Record macro", "开始录制宏", ["q{a-z}"]),
            e("Stop recording", "停止录制宏", ["q"]),
            e("Run macro", "执行宏", ["@{a-z}"]),
            e("Repeat last Ex command", "重复上一条 Ex 命令", ["@:"]),
        ]
    },
];

function cleanString(value) {
    return typeof value === "string" ? value.trim() : "";
}

function pick(en, zh, chinese) {
    return chinese && zh ? zh : en;
}

function keyList(keys) {
    const list = typeof keys === "string" ? [keys] : Array.isArray(keys) ? keys : null;
    if (!list) return null;
    const out = [];
    for (const key of list) {
        if (typeof key !== "string") return null;
        const text = key.trim();
        if (text) out.push(text);
    }
    return out.length ? out : null;
}

// Validates `raw` and flattens it to rows ready for main.qml. Throws an Error with a
// human-readable reason when the structure is wrong.
function normalize(raw, chinese) {
    if (!Array.isArray(raw))
        throw new Error("The top level must be an array of groups");
    if (raw.length > MAX_GROUPS)
        throw new Error("Too many groups (limit " + MAX_GROUPS + ")");
    const entries = [];
    for (let gi = 0; gi < raw.length; ++gi) {
        const group = raw[gi];
        const where = "Group " + (gi + 1);
        if (!group || typeof group !== "object" || Array.isArray(group))
            throw new Error(where + ": expected an object");
        const app = cleanString(group.app);
        if (!app) throw new Error(where + ": missing \"app\"");
        const groupName = cleanString(group.group);
        if (!groupName) throw new Error(where + ": missing \"group\"");
        if (!Array.isArray(group.entries))
            throw new Error(where + ": \"entries\" must be an array");
        const groupZh = cleanString(group.groupZh);
        const sectionGroup = pick(groupName, groupZh, chinese);
        const groupOriginal = sectionGroup === groupName ? groupZh : groupName;
        const section = app + " · " + sectionGroup;
        for (let ei = 0; ei < group.entries.length; ++ei) {
            const row = group.entries[ei];
            const at = where + ", entry " + (ei + 1);
            if (!row || typeof row !== "object" || Array.isArray(row))
                throw new Error(at + ": expected an object");
            const name = cleanString(row.name);
            if (!name) throw new Error(at + ": missing \"name\"");
            const keys = keyList(row.keys);
            if (!keys) throw new Error(at + ": \"keys\" must be a non-empty string or array of strings");
            if (entries.length >= MAX_ENTRIES)
                throw new Error("Too many entries (limit " + MAX_ENTRIES + ")");
            const nameZh = cleanString(row.nameZh);
            const displayName = pick(name, nameZh, chinese);
            const originalName = displayName === name ? nameZh : name;
            entries.push({
                app: app,
                group: sectionGroup,
                groupOriginal: groupOriginal,
                section: section,
                name: displayName,
                originalName: originalName,
                keys: keys,
                id: gi + ":" + ei + ":" + app + ":" + displayName
            });
        }
    }
    return entries;
}

function defaults(chinese) {
    return normalize(DEFAULTS, chinese);
}

// Groups with only the active language, for the configuration editor.
function defaultGroups(chinese) {
    return DEFAULTS.map(group => ({
        app: group.app,
        group: pick(group.group, group.groupZh, chinese),
        entries: group.entries.map(row => ({
            name: pick(row.name, row.nameZh, chinese),
            keys: row.keys.slice()
        }))
    }));
}

function defaultConfigText(chinese) {
    return JSON.stringify(defaultGroups(chinese), null, 4) + "\n";
}

// Returns { entries, error }. Empty text gives the built-in cheat sheets; malformed
// input also falls back to them and reports why, so the widget stays usable.
function parse(text, chinese) {
    const source = text == null ? "" : String(text).trim();
    if (!source) return { entries: defaults(chinese), error: "" };
    let raw;
    try {
        raw = JSON.parse(source);
    } catch (e) {
        return { entries: defaults(chinese), error: String(e && e.message || e) };
    }
    try {
        return { entries: normalize(raw, chinese), error: "" };
    } catch (e) {
        return { entries: defaults(chinese), error: String(e && e.message || e) };
    }
}

if (typeof module !== "undefined")
    module.exports = {
        DEFAULTS: DEFAULTS, parse: parse, defaults: defaults, normalize: normalize,
        defaultGroups: defaultGroups, defaultConfigText: defaultConfigText
    };
