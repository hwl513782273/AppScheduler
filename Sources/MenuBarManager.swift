import AppKit
import Foundation
import SwiftUI

extension Notification.Name {
    /// 菜单栏「设置」菜单项点击后，通知 ContentView 弹出设置面板
    static let openSettingsFromMenuBar = Notification.Name("openSettingsFromMenuBar")
}

/// 主窗口代理：拦截红色关闭按钮 → 只隐藏不销毁。
/// SwiftUI WindowGroup 窗口在「关闭/隐藏」后可能被销毁，导致菜单栏再也唤不出（只能重启 app）——
/// 这是「菜单栏点设置无效 / 显示隐藏失灵」的根因，此处从源头堵死窗口销毁路径。
final class MainWindowDelegate: NSObject, NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }
}

/// 菜单栏常驻 + 开机静默启动管理
/// - 运行时切换 NSApp 激活策略：.accessory = 仅菜单栏（不占程序坞），.regular = 普通 Dock 应用
/// - 状态栏图标：单击延迟弹菜单（避开双击窗口期）· 双击直接打开主界面 · 右键立即弹菜单
/// - 图标黑白可切换（UserDefaults 持久化，设置面板即时生效）
/// - 关闭窗口不退出（保持定时器调度）
/// - 联动 ScheduleStore.setLoginItem 实现登录启动
final class MenuBarManager: NSObject, NSMenuDelegate {
    static let shared = MenuBarManager()

    private var statusItem: NSStatusItem?
    /// 强引用主窗口：防止 SwiftUI 销毁 WindowGroup 窗口后无法唤出
    private var mainWindowRef: NSWindow?
    private let mainWindowDelegate = MainWindowDelegate()

    private let defaultsKey = "silentLaunchEnabled"
    /// 在程序坞不显示（独立开关，与静默启动解耦）：true = .accessory 仅菜单栏
    private let hideDockKey = "hideFromDockEnabled"
    /// 菜单栏图标模式：system=剪影模板随系统深浅色（默认）· color=彩色手绘时钟
    private let iconModeKey = "menuBarIconMode"
    /// 沉浸式默认不透明度（Int 百分比，20–100，默认 80）
    private let immersiveOpacityKey = "immersiveDefaultOpacity"
    /// 单击后的延迟弹菜单任务（双击到来时取消，避免「双击却弹了菜单」）
    private var menuWorkItem: DispatchWorkItem?

    /// 诊断日志（/tmp/appscheduler_debug.log）：真机问题定位用，量小可常开
    static func dbg(_ msg: String) {
        let path = "/tmp/appscheduler_debug.log"
        let line = "\(Date()) | \(msg)\n"
        if let h = FileHandle(forWritingAtPath: path) {
            defer { try? h.close() }
            h.seekToEndOfFile()
            if let d = line.data(using: .utf8) { h.write(d) }
        } else {
            try? line.write(toFile: path, atomically: true, encoding: .utf8)
        }
    }

    // MARK: - 状态读取
    func isSilentLaunchEnabled() -> Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    func isHideFromDockEnabled() -> Bool {
        UserDefaults.standard.bool(forKey: hideDockKey)
    }

    /// 在程序坞不显示（独立开关）：立即切换 Dock 可见性并保证菜单栏图标可达
    func setHideFromDock(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: hideDockKey)
        applyDockVisibility()
    }

    /// 应用启动时调用：恢复程序坞可见性状态；静默模式额外默认隐藏主窗口（真·静默）。
    func restoreOnLaunch() {
        applyDockVisibility()
        if isSilentLaunchEnabled() {
            // 等待主窗口创建后再隐藏，避免登录时弹窗
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.orderOutMainWindow() }
        }
    }

    /// 设置面板开关调用：启用/停用静默模式（登录自启 + 登录时隐藏窗口）。
    /// - hideWindow：仅登录启动时的真静默需要；手动切换保持当前窗口可见。
    func setSilentLaunch(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: defaultsKey)
        ScheduleStore.shared.setLoginItem(enabled: enabled)
        applyDockVisibility()
    }

    /// 程序坞可见性统一入口：「在程序坞不显示」或「开机静默启动」任一开启
    /// → .accessory（不占程序坞）+ 挂菜单栏图标（保证应用始终可达）；
    /// 两者都关 → .regular 普通 Dock 应用、摘除状态栏图标。
    private func applyDockVisibility() {
        if isHideFromDockEnabled() || isSilentLaunchEnabled() {
            NSApp.setActivationPolicy(.accessory)
            installStatusItem()
        } else {
            NSApp.setActivationPolicy(.regular)
            removeStatusItem()
        }
    }

    // MARK: - 状态栏图标（双模式：随系统剪影 / 彩色手绘时钟，设置面板可切换）
    func menuBarIconMode() -> String {
        UserDefaults.standard.string(forKey: iconModeKey) ?? "system"
    }

    func setMenuBarIconMode(_ mode: String) {
        UserDefaults.standard.set(mode, forKey: iconModeKey)
        refreshStatusIcon()
    }

    // MARK: - 沉浸式默认不透明度
    func immersiveDefaultOpacity() -> Double {
        let v = UserDefaults.standard.object(forKey: immersiveOpacityKey) as? Int ?? 80
        return Double(min(max(v, 20), 100)) / 100.0
    }

    func setImmersiveDefaultOpacity(percent: Int) {
        UserDefaults.standard.set(min(max(percent, 20), 100), forKey: immersiveOpacityKey)
    }

    private func refreshStatusIcon() {
        guard let btn = statusItem?.button else { return }
        btn.image = statusBarIcon()
        btn.image?.isTemplate = (menuBarIconMode() == "system")
    }

    /// 两档均为 App 图标同款设计（圆角方块 + 白色表盘 + 9:00 指针）：
    /// 「彩色」= 蓝渐变圆角方块 + 白表盘 + 深蓝指针（App 图标原色，isTemplate=false）；
    /// 「随系统」= 同构模板剪影：方块与指针不透明（占位黑，系统按外观渲染黑/白），白表盘位置镂空——
    ///   浅色模式下蓝的地方呈黑色、表盘透出浅底；深色模式下反白、表盘透出深底（即「白色的位置为黑色」）。
    /// 统一 NSImage(size:flipped:) 标准画法（b24 位图缩放「显示不全」的教训）。
    private func statusBarIcon() -> NSImage {
        let side: CGFloat = 18
        let colorful = menuBarIconMode() == "color"
        let img = NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let tile = CGRect(x: 0.5, y: 0.5, width: 17, height: 17)
            let tilePath = CGPath(roundedRect: tile, cornerWidth: 4, cornerHeight: 4, transform: nil)

            if colorful {
                // 蓝色渐变圆角方块（App 图标同款配色：上亮 #2C78E6 → 下深 #1446B4）
                let colors = [NSColor(red: 44/255, green: 120/255, blue: 230/255, alpha: 1).cgColor,
                              NSColor(red: 20/255, green: 70/255, blue: 180/255, alpha: 1).cgColor] as CFArray
                let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: colors, locations: [0, 1])!
                ctx.saveGState()
                ctx.addPath(tilePath)
                ctx.clip()
                ctx.drawLinearGradient(grad, start: CGPoint(x: 9, y: 17), end: CGPoint(x: 9, y: 1), options: [])
                ctx.restoreGState()
                // 白色表盘（随系统浅色下镂空透浅底的位置，彩色档固定为白）
                ctx.setFillColor(NSColor.white.cgColor)
                ctx.fillEllipse(in: CGRect(x: 9 - 5.4, y: 9 - 5.4, width: 10.8, height: 10.8))
            } else {
                // 模板剪影：圆角方块不透明（黑色占位，交给系统按外观渲染）
                ctx.addPath(tilePath)
                ctx.setFillColor(NSColor.black.cgColor)
                ctx.fillPath()
                // 白表盘位置镂空（clear 抠出，模板图标只认 alpha）
                ctx.setBlendMode(.clear)
                ctx.setFillColor(NSColor.black.cgColor)
                ctx.fillEllipse(in: CGRect(x: 9 - 5.4, y: 9 - 5.4, width: 10.8, height: 10.8))
                ctx.setBlendMode(.normal)
            }

            // 指针（9:00：分针朝上、时针朝左）+ 中心点
            // 彩色=深蓝 #1446B4（与 App 图标指针同色）；模板=黑色占位（系统渲染）
            let handColor = colorful
                ? NSColor(red: 20/255, green: 70/255, blue: 180/255, alpha: 1)
                : NSColor.black
            ctx.setStrokeColor(handColor.cgColor)
            ctx.setLineWidth(1.4)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: 9, y: 9))      // 分针朝上
            ctx.addLine(to: CGPoint(x: 9, y: 12.6))
            ctx.strokePath()
            ctx.move(to: CGPoint(x: 9, y: 9))      // 时针朝左
            ctx.addLine(to: CGPoint(x: 6.2, y: 9))
            ctx.strokePath()
            ctx.setFillColor(handColor.cgColor)
            ctx.fillEllipse(in: CGRect(x: 9 - 0.9, y: 9 - 0.9, width: 1.8, height: 1.8))
            return true
        }
        img.isTemplate = !colorful
        return img
    }

    private func installStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = item.button {
            btn.image = statusBarIcon() // isTemplate 已按模式在 statusBarIcon() 内设定
            btn.toolTip = "定时启动器（单击菜单 · 双击打开主界面）"
            btn.target = self
            btn.action = #selector(statusIconClicked)
            btn.sendAction(on: [.leftMouseDown, .rightMouseDown])
        }
        statusItem = item
        Self.dbg("installStatusItem: 已安装（模式=\(menuBarIconMode())，单击弹菜单/双击开主界面/右键弹菜单）")
    }

    /// 图标自愈：菜单操作时校验状态栏按钮图像与点击接线，丢失即重设（修复「占位存在但空白/失灵」）
    private func ensureStatusIcon() {
        guard let btn = statusItem?.button else { return }
        if btn.image == nil || btn.action == nil {
            btn.image = statusBarIcon()
            btn.toolTip = "定时启动器（单击菜单 · 双击打开主界面）"
            btn.target = self
            btn.action = #selector(statusIconClicked)
            btn.sendAction(on: [.leftMouseDown, .rightMouseDown])
        }
    }

    private func removeStatusItem() {
        if let item = statusItem { NSStatusBar.system.removeStatusItem(item) }
        statusItem = nil
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        let showHide = NSMenuItem(title: "显示/隐藏 定时启动器", action: #selector(toggleMainWindow), keyEquivalent: "")
        showHide.target = self
        let settings = NSMenuItem(title: "设置", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        let quit = NSMenuItem(title: "退出", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(showHide)
        menu.addItem(settings)
        menu.addItem(.separator())
        menu.addItem(quit)
        return menu
    }

    // MARK: - 状态栏点击（单击弹菜单 · 双击开主界面 · 右键弹菜单）
    /// 关键：菜单弹出期间 item.menu != nil，performClick 走菜单路径，此处防重入直接返回。
    /// 单击不能立刻弹菜单——双击的第二下会被菜单吞掉；故延迟一个系统双击间隔再弹，
    /// 双击先到则取消该任务直接开主界面。
    @objc private func statusIconClicked() {
        guard let item = statusItem, item.button != nil else { return }
        if item.menu != nil { return }
        let ev = NSApp.currentEvent
        if ev?.type == .rightMouseDown || ev?.type == .rightMouseUp {
            popMenu()
            return
        }
        if (ev?.clickCount ?? 1) >= 2 {
            menuWorkItem?.cancel()
            menuWorkItem = nil
            Self.dbg("statusIconClicked: 双击 → 打开主界面")
            showMainWindow()
            return
        }
        menuWorkItem?.cancel()
        let wi = DispatchWorkItem { [weak self] in self?.popMenu() }
        menuWorkItem = wi
        DispatchQueue.main.asyncAfter(deadline: .now() + NSEvent.doubleClickInterval, execute: wi)
    }

    private func popMenu() {
        guard let item = statusItem, let btn = item.button else { return }
        ensureStatusIcon()
        let menu = buildMenu()
        menu.delegate = self
        item.menu = menu
        btn.performClick(nil)
    }

    /// 菜单关闭后摘掉 item.menu，恢复「点击走 action」通路（否则后续单击永远只弹菜单）
    func menuDidClose(_ menu: NSMenu) {
        statusItem?.menu = nil
    }

    @objc private func openSettings() {
        ensureStatusIcon()
        Self.dbg("openSettings: 点击")
        // 修复「菜单栏点设置无效」：静默模式下主窗口是隐藏的（accessory），
        // sheet 挂在不可见窗口上永远不呈现。必须先激活 app + 唤出主窗口，再弹设置面板。
        showMainWindow()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            Self.dbg("openSettings: post 通知（主窗口可见=\(String(describing: self.mainWindowRef?.isVisible))）")
            NotificationCenter.default.post(name: .openSettingsFromMenuBar, object: nil)
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - 窗口管理
    /// 捕获主窗口引用。在 ContentView.onAppear / 启动后调用。
    func attachMainWindow() {
        DispatchQueue.main.async {
            if let w = Self.findMainWindow() {
                w.isReleasedWhenClosed = false
                w.delegate = self.mainWindowDelegate
                self.mainWindowRef = w
                Self.dbg("attachMainWindow: 已捕获 \(w)")
            }
        }
    }

    /// 解析真实主窗口：SwiftUI WindowGroup 窗口带 .titled；
    /// 排除 NSPanel（sheet/对话框）与 .borderless（沉浸式全屏窗口），避免抓错窗口。
    private static func findMainWindow() -> NSWindow? {
        NSApp.windows.first { w in
            w.contentView != nil
                && !(w is NSPanel)
                && w.styleMask.contains(.titled)
        }
    }

    /// 解析主窗口；强引用失效且找不到时**程序化重建**（SwiftUI 窗口被销毁的兜底，保证菜单栏永远能唤出）
    private func resolveOrCreateMainWindow() -> NSWindow? {
        if let w = mainWindowRef, w.contentView != nil { return w }
        if let w = Self.findMainWindow() {
            w.isReleasedWhenClosed = false
            w.delegate = mainWindowDelegate
            mainWindowRef = w
            return w
        }
        Self.dbg("resolveOrCreate: SwiftUI 窗口已销毁，程序化重建主窗口")
        let hosting = NSHostingController(rootView: ContentView().environmentObject(ScheduleStore.shared))
        let w = NSWindow(contentViewController: hosting)
        w.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        w.title = "定时启动器"
        w.setContentSize(NSSize(width: 880, height: 568))
        w.isReleasedWhenClosed = false
        w.delegate = mainWindowDelegate
        w.center()
        mainWindowRef = w
        return w
    }

    private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        guard let w = resolveOrCreateMainWindow() else {
            Self.dbg("showMainWindow: 无窗口可用")
            return
        }
        w.makeKeyAndOrderFront(nil)
        Self.dbg("showMainWindow: done（可见=\(w.isVisible)）")
    }

    @objc private func toggleMainWindow() {
        ensureStatusIcon()
        Self.dbg("toggleMainWindow: 点击（现窗口数=\(NSApp.windows.count)）")
        NSApp.activate(ignoringOtherApps: true)
        guard let w = resolveOrCreateMainWindow() else { return }
        if w.isVisible {
            w.orderOut(nil)
        } else {
            w.makeKeyAndOrderFront(nil)
        }
    }

    private func orderOutMainWindow() {
        guard let w = resolveOrCreateMainWindow() else { return }
        w.orderOut(nil)
    }
}
