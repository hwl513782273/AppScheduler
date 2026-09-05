import AppKit
import Foundation

extension Notification.Name {
    /// 菜单栏「设置」菜单项点击后，通知 ContentView 弹出设置面板
    static let openSettingsFromMenuBar = Notification.Name("openSettingsFromMenuBar")
}

/// 菜单栏常驻 + 开机静默启动管理
/// - 运行时切换 NSApp 激活策略：.accessory = 仅菜单栏（不占程序坞），.regular = 普通 Dock 应用
/// - 状态栏图标使用下拉菜单（显示/隐藏 · 设置 · 退出），避免裸按钮点击直接隐藏窗口被误判为崩溃
/// - 关闭窗口不退出（保持定时器调度）
/// - 联动 ScheduleStore.setLoginItem 实现登录启动
final class MenuBarManager {
    static let shared = MenuBarManager()

    private var statusItem: NSStatusItem?
    private weak var mainWindow: NSWindow?

    private let defaultsKey = "silentLaunchEnabled"

    // MARK: - 状态读取
    func isSilentLaunchEnabled() -> Bool {
        UserDefaults.standard.bool(forKey: defaultsKey)
    }

    /// 应用启动时调用：若曾开启静默模式，则恢复菜单栏常驻，并默认隐藏主窗口（真·静默）。
    func restoreOnLaunch() {
        if isSilentLaunchEnabled() {
            applySilentLaunch(true, hideWindow: true)
        }
    }

    /// 设置面板开关调用：启用/停用静默模式。
    /// - hideWindow：仅登录启动时的真静默需要；手动切换保持当前窗口可见。
    func setSilentLaunch(_ enabled: Bool) {
        applySilentLaunch(enabled, hideWindow: false)
    }

    private func applySilentLaunch(_ enabled: Bool, hideWindow: Bool) {
        UserDefaults.standard.set(enabled, forKey: defaultsKey)
        if enabled {
            NSApp.setActivationPolicy(.accessory)
            installStatusItem()
            ScheduleStore.shared.setLoginItem(enabled: true)
            if hideWindow {
                // 等待主窗口创建后再隐藏，避免登录时弹窗
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.orderOutMainWindow() }
            }
        } else {
            NSApp.setActivationPolicy(.regular)
            removeStatusItem()
            ScheduleStore.shared.setLoginItem(enabled: false)
        }
    }

    // MARK: - 状态栏图标（下拉菜单，点击不再无脑隐藏窗口）
    private func installStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = item.button {
            let icon = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
            icon.size = NSSize(width: 18, height: 18)
            btn.image = icon
            btn.image?.isTemplate = false
            btn.toolTip = "定时启动器"
        }
        item.menu = buildMenu()
        statusItem = item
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

    @objc private func openSettings() {
        NotificationCenter.default.post(name: .openSettingsFromMenuBar, object: nil)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - 窗口管理
    /// 捕获主窗口引用，设置关闭时不释放（便于重新唤出）。在 ContentView.onAppear / 启动后调用。
    func attachMainWindow() {
        DispatchQueue.main.async {
            if let w = NSApp.mainWindow ?? NSApp.windows.first(where: { $0.contentView != nil }) {
                w.isReleasedWhenClosed = false
                self.mainWindow = w
            }
        }
    }

    @objc private func toggleMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        guard let w = mainWindow ?? NSApp.windows.first(where: { $0.contentView != nil }) else { return }
        if w.isVisible {
            w.orderOut(nil)
        } else {
            w.makeKeyAndOrderFront(nil)
        }
    }

    private func orderOutMainWindow() {
        guard let w = mainWindow ?? NSApp.windows.first(where: { $0.contentView != nil }) else { return }
        w.orderOut(nil)
    }
}
