import SwiftUI
import AppKit

/// 沉浸式倒计时全屏视图：顶部 App 图标+名称，正中超大倒计时（hero 字体），右上角常驻退出按钮，底部不透明度滑块。
/// 仅背景黑层受不透明度控制；App 图标/名称/倒计时保持全不透明。倒计时由 Scheduler 单例按 fireAt 触发，退出不影响。
struct ImmersiveCountdownView: View {
    let appName: String
    let appPath: String
    let fireAt: TimeInterval
    let onExit: () -> Void

    @State private var dismissing = false
    /// 初始不透明度 = 设置面板「沉浸式默认不透明度」（默认 80%）
    @State private var opacity: Double = MenuBarManager.shared.immersiveDefaultOpacity()

    private var icon: NSImage { NSWorkspace.shared.icon(forFile: appPath) }

    private func remaining(now: Date) -> Int {
        max(0, Int(fireAt - now.timeIntervalSince1970))
    }

    private func countdownText(_ rem: Int) -> String {
        let h = rem / 3600
        let m = (rem % 3600) / 60
        let s = rem % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s)
                     : String(format: "%02d:%02d", m, s)
    }

    var body: some View {
        // TimelineView 由 SwiftUI 自身调度每秒刷新，不依赖 runloop 模式（修复 borderless 窗口数字冻结）
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let rem = remaining(now: ctx.date)
            ZStack {
                // 仅背景黑层受不透明度控制；透明度 < 1 时透出桌面（内容层仍全不透明）
                Color.black.opacity(opacity).ignoresSafeArea()

                // 内容层：图标+名称+倒计时+滑块，始终保持全不透明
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

                    // 正中：超大倒计时（hero 级，全屏最大元素）
                    Text(countdownText(rem))
                        .font(.system(size: 130, weight: .thin, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .padding(.horizontal, 48)

                    Spacer()

                    // 白色提示（滑块上方，始终全不透明白色）
                    Text("按 ESC 或点右上角 × 退出 · 倒计时继续")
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
                        .help("退出沉浸式视图，倒计时继续运行")
                    }
                    Spacer()
                }
            }
            .ignoresSafeArea()
            .onChange(of: rem) { newRem in
                // 到点（fireAt 已过）自动关闭窗口，调度器此时会启动目标 App
                if newRem <= 0 && !dismissing {
                    dismissing = true
                    onExit()
                }
            }
        }
    }
}

/// 沉浸式专用窗口：NSWindow 默认拒绝 borderless 成为 key 窗口，不重写则收不到键盘事件（ESC 失效）
final class ImmersiveWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

/// 沉浸式窗口关闭代理：关窗时把 current 置 nil，避免悬空引用
final class ImmersiveWindowDelegate: NSObject, NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        ImmersiveWindowManager.current = nil
    }
}

/// 管理沉浸式全屏窗口（无边框、覆盖全屏、不可缩放）。只读规则数据，关闭不影响倒计时。
final class ImmersiveWindowManager {
    static var current: NSWindow?
    private static let delegate = ImmersiveWindowDelegate()
    /// ESC 键监听（仅沉浸窗口存续期间挂载）
    private static var keyMonitor: Any?

    static func show(appName: String, appPath: String, fireAt: TimeInterval) {
        dismiss()   // 先关旧窗口，避免重复
        let view = ImmersiveCountdownView(
            appName: appName,
            appPath: appPath,
            fireAt: fireAt
        ) {
            ImmersiveWindowManager.dismiss()
        }
        let hosting = NSHostingController(rootView: view)
        let win = ImmersiveWindow(contentViewController: hosting)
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

    /// 安全关闭：先置 nil 防重入，再延迟到下一 runloop 关窗（此时窗口仍被本次闭包强引用，不会提前释放）
    static func dismiss() {
        removeKeyMonitor()
        guard let win = current else { return }
        current = nil
        DispatchQueue.main.async {
            win.close()
        }
    }
}
