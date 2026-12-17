// SPDX-License-Identifier: GPL-3.0-or-later
// D-Bus strings are supplied at runtime, not part of the widget's gettext catalog.
// Keep native translations and unknown actions intact. Never translate identifiers.
function simplified(language) {
    return /^zh(?:[-_](?:Hans|CN|SG)\b|$)/i.test(language.replace(/_/g, "-"));
}

var keys = {
    "Space": "空格", "Backspace": "退格", "Return": "回车", "Enter": "小键盘回车",
    "Escape": "退出", "Esc": "退出", "Delete": "删除", "Del": "删除",
    "Insert": "插入", "Ins": "插入", "Home": "行首", "End": "行尾",
    "PageUp": "向上翻页", "PgUp": "向上翻页", "PageDown": "向下翻页", "PgDown": "向下翻页",
    "Left": "左", "Right": "右", "Up": "上", "Down": "下", "Print": "截屏",
    "Menu": "菜单", "Pause": "暂停", "CapsLock": "大写锁定", "NumLock": "数字锁定",
    "Volume Up": "增大音量", "Volume Down": "减小音量", "Volume Mute": "静音",
    "Media Play": "播放", "Media Stop": "停止", "Media Next": "下一首", "Media Previous": "上一首"
};

function keyText(sequence) {
    return sequence.split(", ").map(step => step.split(/\+(?!$)/).map(k =>
        Object.prototype.hasOwnProperty.call(keys, k) ? keys[k] : k).join("+")).join(", ");
}

var desktop = {
    "plasmashell|activate application launcher": "打开应用程序启动器",
    "org.kde.krunner.desktop|_launch": "打开 KRunner",
    "kwin|Walk Through Windows": "切换窗口",
    "kwin|Walk Through Windows (Reverse)": "反向切换窗口",
    "kwin|Overview": "概览", "kwin|Show Desktop": "显示桌面",
    "kwin|Window Maximize": "最大化窗口", "kwin|Window Minimize": "最小化窗口",
    "kwin|Window Close": "关闭窗口", "kwin|Kill Window": "强制终止窗口",
    "kwin|Window Quick Tile Left": "窗口左半屏平铺", "kwin|Window Quick Tile Right": "窗口右半屏平铺",
    "kwin|Window Quick Tile Top": "窗口上半屏平铺", "kwin|Window Quick Tile Bottom": "窗口下半屏平铺",
    "kwin|Window Move": "移动窗口", "kwin|Window Resize": "调整窗口大小",
    "kwin|Window Operations Menu": "窗口操作菜单", "kwin|Edit Tiles": "编辑平铺布局",
    "kwin|Switch to Next Desktop": "切换到下一个桌面", "kwin|Switch to Previous Desktop": "切换到上一个桌面",
    "plasmashell|show-on-mouse-pos": "在鼠标位置显示剪贴板历史",
    "org.kde.spectacle.desktop|RectangularRegionScreenShot": "截取矩形区域",
    "ksmserver|Lock Session": "锁定屏幕"
};

function desktopName(component, action, name) {
    if (/[\u3400-\u9fff]/.test(name)) return name;
    if (component === "kwin") {
        const match = /^(Switch to|Window to) Desktop (\d+)$/.exec(action);
        if (match) return (match[1] === "Switch to" ? "切换到桌面 " : "移动窗口到桌面 ") + match[2];
    }
    return desktop[component + "|" + action] || name;
}

var application = {
    "New": "新建", "Open": "打开", "Open…": "打开…", "Save": "保存", "Save As…": "另存为…",
    "Close": "关闭", "Quit": "退出", "Undo": "撤销", "Redo": "重做", "Copy": "复制",
    "Cut": "剪切", "Paste": "粘贴", "Delete": "删除", "Select All": "全选",
    "Find…": "查找…", "Find Next": "查找下一个", "Replace…": "替换…", "Print…": "打印…",
    "New Tab": "新建标签页", "Close Tab": "关闭标签页", "New Window": "新建窗口",
    "Full Screen Mode": "全屏模式", "Show Menubar": "显示菜单栏", "Configure Keyboard Shortcuts…": "配置键盘快捷键…"
};

function appName(name) {
    return Object.prototype.hasOwnProperty.call(application, name) ? application[name] : name;
}

if (typeof module !== "undefined") module.exports = { simplified, keyText, desktopName, appName };
