// SPDX-License-Identifier: GPL-3.0-or-later
const assert = require("node:assert/strict");
const zh = require("../package/contents/ui/chinese.js");
const { ESSENTIALS } = require("../package/contents/ui/essentials.js");

for (const lang of ["zh_CN", "zh-Hans-CN", "zh-SG"]) assert.equal(zh.simplified(lang), true);
for (const lang of ["en-US", "fr", "zh-Hant", "zh_TW"]) assert.equal(zh.simplified(lang), false);
assert.equal(zh.keyText("Meta+Left"), "Meta+左");
assert.equal(zh.keyText("Ctrl++, Ctrl+,"), "Ctrl++, Ctrl+,");
assert.equal(zh.keyText("Ctrl+K, Ctrl+Space"), "Ctrl+K, Ctrl+空格");
assert.equal(zh.keyText("Ctrl+/"), "Ctrl+/");
assert.equal(zh.appName("Copy"), "复制");
assert.equal(zh.appName("Some plugin action"), "Some plugin action");
assert.equal(zh.desktopName("kwin", "Switch to Desktop 12", "Desktop 12"), "切换到桌面 12");
assert.equal(zh.desktopName("kwin", "Window Close", "关闭当前窗口"), "关闭当前窗口");
for (const id of ESSENTIALS) assert.match(zh.desktopName(...id.split("|"), "Action"), /[\u3400-\u9fff]/);
console.log("OK: Chinese labels, keys and locales");
