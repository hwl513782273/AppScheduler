# AppScheduler / 定时启动器

> 一款 macOS 原生的「每日定时打开指定 App」工具，像闹钟一样到点自动启动你设定的应用，可设多条规则、各自独立时间。/ A native macOS utility that auto-opens your chosen apps at fixed daily times — like an alarm clock for your apps, with multiple independent rules.

> **作者 Author：banqiu**
> **许可证 License：MIT**（详见 LICENSE）。可自由使用、修改与再分发，须保留版权与许可声明。

<p align="center"><img src="AppIcon.png" width="96" height="96" alt="AppScheduler"></p>

[下载最新版 / Download](https://github.com/hwl513782273/AppScheduler/releases/latest) · [问题反馈 / Issues](https://github.com/hwl513782273/AppScheduler/issues)

---

## 中文

### 主要功能
- **多条定时规则**：为不同的 App 各自设定「每天 时:分」，每条规则独立启用 / 停用，互不干扰。
- **闹钟式触发**：应用内定时器每 20 秒巡检一次，到设定时间（或当天已错过正点）即自动 `open` 目标 App；错过那一刻也会补触发，不会「今天不响就永远不响」。
- **时间列对齐**：无论 App 名字长短，规则列表里的「时间 / 开关 / 按钮」都对齐到同一列，整整齐齐。
- **首次添加不误启动**：添加一条「今天设定时间已过的」规则，当天不会立刻弹出；从下一个设定时间（或明天）起才正常触发。
- **显式删除 + 立即打开**：每条规则右侧有 🗑 删除按钮与 ▶ 立即打开测试按钮，路径对不对一键验证。
- **下次运行提示**：每条规则显示「今天 / 明天 HH:mm 自动打开」，心里有数。
- **开机自启开关**：顶部开关写入 LaunchAgent 打开自身，登录后持续运行，全天覆盖定时任务。
- **本地持久化**：规则保存在 `~/.appscheduler/config.json`，重开应用仍在。
- **原生 SwiftUI 单文件 App**，拖入「应用程序」即用，**无依赖脚本**。

### 快速开始
1. 在 Releases 下载 `12-AppScheduler-1.0-beta-universal.dmg`。
2. 打开 DMG，把 `AppScheduler.app`（显示名「定时启动器」）拖入「应用程序」。
3. 首次打开：右键 → 打开（或终端执行 `xattr -dr com.apple.quarantine /Applications/AppScheduler.app`）。
4. 点「添加 App」选目标应用 → 设每天时:分 → 开「启用」开关。
5. **保持应用运行**（或打开顶部「开机自启本程序」），到点即可自动弹出目标 App。

从源码构建（需 macOS 12+ 与 Swift 工具链）：
```bash
# 1) 生成图标
python3 make_icon.py
iconutil -c icns AppIcon.iconset

# 2) 编译 universal（arm64 + x86_64）
swiftc -O -target arm64-apple-macosx12.0 \
  Sources/ScheduleStore.swift Sources/Scheduler.swift Sources/AppSchedulerApp.swift Sources/ContentView.swift \
  -o build/as-arm64
swiftc -O -target x86_64-apple-macosx12.0 \
  Sources/ScheduleStore.swift Sources/Scheduler.swift Sources/AppSchedulerApp.swift Sources/ContentView.swift \
  -o build/as-x86_64
lipo -create -output AppScheduler.app/Contents/MacOS/AppScheduler build/as-arm64 build/as-x86_64

# 3) 组装 .app 并签名
mkdir -p AppScheduler.app/Contents/MacOS AppScheduler.app/Contents/Resources
cp AppIcon.icns AppScheduler.app/Contents/Resources/AppIcon.icns
cp Sources/open_app.sh AppScheduler.app/Contents/Resources/open_app.sh
chmod +x AppScheduler.app/Contents/Resources/open_app.sh
cp Info.plist AppScheduler.app/Contents/Info.plist
codesign --force --deep --sign - AppScheduler.app

# 4) 打 DMG
hdiutil create -volname "定时启动器" -srcfolder AppScheduler.app -ov -format UDZO 12-AppScheduler-1.0-beta-universal.dmg
```

### macOS 版本选择
- **通用推荐（Apple Silicon + Intel）**：下载 `12-AppScheduler-1.0-beta-universal.dmg`（同时包含 arm64 + x86_64，macOS 12.0+ 通用；Intel Mac 通过 Rosetta 2 运行）。

> 本发行版为 ad-hoc 签名、**未公证（notarized）**，首次打开请右键「打开」放行 Gatekeeper。源码零改动经 `-target` 注入构建。

> 仓库「发行版 / Releases」的命名格式为：`支持最低版本-AppScheduler-版本-架构`（如 `12-AppScheduler-1.0-beta-universal.dmg`）。

### 支持的调度能力

| 类别 | 能力 | 说明 |
|---|---|---|
| 规则 | 多 App 多时间 | 可同时管理若干 App，各自独立每天时:分 |
| 触发 | 到点打开 | 到设定 HH:mm 自动 `open -a` 目标 App |
| 触发 | 补触发 | 当天错过正点（如应用刚启动）也会补开，不会漏 |
| 触发 | 首次添加不误启 | 添加当天已过的规则，当天不立刻弹，下个时间/明天才生效 |
| 控制 | 独立启停 | 每条规则单独开关 |
| 控制 | 显式删除 | 列表内 🗑 按钮，鼠标用户也能直接删 |
| 控制 | 立即打开 | ▶ 按钮即时验证路径是否有效 |
| 持久化 | 本地配置 | 规则存于 `~/.appscheduler/config.json` |
| 自启 | 开机自启 | LaunchAgent 打开自身，登录后持续运行 |

### 差异化亮点
- ⏰ **闹钟式体验**：到点就开，错过也补，不依赖系统「后台项目」审批，稳定可靠。
- 📐 **时间列对齐**：名字长短不一也整齐划一，强迫症友好。
- 🧹 **增删清晰**：显式删除按钮 + 立即打开测试，所见即所得，不藏手势。
- 🪟 **透明可审计**：调度逻辑全在应用内，规则本地存储，不上传任何数据。
- 📦 **原生单文件 App，零依赖**：拖入「应用程序」即用；无 install 脚本、不污染系统。
- 💻 **一份源码，覆盖 Apple Silicon 与 Intel**：macOS 12 起通用。

### 已知限制
- **需保持应用运行**：定时由应用进程内定时器驱动，需保持 App 打开或开启「开机自启」；完全退出则定时停止。（这正是用「应用内定时器」换取「免系统审批、稳定触发」的取舍。）
- 在早期版本中曾尝试用 launchd `StartCalendarInterval` 逐条注册，但只正点触发一次、且易被系统「后台项目」审批拦截，已弃用；当前由应用内定时器负责触发，唯一的 launchd 项仅用于「开机自启本程序」自身。
- 此版本为 ad-hoc 签名、未公证，首次打开请右键「打开」放行 Gatekeeper。

---

## English

### Highlights
- **Multiple daily rules**: set a fixed `HH:MM` for each app; every rule toggles independently.
- **Alarm-clock triggering**: an in-app timer checks every 20s and auto-`open`s the target app at its time — and catches up if the exact minute was missed, so it never silently skips a day.
- **Aligned time column**: app names of any length keep the time / toggle / buttons in a tidy column.
- **No false launch on first add**: adding a rule whose time already passed today won't pop immediately; it starts firing from the next scheduled time (or tomorrow).
- **Explicit delete + open-now**: each row has a 🗑 delete button and a ▶ test button to verify the path instantly.
- **Next-run hint**: every rule shows "today / tomorrow HH:mm", so you always know when it fires.
- **Launch-at-login toggle**: a LaunchAgent opens the app itself, keeping the scheduler alive all day.
- **Local persistence**: rules live in `~/.appscheduler/config.json`.
- **Native SwiftUI single-file app** — drag into Applications and it just works; no helper scripts.

### Quick start
1. Download `12-AppScheduler-1.0-beta-universal.dmg` from Releases.
2. Open the DMG and drag `AppScheduler.app` (shown as "定时启动器") into Applications.
3. First launch: right-click → Open (or run `xattr -dr com.apple.quarantine /Applications/AppScheduler.app` in Terminal).
4. Click "添加 App / Add App", pick a target app, set the daily time, and toggle "启用 / Enable".
5. **Keep the app running** (or enable "开机自启 / Launch at login") — it will auto-open the target at the set time.

Build from source (requires macOS 12+ and the Swift toolchain):
```bash
python3 make_icon.py
iconutil -c icns AppIcon.iconset

swiftc -O -target arm64-apple-macosx12.0 \
  Sources/ScheduleStore.swift Sources/Scheduler.swift Sources/AppSchedulerApp.swift Sources/ContentView.swift \
  -o build/as-arm64
swiftc -O -target x86_64-apple-macosx12.0 \
  Sources/ScheduleStore.swift Sources/Scheduler.swift Sources/AppSchedulerApp.swift Sources/ContentView.swift \
  -o build/as-x86_64
lipo -create -output AppScheduler.app/Contents/MacOS/AppScheduler build/as-arm64 build/as-x86_64

mkdir -p AppScheduler.app/Contents/MacOS AppScheduler.app/Contents/Resources
cp AppIcon.icns AppScheduler.app/Contents/Resources/AppIcon.icns
cp Sources/open_app.sh AppScheduler.app/Contents/Resources/open_app.sh
chmod +x AppScheduler.app/Contents/Resources/open_app.sh
cp Info.plist AppScheduler.app/Contents/Info.plist
codesign --force --deep --sign - AppScheduler.app

hdiutil create -volname "定时启动器" -srcfolder AppScheduler.app -ov -format UDZO 12-AppScheduler-1.0-beta-universal.dmg
```

### Choose a macOS build
- **Universal (Apple Silicon + Intel) — recommended**: use `12-AppScheduler-1.0-beta-universal.dmg` (arm64 + x86_64, macOS 12.0+; Intel runs via Rosetta 2).

> Ad-hoc signed and **not notarized**; right-click "Open" on first launch to bypass Gatekeeper. Built from one source via `-target` injection.

> Release asset naming: `min-version-AppScheduler-version-arch` (e.g. `12-AppScheduler-1.0-beta-universal.dmg`).

### Supported scheduling

| Category | Capability | Description |
|---|---|---|
| Rules | Multiple apps & times | Manage several apps, each with its own daily HH:MM |
| Trigger | Fire at time | Auto `open -a` the target at its HH:MM |
| Trigger | Catch-up | If the exact minute was missed (e.g. app just launched), it still opens — no skips |
| Trigger | No false launch on add | Adding a rule past today's time won't pop now; fires from next time / tomorrow |
| Control | Per-rule toggle | Each rule has its own on/off switch |
| Control | Explicit delete | In-list 🗑 button, discoverable for mouse users |
| Control | Open now | ▶ button to verify the path instantly |
| Persistence | Local config | Rules stored in `~/.appscheduler/config.json` |
| Self-launch | Launch at login | LaunchAgent opens the app itself on login |

### Why this tool
- ⏰ **Alarm-clock feel**: fires on time and catches up — no system "background item" approval needed, reliably.
- 📐 **Aligned time column**: tidy regardless of app-name length.
- 🧹 **Clear add/remove**: explicit delete + open-now test, nothing hidden in gestures.
- 🪟 **Transparent**: scheduling logic stays in-app; rules are stored locally, nothing uploaded.
- 📦 **Native single-file app, zero dependencies**: drag into Applications and it just works.
- 💻 **One codebase, Apple Silicon + Intel**: universal from macOS 12.

### Known limitations
- **App must stay running**: the timer lives in the app process, so keep it open or enable "Launch at login"; quitting fully stops scheduling. (This is the trade-off for "no system approval, reliable triggering".)
- An earlier launchd `StartCalendarInterval` approach fired only on the exact minute and was easy to block via the system "background items" prompt, so it was dropped; the in-app timer now drives firing, and the only launchd item is for "launch the app at login".
- Ad-hoc signed, not notarized; right-click "Open" on first launch to bypass Gatekeeper.

---

## 隐私与安全 / Privacy and security
- 纯本地运行，不上传任何数据；所有调度与规则均在你的 Mac 上完成，规则仅存于 `~/.appscheduler/config.json`。
- 应用未公证（notarized），请仅从你信任的来源获取，并在首次打开时右键放行。

---

## 许可证 / License
**MIT License** — 版权归 **banqiu** 所有（2026）。
- 允许个人与商业免费使用、修改、再分发，须保留版权与许可声明。
- 完整条款见 [LICENSE](LICENSE)。

---

## 支持 / Support
AppScheduler 是一款免费开源工具，基于 MIT 许可发布，离线、无广告。如果你觉得好用，欢迎在 GitHub 上点个 Star，或反馈问题 / 提交 PR 帮它变得更好 —— 纯自愿。 This tool is free, open-source, and ad-free. If it helps you, a GitHub Star or an issue/PR is warmly welcome — entirely optional.
