# AppScheduler / 定时启动器

> 一款 macOS 菜单栏定时启动器：每天定时或倒计时自动打开你指定的 App，配全屏沉浸式倒计时，类似 iOS「快捷指令自动化」的桌面版。/ A macOS menu-bar scheduler that opens any App on a daily schedule or countdown, with a full-screen immersive countdown — like iOS Shortcuts automation for your desktop.

> **作者 Author：banqiu** **许可证 License：MIT**（详见 LICENSE）。可自由使用、修改与再分发，须保留版权与许可声明。

[下载最新版 / Download](https://github.com/hwl513782273/AppScheduler/releases/latest) · [问题反馈 / Issues](https://github.com/hwl513782273/AppScheduler/issues)

## 中文

### 主要功能

- **规则列表一目了然**：主界面展示每条规则的 App 图标与名称、触发时间、「下次运行」倒计时，支持一键「立即打开」测试与删除。
- **两种调度模式**：**每天定时**（HH:MM 循环触发）与**倒计时**（N 分钟后一次性触发），每条规则可独立启用/停用。
- **微信能上、闹钟不响的补救来了**：到点即使错过了正点也会**补触发**，修改时间后**立即生效**，跨天自动去重、首次添加当天不补弹。
- **沉浸式全屏倒计时**：超大数字 + 可调背景黑层（默认 80%，范围 20–100%），按 **ESC** 或右上角 × 退出，退出后倒计时继续、到点照常启动。
- **菜单栏常驻，怎么点都行**：单击弹菜单、双击直达主界面、右键弹菜单；图标支持**随系统**（剪影自动深浅色）与**彩色**（App 图标同款）两种模式。
- **开机静默启动 + 在程序坞不显示**：登录自动就位、默认隐藏窗口；独立开关把 Dock 图标藏起来，仅菜单栏可达。
- **纯原生零依赖**：SwiftUI 构建，应用内定时器调度，无需 launchd 后台项审批，macOS 12+ Universal 离线运行。

### 快速开始

1. 在 Releases 下载对应系统的 DMG（见下方「macOS 版本选择」）。
2. 打开 DMG，把 `AppScheduler.app` 拖入「应用程序」。
3. 首次打开：右键 → 打开（或终端执行 `xattr -dr com.apple.quarantine /Applications/AppScheduler.app`）。
4. 添加一条规则（选 App + 时间），保持应用运行（建议开启「开机静默启动」），到点自动打开。

从源码构建（需 macOS 12+ 与 Swift 工具链，图标生成需 Python3 + Pillow）：

```
git clone https://github.com/hwl513782273/AppScheduler.git
cd AppScheduler
bash build.sh
```

打包 DMG（build.sh 末步自动完成，产物在仓库根目录）：

```
# 产物名遵循命名格式，如 12-AppScheduler-1.1.16-universal.dmg
```

### macOS 版本选择

- **Apple Silicon（M1 及更新）— 推荐**：下载 `12-AppScheduler-1.1.16-universal.dmg`（同时包含 arm64 + x86_64，macOS 12.0+ 通用）。
- **仅 Apple Silicon、要最小体积**：下载 `15-AppScheduler-1.1.16-arm64.dmg`（纯 arm64，macOS 15.0+）。
- **Intel Mac**：下载 `12-AppScheduler-1.1.16-x86_64.dmg`（纯 x86_64，macOS 12.0+）。

> 各档 DMG 均为 ad-hoc 签名、**未公证（notarized）**，首次打开请右键「打开」放行 Gatekeeper。各档均由同一套源码构建，源码零改动。

> 仓库「发行版 / Releases」的命名格式为：`支持最低版本-AppScheduler-版本-架构`（如 `12-AppScheduler-1.1.16-universal.dmg`）。第一段数字为该包实际支持的最低 macOS 版本号。

### 支持的功能

| 类别 | 项目 | 说明 |
|------|------|------|
| 调度 | 每天定时 | HH:MM 循环触发，跨天去重，错过补触发 |
| 调度 | 倒计时 | N 分钟后一次性触发，到点自动启动并关闭沉浸窗口 |
| 调度 | 立即打开 | 一键测试目标 App 路径是否有效可启动 |
| 菜单栏 | 图标模式 | 随系统（剪影模板，自动深浅色） / 彩色（App 图标同款蓝钟） |
| 菜单栏 | 在程序坞不显示 | accessory 模式仅菜单栏可达，与静默启动解耦 |
| 菜单栏 | 交互 | 单击弹菜单 · 双击直达主界面 · 右键弹菜单 |
| 沉浸式 | 不透明度 | 默认 80%（20–100% 可调），仅背景黑层，内容恒定全不透明 |
| 沉浸式 | 退出 | ESC / 右上角 ×，退出不影响倒计时 |
| 设置 | 开机静默启动 | 登录自启 + 登录默认隐藏主窗口 |
| 设置 | 关于 | 图标 + 版本 + 版权信息 |

### 差异化亮点

- 🎯 **到点必开**：错过正点补触发、改时间立刻生效，不会出现「设了却永远不响」。
- 🖥️ **沉浸式倒计时**：全屏超大数字配可调透明背景，专注等待不突兀。
- 🍃 **不占程序坞**：独立开关一键隐藏 Dock 图标，菜单栏双击照样秒开主界面。
- ⌨️ **ESC 即退**：沉浸模式按一下 ESC 就退场，倒计时照跑不中断。
- 🔄 **双模式图标**：随系统深浅色自动黑白，或固定彩色 App 图标同款，一个设置切换。
- 🪶 **零依赖原生**：不用 launchd、无需后台项审批，SwiftUI 单一 Universal 二进制离线运行。
- 🔇 **开机静默**：登录自动就位且不打扰，窗口不弹、只有菜单栏一枚小钟。

### 已知限制

- **应用未公证**，首次打开被 Gatekeeper 拦截并非故障：右键 → 打开，或执行 `xattr -dr com.apple.quarantine /Applications/AppScheduler.app` 即可。
- **到点触发依赖应用处于运行状态**：完全退出 App 后定时不会执行；建议开启「开机静默启动」或「在程序坞不显示」保持常驻。
- **系统深度睡眠期间到点**，触发会顺延到唤醒后自动补执行（并非丢失），属 macOS 省电机制。

## English

### Highlights

- **Clear rule list**: the main window shows each rule's App icon & name, trigger time, a "next run" countdown, one-click **立即打开 / Open now** test, and delete.
- **Two schedule modes**: **daily at HH:MM** (repeats every day) or **countdown** (one-shot after N minutes), each rule independently enabled.
- **Never miss a fire**: missed the exact minute? It **fires on catch-up**; editing a time takes effect **immediately**; de-duplicated across days, and a freshly added rule won't pop on its first day.
- **Immersive full-screen countdown**: huge digits over an adjustable black backdrop (default 80%, range 20–100%); press **ESC** or the top-right × to leave — the countdown keeps running and still launches on time.
- **Menu-bar resident, click it your way**: single-click menu, double-click straight to the main window, right-click menu; icon supports **System** mode (auto light/dark silhouette) and **Colorful** mode (app-icon style).
- **Silent launch at login + Hide from Dock**: auto-start hidden on login; an independent toggle removes the Dock icon, reachable only from the menu bar.
- **Native & dependency-free**: SwiftUI, in-app timer scheduling (no launchd agent approval), macOS 12+ Universal, fully offline.

### Quick start

1. Download the DMG for your system from Releases (see "Choose a macOS build" below).
2. Open the DMG and drag `AppScheduler.app` into "Applications".
3. First launch: right-click → Open (or run `xattr -dr com.apple.quarantine /Applications/AppScheduler.app`).
4. Add a rule (pick an App + time), keep the app running (silent launch recommended), and it opens on time.

Build from source (requires macOS 12+ with Swift toolchain; Python3 + Pillow for icon generation):

```
git clone https://github.com/hwl513782273/AppScheduler.git
cd AppScheduler
bash build.sh
```

Package the DMG (done automatically as the last step of build.sh; artifact lands in the repo root):

```
# Artifact naming: e.g. 12-AppScheduler-1.1.16-universal.dmg
```

### Choose a macOS build

- **Apple Silicon (M1 or newer) — Recommended**: download `12-AppScheduler-1.1.16-universal.dmg` (arm64 + x86_64, macOS 12.0+ universal).
- **Apple Silicon only, smallest size**: download `15-AppScheduler-1.1.16-arm64.dmg` (arm64 only, macOS 15.0+).
- **Intel Mac**: download `12-AppScheduler-1.1.16-x86_64.dmg` (x86_64 only, macOS 12.0+).

> All DMGs are ad-hoc signed and **not notarized**. Right-click → Open on first launch to pass Gatekeeper. All variants are built from the same source with zero modification.

> Release naming format: `minimum-macOS-version-AppScheduler-version-arch` (e.g. `12-AppScheduler-1.1.16-universal.dmg`). The leading number is the minimum macOS version the build supports.

### Supported features

| Category | Item | Description |
|----------|------|-------------|
| Scheduling | Daily | Fires at HH:MM every day, de-duplicated per day, catches up if missed |
| Scheduling | Countdown | One-shot after N minutes; auto-launches and closes the immersive window on time |
| Scheduling | Open now | One-click test that the target App path is valid |
| Menu bar | Icon mode | System (silhouette template, auto light/dark) / Colorful (app-icon blue clock) |
| Menu bar | Hide from Dock | Accessory mode, menu-bar only, decoupled from silent launch |
| Menu bar | Interaction | Single-click menu · double-click main window · right-click menu |
| Immersive | Opacity | Default 80% (adjustable 20–100%), backdrop-only, content always opaque |
| Immersive | Exit | ESC / top-right ×, countdown unaffected |
| Settings | Silent launch | Login auto-start + window hidden on login |
| Settings | About | Icon + version + copyright |

### Why this tool

- 🎯 **Fires for sure**: catch-up firing and instant time edits — no more "set it and it never rings".
- 🖥️ **Immersive countdown**: full-screen huge digits over a tunable translucent backdrop.
- 🍃 **Dock-free**: one toggle hides the Dock icon while double-click on the menu bar still opens instantly.
- ⌨️ **ESC to leave**: exit immersive mode with a single keypress; the countdown never breaks.
- 🔄 **Dual icon modes**: auto black/white with the system, or a fixed colorful app-icon look — one picker to switch.
- 🪶 **Zero dependencies**: no launchd, no background-item approval, one native Universal binary, fully offline.
- 🔇 **Silent at boot**: in place after login without disturbing you — no windows, just a little clock in the menu bar.

### Known limitations

- **Not notarized**: Gatekeeper blocking on first launch is expected — right-click → Open, or run `xattr -dr com.apple.quarantine /Applications/AppScheduler.app`.
- **Firing requires the app to be running**: if you quit the app entirely, schedules won't fire; keep it resident via "Silent launch" or "Hide from Dock".
- **Deep sleep**: a fire scheduled during system sleep runs right after wake-up (never lost) — that's macOS power management.

## 版本历史 / Version history

- **v1.1.16**（正式版 / stable）：设置面板新增「关于」；菜单栏图标**随系统/彩色**双模式（默认随系统）；**「在程序坞不显示」**独立开关；沉浸式 **ESC 退出**、不透明度文字改白、**默认不透明度**可调（20–100%，默认 80%）；修复「修改定时时间后到点失效」等。/ About section in Settings; status-bar icon **System / Colorful** modes (System default); independent **Hide from Dock** toggle; immersive **ESC to exit**, white opacity labels, configurable **default opacity** (20–100%, default 80%); fixed "no fire after editing a rule's time" and more.
- **v1.1.12-beta**（预发布 / prerelease）：「设置」面板与**开机静默启动**；菜单栏图标改下拉菜单。/ Settings panel and **silent launch at login**; status item as a dropdown menu.
- **v1.1.11**（正式版 / stable）：沉浸式全屏倒计时、背景不透明度调节、沉浸式互斥、规则开关与一键测试。/ Immersive full-screen countdown, adjustable backdrop opacity, immersive mutual-exclusion, per-rule toggles & one-click test.

## 隐私与安全 / Privacy and security

- 纯本地运行，不上传任何数据：规则、目标 App 路径等配置仅存于本机用户目录。
- 不申请网络、辅助功能等敏感权限；调度与启动过程全部在本应用内完成，行为透明可查。
- 应用未公证（notarized），请仅从你信任的来源获取，并在首次打开时右键放行。

## 许可证 / License

> **MIT License** — 版权归 **banqiu** 所有（2026）。
>
> - 允许个人与商业免费使用、修改、再分发，须保留版权与许可声明。
> - 完整条款见 [LICENSE](https://github.com/hwl513782273/AppScheduler/blob/main/LICENSE)。

## 支持 / Support

定时启动器 是一款免费开源工具，基于 MIT 许可发布，离线、无广告。如果你觉得好用，欢迎在 GitHub 上点个 Star，或反馈问题 / 提交 PR 帮它变得更好 —— 纯自愿。 AppScheduler is free, open-source, and ad-free. If it helps you, a GitHub Star or an issue/PR is warmly welcome — entirely optional.

<!-- 仓库维护备注：social-preview.png（1280×640）位于仓库根目录，GitHub 网页 Settings → Public profile → Social preview 上传使用。 -->
