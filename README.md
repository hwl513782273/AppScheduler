# AppScheduler / 定时启动器

<p align="center">
  <img src="AppIcon.png" width="128" height="128" alt="AppScheduler 图标">
</p>

仓库社交预览图：`social-preview.png`（1280×640，GitHub Settings → Social preview 中上传使用）。

> 一款 macOS 原生的「到点自动打开指定 App」工具，支持「每天固定时间」与「倒计时 N 分钟后」两种模式，可全屏沉浸式倒计时。/ A native macOS app launcher that opens target apps at a scheduled time — supports "daily at fixed time" and "countdown N minutes" modes, with a full-screen immersive countdown.

> **作者 Author：banqiu** **许可证 License：MIT**（详见 LICENSE）。可自由使用、修改与再分发，须保留版权与许可声明。

[下载最新版 / Download](https://github.com/hwl513782273/AppScheduler/releases/latest) · [问题反馈 / Issues](https://github.com/hwl513782273/AppScheduler/issues)

* * *

## 中文

### 主要功能

- 两种调度模式：**每天**按固定时分触发；**倒计时**从点击「开始」起算 N 分钟后打开目标 App。
- 沉浸式全屏倒计时：开启「沉浸式」后点「开始」，进入全屏视图——顶部显示 App 图标与名称，正中央最大字号倒计时，可随时退出、倒计时继续。
- 不透明度可调：沉浸式背景不透明度可滑动调节，仅作用于背景层，不影响图标 / 名称 / 倒计时的清晰度。
- 沉浸式互斥：同一时刻仅允许一条规则开启沉浸式，自动关闭其它规则的沉浸式，避免多全屏冲突。
- 规则开关与即时测试：每条规则可独立「启用 / 禁用」；「▶」按钮可立即打开一次目标 App 验证路径。
- 开机静默启动（设置⚙️）：在标题栏「设置」面板开启后，登录自动启动本程序，**不占用程序坞位置，只在菜单栏显示图标**，登录启动默认隐藏窗口（真·静默），内置定时器到点照常触发规则（无需系统后台项审批）。
- 菜单栏常驻控制：静默模式下点状态栏图标弹出菜单——显示/隐藏主窗口、设置、退出；关闭窗口不退出，定时调度持续。
- 原生 SwiftUI 单文件 App，拖入「应用程序」即用，首启自动注册开机自启（LaunchAgent），无依赖脚本。

### 快速开始

1. 在 Releases 下载对应系统的 DMG（见下方「macOS 版本选择」）。
2. 打开 DMG，把 `AppScheduler.app` 拖入「应用程序」。
3. 首次打开：右键 → 打开（或终端执行 `xattr -dr com.apple.quarantine /Applications/AppScheduler.app`）。
4. 点「添加 App」选择目标 .app；设好模式与时刻，点「开始」即可。

从源码构建（需 macOS 12+ 与 Swift 工具链）：

```bash
swiftc -O -target arm64-apple-macosx12.0 -framework SwiftUI -framework AppKit \
  ScheduleStore.swift Scheduler.swift AppSchedulerApp.swift ContentView.swift ImmersiveCountdown.swift \
  -o AppScheduler.app/Contents/MacOS/AppScheduler
codesign --force --deep --sign - AppScheduler.app
```

打包 DMG（需 hdiutil）：

```bash
hdiutil create -volname AppScheduler -srcfolder AppScheduler.app -ov -format UDZO \
  "12-AppScheduler-1.1.16-universal.dmg"
```

### macOS 版本选择

- **Apple Silicon（M1 及更新）— 推荐**：下载 `12-AppScheduler-1.1.16-universal.dmg`（同时包含 arm64 + x86_64，macOS 12.0+ 通用）。
- **仅 Apple Silicon、要最小体积**：下载 `15-AppScheduler-1.1.16-arm64.dmg`（纯 arm64，macOS 15.0+）。
- **Intel Mac**：下载 `12-AppScheduler-1.1.16-x86_64.dmg`（纯 x86_64，macOS 12.0+）。

> 上述 DMG 为 ad-hoc 签名、**未公证（notarized）**，首次打开请右键「打开」放行 Gatekeeper；在 Apple Silicon 上 Intel 版需通过 Rosetta 2 运行。各档均由同一套源码经 `-target` 注入构建，源码零改动。

> 仓库「发行版 / Releases」的命名格式为：`支持最低版本-AppScheduler-版本-架构`（如 `12-AppScheduler-1.1.16-universal.dmg`）。

### 支持的调度模式

| 模式 | 说明 |
| --- | --- |
| 每天 | 按设定的「时:分」每日触发，打开目标 App（重开本程序不会补触发今天已过的规则） |
| 倒计时 | 从点击「开始」起算 N 分钟（1–600）后打开目标 App，可随时「停止」取消 |

### 差异化亮点

- ⏰ **到点自动打开，无需守着**：设好时间就去忙别的，App 自己准时打开。
- 🖥️ **沉浸式全屏倒计时**：大字号全屏倒数，专注等待；随时退出不中断计时。
- 🎚️ **背景不透明度可调**：沉浸式背景可半透明透出桌面，内容始终清晰。
- 🔒 **沉浸式互斥**：同一时刻仅一条规则全屏，杜绝多全屏打架。
- 🧪 **一键测试路径**：「▶」立即打开一次，确认选的 App 路径正确。
- 📦 **原生单文件 App，零依赖**：拖入「应用程序」即用，首启自动注册开机自启；无 install 脚本、无常驻后台进程。
- 💻 **一份源码，覆盖 Apple Silicon 与 Intel**：macOS 12+ 通用二进制任选。

### 已知限制

- 调度由**本程序内定时器**负责：应用需保持打开（或开启「开机静默启动」）才能到点触发；关闭后规则不会在后台补触发。
- 未公证（ad-hoc 签名），首次打开需右键「打开」放行 Gatekeeper。
- 沉浸式倒计时为全屏覆盖，退出前会挡住其它操作（设计如此，可随时退出）。

* * *

## English

### Highlights

- Two schedule modes: **daily** at a fixed time, or **countdown** N minutes after clicking "开始 / Start".
- Full-screen immersive countdown: with "沉浸式 / Immersive" on, clicking Start enters a full-screen view — app icon & name on top, the largest countdown in the center; exit anytime, countdown keeps running.
- Adjustable background opacity: the immersive backdrop opacity is slider-controlled, affecting only the background layer, keeping icon/name/countdown crisp.
- Immersive mutual-exclusion: only one rule may be immersive at a time; enabling it auto-disables others.
- Per-rule enable/disable and a "▶" button to open the target app once for a quick path test.
- Silent launch at login (⚙️ Settings): enable it and the app auto-starts on login **without occupying the Dock — a menu-bar icon only**; the window stays hidden on login (truly silent) while the built-in timer keeps firing rules (no background-item approval needed).
- Menu-bar control: in silent mode, click the status item for a menu — Show/Hide window · Settings · Quit; closing the window won't quit the app.
- Native SwiftUI single-file app — drag into Applications and it just works; auto-registers a LaunchAgent on first launch, no helper scripts.

### Quick start

1. Download the DMG for your system from Releases (see "Choose a macOS build" below).
2. Open the DMG and drag `AppScheduler.app` into Applications.
3. First launch: right-click → Open (or run `xattr -dr com.apple.quarantine /Applications/AppScheduler.app` in Terminal).
4. Click "添加 App / Add App" to pick a target .app; set the mode & time, then click "开始 / Start".

Build from source (requires macOS 12+ and the Swift toolchain):

```bash
swiftc -O -target arm64-apple-macosx12.0 -framework SwiftUI -framework AppKit \
  ScheduleStore.swift Scheduler.swift AppSchedulerApp.swift ContentView.swift ImmersiveCountdown.swift \
  -o AppScheduler.app/Contents/MacOS/AppScheduler
codesign --force --deep --sign - AppScheduler.app
```

Build the DMG (requires hdiutil):

```bash
hdiutil create -volname AppScheduler -srcfolder AppScheduler.app -ov -format UDZO \
  "12-AppScheduler-1.1.16-universal.dmg"
```

### Choose a macOS build

- **Apple Silicon (M1 or newer) — recommended**: `12-AppScheduler-1.1.16-universal.dmg` (arm64 + x86_64, universal, macOS 12.0+).
- **Apple Silicon only, smallest size**: `15-AppScheduler-1.1.16-arm64.dmg` (arm64 only, macOS 15.0+).
- **Intel Mac**: `12-AppScheduler-1.1.16-x86_64.dmg` (x86_64 only, macOS 12.0+).

> All DMGs are ad-hoc signed and **not notarized**; right-click "Open" on first launch to bypass Gatekeeper. The Intel build runs on Apple Silicon via Rosetta 2. Each build comes from the same source via `-target` injection — zero source changes.

> Release asset naming: `min-version-AppScheduler-version-arch` (e.g. `12-AppScheduler-1.1.16-universal.dmg`).

### Supported modes

| Mode | Description |
| --- | --- |
| Daily | Fires daily at the set HH:MM, opening the target app (reopening the app won't backfire today's already-passed rules) |
| Countdown | Opens the target app N minutes (1–600) after clicking "Start"; cancel anytime with "Stop" |

### Why this tool

- ⏰ **Opens apps on time, hands-free**: set it and walk away — the app opens exactly when you need it.
- 🖥️ **Full-screen immersive countdown**: big-font full-screen ticker, stay focused; exit anytime without breaking the timer.
- 🎚️ **Adjustable backdrop opacity**: the immersive background can be semi-transparent to show the desktop; content stays sharp.
- 🔒 **Immersive mutual-exclusion**: only one rule goes full-screen at a time, no multi-screen fights.
- 🧪 **One-click path test**: "▶" opens the target once to confirm the path is right.
- 📦 **Native single-file app, zero dependencies**: drag into Applications and it just works; auto-registers a LaunchAgent on first launch.
- 💻 **One codebase, Apple Silicon + Intel**: universal binary for macOS 12+.

### Known limitations

- Scheduling runs in the **app's own timer**: the app must stay open (or silent-launch-at-login on) to fire on time; closing it won't trigger rules in the background.
- Not notarized (ad-hoc signed); right-click "Open" on first launch to bypass Gatekeeper.
- The immersive countdown is a full-screen overlay that blocks other interaction until you exit (by design, exit anytime).

* * *

## 版本历史 / Version history

- **v1.1.16**（正式版 / stable）：设置面板新增「关于」（图标+版本+版权）；菜单栏图标支持**随系统/彩色**双模式切换（安装默认随系统）；新增**「在程序坞不显示」**独立开关（不占程序坞、仅菜单栏，可与静默启动解耦）；沉浸式倒计时支持 **ESC 退出**、不透明度文字改白色、新增**「沉浸式默认不透明度」**设置（20–100%，默认 80%）；修复「修改定时时间后到点失效」「删除规则/切换模式沉浸窗口残留」等问题。/ Settings panel gained an **About** section (icon, version, license); the status-bar icon now supports **System / Colorful** modes (System by default); a new independent **Hide from Dock** toggle (menu-bar only, decoupled from silent launch); immersive countdown now supports **ESC to exit**, white opacity labels, and a configurable **default opacity** (20–100%, default 80%); fixed "no fire after editing a rule's time" and "immersive window leftovers after deleting rules / switching modes".
- **v1.1.12-beta**（预发布 / prerelease）：新增「设置」面板与**开机静默启动**（不占程序坞、仅菜单栏常驻、登录默认隐藏窗口）；菜单栏图标改为下拉菜单（显示/隐藏 · 设置 · 退出）。/ Added a Settings panel with **silent launch at login** (menu-bar only, no Dock icon, window hidden on login); the status item is now a dropdown menu (Show/Hide · Settings · Quit).
- **v1.1.11**（正式版 / stable）：沉浸式全屏倒计时、背景不透明度调节、沉浸式互斥、规则开关与一键测试。/ Immersive full-screen countdown, adjustable backdrop opacity, immersive mutual-exclusion, per-rule toggles & one-click test.

* * *

## 隐私与安全 / Privacy and security

- 纯本地运行，不上传任何数据；调度与目标 App 路径仅存于本机配置文件。
- 应用未公证（notarized），请仅从你信任的来源获取，并在首次打开时右键放行。

* * *

## 许可证 / License

**MIT License** — 版权归 **banqiu** 所有（2026）。

- 允许个人与商业免费使用、修改、再分发，须保留版权与许可声明。
- 完整条款见 [LICENSE](https://github.com/hwl513782273/AppScheduler/blob/main/LICENSE)。

* * *

## 支持 / Support

AppScheduler 是一款免费开源工具，基于 MIT 许可发布。如果你觉得好用，欢迎在 GitHub 上点个 Star，或反馈问题 / 提交 PR —— 纯自愿。
