import SwiftUI
import AppKit

/// 沉浸式番茄钟附加信息（倒计时模式传 nil）
struct PomodoroImmersion {
    var phase: String      // "focus" 专注 / "break" 休息
    var round: Int         // 当前轮（1 起）
    var rounds: Int        // 总轮数
    var focusSec: Int      // 专注时长
    var breakSec: Int      // 休息时长
    var paused: Bool       // 是否暂停中
    var remaining: Int     // 暂停时冻结的剩余秒数
}

/// 沉浸式全屏视图：倒计时=超大正计时到点；番茄钟=当前阶段剩余 + 专注/休息/轮数信息 + 暂停·停止按钮。
/// 仅背景黑层受不透明度控制；内容层全不透明。计时由 Scheduler 单例按 fireAt 触发，退出沉浸式不影响。
struct ImmersiveCountdownView: View {
    let appName: String
    let appPath: String
    let fireAt: TimeInterval
    var pomodoro: PomodoroImmersion? = nil
    var onPauseToggle: (() -> Void)? = nil
    var onStop: (() -> Void)? = nil
    let onExit: () -> Void

    @State private var dismissing = false
    /// 不透明度存在 Manager 静态变量：阶段切换原地刷新视图时保留用户调过的明暗
    @State private var opacity: Double = ImmersiveWindowManager.currentOpacity

    private var icon: NSImage { NSWorkspace.shared.icon(forFile: appPath) }

    private func remaining(now: Date) -> Int {
        if let p = pomodoro, p.paused { return max(0, p.remaining) }
        return max(0, Int(fireAt - now.timeIntervalSince1970))
    }

    private func countdownText(_ rem: Int) -> String {
        let h = rem / 3600
        let m = (rem % 3600) / 60
        let s = rem % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s)
                     : String(format: "%02d:%02d", m, s)
    }

    /// 分钟数简洁显示（25 分钟 → "25分"）
    private func mins(_ sec: Int) -> String { "\(max(1, sec / 60))分" }

    var body: some View {
        // TimelineView 由 SwiftUI 自身调度每秒刷新，不依赖 runloop 模式（修复 borderless 窗口数字冻结）
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let rem = remaining(now: ctx.date)
            ZStack {
                // 仅背景黑层受不透明度控制；透明度 < 1 时透出桌面（内容层仍全不透明）
                Color.black.opacity(opacity).ignoresSafeArea()

                // 内容层：图标+名称+信息+倒计时+按钮，始终保持全不透明
                VStack(spacing: 0) {
                    // 顶部：App 图标 + 名称
                    HStack(spacing: 14) {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 60, height: 60)
                            .cornerRadius(14)
                        Text(appName)
                            .font(.system(size: 24, weight: .medium))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    .padding(.top, 56)

                    Spacer()

                    // 番茄钟：阶段徽章 + 专注/休息/轮数信息行
                    if let p = pomodoro {
                        HStack(spacing: 14) {
                            // 阶段徽章（专注=橙 / 休息=绿 / 暂停=灰）
                            Text(p.paused ? "已暂停" : (p.phase == "break" ? "休息中" : "专注中"))
                                .font(.system(size: 15, weight: .medium))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(badgeColor(p).opacity(0.28)))
                                .foregroundStyle(badgeColor(p))
                            // 轮数
                            Text("第 \(p.round)/\(p.rounds) 轮")
                                .font(.system(size: 15))
                                .foregroundStyle(.white.opacity(0.9))
                        }

                        // 专注时间 · 休息时间 · 轮数 三段信息
                        HStack(spacing: 0) {
                            infoCell(title: "专注时间", value: mins(p.focusSec))
                            divider
                            infoCell(title: "休息时间", value: mins(p.breakSec))
                            divider
                            infoCell(title: "轮数", value: "\(p.rounds) 轮")
                        }
                        .padding(.top, 18)
                    }

                    // 正中：超大倒计时（hero 级，全屏最大元素）
                    Text(countdownText(rem))
                        .font(.system(size: 130, weight: .thin, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .padding(.horizontal, 48)
                        .padding(.top, pomodoro != nil ? 26 : 0)

                    Spacer()

                    // 番茄钟：暂停/继续 + 停止 按钮（沉浸模式）
                    if let p = pomodoro {
                        HStack(spacing: 16) {
                            Button {
                                onPauseToggle?()
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: p.paused ? "play.fill" : "pause.fill")
                                        .font(.system(size: 14))
                                    Text(p.paused ? "继续" : "暂停")
                                        .font(.system(size: 16, weight: .medium))
                                }
                                .frame(width: 150, height: 44)
                            }
                            .buttonStyle(ImmersiveCapsuleStyle())

                            Button {
                                onStop?()
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "stop.fill")
                                        .font(.system(size: 14))
                                    Text("停止")
                                        .font(.system(size: 16, weight: .medium))
                                }
                                .frame(width: 150, height: 44)
                            }
                            .buttonStyle(ImmersiveCapsuleStyle(danger: true))
                        }
                        .padding(.bottom, 18)
                    }

                    // 白色提示（滑块上方，始终全不透明白色）
                    Text(pomodoro != nil ? "按 ESC 或点右上角 × 退出 · 计时不中断"
                                         : "按 ESC 或点右上角 × 退出 · 倒计时继续")
                        .font(.system(size: 13))
                        .foregroundStyle(.white)
                        .padding(.bottom, 14)

                    // 不透明度滑块（仅调节背景黑层明暗，文字白色）
                    HStack(spacing: 10) {
                        Text("不透明度").font(.system(size: 12)).foregroundStyle(.white)
                        Slider(value: $opacity, in: 0.2...1.0)
                            .frame(width: 180)
                        Text(String(format: "%d%%", Int(opacity * 100)))
                            .font(.system(size: 12)).foregroundStyle(.white)
                            .frame(width: 38, alignment: .leading)
                    }
                    .padding(.bottom, 44)
                }

                // 右上角常驻退出按钮（始终全透明、可点，不受不透明度影响）
                VStack {
                    HStack {
                        Spacer()
                        Button(action: { onExit() }) {
                            Label("退出沉浸式", systemImage: "xmark.circle.fill")
                                .font(.system(size: 15))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(22)
                        .help("退出沉浸式视图，计时不中断")
                    }
                    Spacer()
                }
            }
            .ignoresSafeArea()
            .onChange(of: opacity) { ImmersiveWindowManager.currentOpacity = $0 }
            .onChange(of: rem) { newRem in
                // 倒计时模式：到点自动关窗（调度器此时启动目标 App）。
                // 番茄钟不自动关：阶段切换由调度器原地刷新本窗口（rem 在 0 处短暂停留，下一阶段接上）。
                if pomodoro == nil && newRem <= 0 && !dismissing {
                    dismissing = true
                    onExit()
                }
            }
        }
    }

    private func badgeColor(_ p: PomodoroImmersion) -> Color {
        if p.paused { return .gray }
        return p.phase == "break" ? .green : .orange
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.18)).frame(width: 1, height: 34)
    }

    private func infoCell(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 18, weight: .medium)).foregroundStyle(.white)
            Text(title).font(.system(size: 12)).foregroundStyle(.white.opacity(0.55))
        }
        .frame(width: 150)
    }
}

/// 沉浸模式胶囊按钮样式：白色描边 + 半透明填充，悬停提亮
struct ImmersiveCapsuleStyle: ButtonStyle {
    var danger = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(danger ? Color(red: 1.0, green: 0.45, blue: 0.42) : .white)
            .background(
                Capsule()
                    .fill(Color.white.opacity(configuration.isPressed ? 0.24 : 0.12))
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
            )
            .opacity(configuration.isPressed ? 0.85 : 1.0)
    }
}

/// 沉浸式专用窗口：NSWindow 默认拒绝 borderless 成为 key 窗口，不重写则收不到键盘事件（ESC 失效）
final class ImmersiveWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

/// 沉浸式窗口关闭代理：关窗时把 current 置 nil，避免悬空引用。
/// 加 owner 检查：旧窗口异步 close 触发本回调时，不得误清新窗口的引用
/// （dismiss 后极快重开沉浸式的竞态场景）。
final class ImmersiveWindowDelegate: NSObject, NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        if let w = notification.object as? NSWindow, ImmersiveWindowManager.current === w {
            ImmersiveWindowManager.current = nil
            ImmersiveWindowManager.hosting = nil
        }
        ScheduleStore.shared.clearImmersiveFlags()   // 关窗即同步主界面开关状态
    }
}

/// 管理沉浸式全屏窗口（无边框、覆盖全屏、不可缩放）。
/// 番茄钟阶段切换走「原地刷新 rootView」，不重建窗口（避免每轮闪黑）。
final class ImmersiveWindowManager {
    static var current: NSWindow?
    static var hosting: NSHostingController<ImmersiveCountdownView>?
    /// 不透明度跨阶段保留（首建窗口时从设置默认值初始化）
    static var currentOpacity: Double = MenuBarManager.shared.immersiveDefaultOpacity()
    private static let delegate = ImmersiveWindowDelegate()
    /// ESC 键监听（仅沉浸窗口存续期间挂载）
    private static var keyMonitor: Any?

    /// 统一入口：按规则当前状态拉起/刷新沉浸式（倒计时与番茄钟共用）
    static func show(for rule: Rule) {
        if rule.mode == "countdown" {
            show(appName: rule.appName, appPath: rule.appPath, fireAt: rule.countdownFireAt,
                 pomodoro: nil, onPauseToggle: nil, onStop: nil)
        } else {
            let p = PomodoroImmersion(phase: rule.pomodoroPhase,
                                      round: rule.pomodoroRound,
                                      rounds: rule.pomodoroRounds,
                                      focusSec: rule.pomodoroFocusSeconds,
                                      breakSec: rule.pomodoroBreakSeconds,
                                      paused: rule.pomodoroPaused,
                                      remaining: rule.pomodoroRemaining)
            show(appName: rule.appName, appPath: rule.appPath, fireAt: rule.pomodoroFireAt,
                 pomodoro: p,
                 onPauseToggle: { ScheduleStore.shared.togglePomodoroPause(rule) },
                 onStop: { ScheduleStore.shared.stopPomodoro(rule) })
        }
    }

    static func show(appName: String, appPath: String, fireAt: TimeInterval,
                     pomodoro: PomodoroImmersion?, onPauseToggle: (() -> Void)?, onStop: (() -> Void)?) {
        let view = ImmersiveCountdownView(
            appName: appName,
            appPath: appPath,
            fireAt: fireAt,
            pomodoro: pomodoro,
            onPauseToggle: onPauseToggle,
            onStop: onStop
        ) {
            ImmersiveWindowManager.dismiss()
        }
        // 原地刷新：窗口已存在（番茄钟阶段切换/暂停切换）只换 rootView，避免关窗重建闪黑
        if let win = current, let h = hosting, win.isVisible {
            h.rootView = view
            return
        }
        let hostingCtrl = NSHostingController(rootView: view)
        let win = ImmersiveWindow(contentViewController: hostingCtrl)
        win.styleMask = [.borderless]
        win.backingType = .buffered
        win.level = .floating
        win.isOpaque = false            // 透明窗口：背景不透明度 < 1 时透出桌面
        win.backgroundColor = .clear
        win.hasShadow = false
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        win.isMovableByWindowBackground = false
        // 关键：关闭时 NOT 由 AppKit 即时释放，改由 ARC 在下一 runloop 安全释放，
        // 彻底避免「关闭窗口 → runloop 池内 objc_release over-release」导致的闪退
        win.isReleasedWhenClosed = false
        win.delegate = delegate
        if let screen = NSScreen.main {
            win.setFrame(screen.frame, display: true)
        }
        current = win
        hosting = hostingCtrl
        currentOpacity = MenuBarManager.shared.immersiveDefaultOpacity()
        win.alphaValue = 0
        win.makeKeyAndOrderFront(nil)   // ImmersiveWindow 可成为 key，键盘事件（ESC）才能送达
        installKeyMonitor()
        // 淡入（fadeUp 风格）
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.35
            win.animator().alphaValue = 1
        }
    }

    /// ESC（keyCode 53）退出沉浸式：仅本应用窗口的 keyDown 监听，窗口关闭即卸载
    private static func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                dismiss()
                return nil  // 吞掉事件，避免继续向下传递
            }
            return event
        }
    }

    private static func removeKeyMonitor() {
        if let m = keyMonitor { NSEvent.removeMonitor(m); keyMonitor = nil }
    }

    /// 安全关闭：先置 nil 防重入，再延迟到下一 runloop 关窗（此时窗口仍被本次闭包强引用，不会提前释放）。
    /// 同时清空规则的 immersive 标志，主界面「沉浸式」开关回到真实「关」状态。
    static func dismiss() {
        removeKeyMonitor()
        ScheduleStore.shared.clearImmersiveFlags()
        guard let win = current else { return }
        current = nil
        hosting = nil
        DispatchQueue.main.async {
            win.close()
        }
    }
}
