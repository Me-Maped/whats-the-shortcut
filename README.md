# 快捷键速查 · What's the Shortcut?

适用于 **KDE Plasma 6.4 及以上版本**的桌面小部件。打开面板即可查询桌面和当前应用的快捷键、搜索操作、查看冲突，并跳转到对应的快捷键设置。**默认只查询，不会因单击结果或按回车而执行操作。**

![原版英文界面示例：当前应用的操作排在常用快捷键之前](screenshots/main-view.png)

上图为原版界面示意。本分支新增了刷新、可选执行和简体中文支持。

## 安装与升级

下载本仓库后，在项目根目录运行：

```bash
./install.sh
```

右键桌面或面板 → **添加或管理微件** → 搜索 **快捷键速查** 或 **What's the Shortcut?** → 添加到桌面或面板。

- `./install.sh --test`：安装后用 `plasmawindowed` 在独立窗口中打开，适合先体验。
- `./install.sh --reload`：安装后重启 `plasmashell`，桌面和面板会暂时消失。通常不需要执行，升级后也可以注销并重新登录。
- 本分支沿用上游插件 ID `io.github.mirilindo.whatstheshortcut`。安装会更新同 ID 的本地版本，不能与上游版本并排安装。请从本仓库安装以获得下述改动。

### 设置唤出快捷键

插件不默认占用任何快捷键。右键小部件 → **配置「快捷键速查」** → **键盘快捷键**，设置一个未被占用的组合，例如 `Meta+?`。`Meta` 通常是键盘上的 Windows 徽标键。设置前可先搜索 `Meta+?` 检查是否已被占用。

## 使用方法

| 操作 | 用法 |
| --- | --- |
| 查询 | 当前应用优先显示，其次是常用快捷键、按主题分组的 KWin 操作和其他桌面组件。按键来自实际设置，不是固定示例。 |
| 搜索 | 输入 `切换窗口`、`Meta+左`、`Meta+Left`、`Ctrl+F3` 或应用名。用空格分隔多个关键词，所有关键词都要匹配。 |
| 查看冲突 | 点击冲突计数，或搜索 `冲突`、`conflict`。悬停在警告图标所在行可查看详情。 |
| 更改快捷键 | 右键结果或按菜单键 → **更改快捷键…**。桌面项打开系统设置，应用项打开应用自己的快捷键设置。无需开启执行功能。 |
| 刷新 | 修改设置后点击工具栏的**刷新快捷键**按钮，重新读取桌面和当前窗口的快捷键。 |
| 保持打开 | 点击图钉。切到其他应用后面板仍可见，但暂停查询；重新激活面板时才切换到对应窗口的数据。 |
| 执行操作（可选） | 点击工具栏的播放图标，允许单击结果或按回车执行操作。再次点击关闭授权。正常关闭后重新打开，执行功能恢复为关闭。 |

在搜索框中按 `↓` 进入列表，使用方向键、`Page Up` / `Page Down`、`Home` / `End` 导航，`Esc` 关闭弹窗。开启执行后，在搜索框中按回车执行第一条匹配结果，在列表中按回车执行选中项。

### 缓存与安全边界

- 只有在界面展开、可见且所在窗口激活时才查询快捷键。后台仅跟踪窗口身份，以便打开面板时知道之前使用的是哪个应用。
- 桌面数据和最近 8 个应用窗口的结果分别缓存在内存中，包括成功查询到的空列表。再次打开优先使用缓存；无缓存或手动刷新时才查询。移除组件或重启桌面后缓存清空，不写入用户文件。
- 应用的快捷键和可用状态是上次读取的快照。修改配置、切换文档或应用状态变化后，如显示不符，请手动刷新。
- 每个实例最多并行发出 4 个桌面查询和 8 个应用查询。失焦或关闭会停止派发未发送的请求；已发送的请求无法撤回，旧回复不会覆盖当前结果。每轮查询最多等待 10 秒，失败后可以刷新重试。
- 即使开启执行，强制终止窗口、无确认关机或注销、部分删除操作等仍会被锁定。无法确认目标窗口时不会执行针对该窗口的 KWin 操作。执行功能并非沙箱，请只运行已理解其效果的操作。

## 中文显示和应用兼容性

简体中文环境下，插件界面、快捷键分组、常用按键及部分英文操作名称会显示为中文。保留 `Ctrl`、`Alt`、`Shift`、`Meta` 等常见键帽标记；翻译不改变实际按键绑定，原始按键文本仍可搜索。其他应用动态提供的名称优先沿用其本地化结果，未识别的名称保持原样。

应用快捷键依赖 KDE 的 KXmlGui / D-Bus 接口，支持 Dolphin、Kate、Konsole 等应用公开的主窗口操作。Firefox、GTK、Electron 等未公开此接口的应用通常只显示桌面快捷键。应用可能只公开部分操作及其主快捷键，不包含所有备用快捷键或嵌入组件的按键。

## 开发与验证

在项目根目录运行。离屏测试需要 Qt 6 的 `qmltestrunner` 和插件所依赖的 KDE QML 模块；不同发行版的 Qt 6 工具路径可能不同。

```bash
# JavaScript 离线测试
for t in tests/test_*.js; do node "$t" || exit 1; done

# 使用模拟 D-Bus 回复，不连接当前桌面会话
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent \
  /usr/lib/qt6/bin/qmltestrunner -input tests

# 使用 gettext 更新翻译模板并编译语言包
./translate/build.sh

# 生成可安装的 .plasmoid 包
./build-plasmoid.sh
```

界面翻译位于 `translate/zh_CN.po` 和 `translate/fr.po`，编译后的 `.mo` 随插件分发。动态按键及操作的中文对照位于 `package/contents/ui/chinese.js`。

## 来源与许可

本分支：[Me-Maped/whats-the-shortcut](https://github.com/Me-Maped/whats-the-shortcut) · [反馈问题](https://github.com/Me-Maped/whats-the-shortcut/issues)

基于 [Mirilindo 的原版 What's the Shortcut?](https://github.com/Mirilindo/whats-the-shortcut)，对应 KDE 功能请求 [Bug 390067](https://bugs.kde.org/show_bug.cgi?id=390067)。原作者说明：原版大部分代码由 Claude 辅助编写，功能设计和桌面测试由原作者完成。

许可证：[GNU GPL v3 或更高版本](LICENSE)。
