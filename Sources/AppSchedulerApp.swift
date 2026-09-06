import SwiftUI
import AppKit

@main
struct AppSchedulerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var store = ScheduleStore.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("关于 定时启动器") { AppDelegate.showAbout() }
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // 防重复实例：已有同 bundle 实例在跑时，激活它并退出自己
        //（双实例会同时挂状态栏图标，窗口/图标状态互相错乱）。测试模式（OPEN_ABOUT=1）跳过，保证冒烟验证总能拉起新实例。
        if ProcessInfo.processInfo.environment["OPEN_ABOUT"] != "1",
           let bid = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bid)
                .filter { $0 != NSRunningApplication.current }
            if let other = others.first {
                other.activate()
                NSApp.terminate(nil)
                return
            }
        }
        // 启动应用内定时器调度器：到点自动打开目标 App
        Scheduler.shared.start()
        // 恢复静默模式（菜单栏常驻 + 登录启动默认隐藏窗口）
        MenuBarManager.shared.restoreOnLaunch()
        // 自动打开「关于」界面（WorkBuddy 安装后验证用：OPEN_ABOUT=1 时触发）
        if ProcessInfo.processInfo.environment["OPEN_ABOUT"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                AppDelegate.showAbout()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false   // 菜单栏常驻：窗口关掉也不退出，调度继续
    }

    static func showAbout() {
        // 自动化验证标记：About 已成功展示（供安装流程检测，位于 /tmp 临时文件）
        try? "opened at \(Date())\n".write(toFile: "/tmp/appscheduler_about_opened.txt", atomically: true, encoding: .utf8)
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0-beta"
        let alert = NSAlert()
        alert.messageText = "定时启动器 (AppScheduler)"
        alert.informativeText = """
        版本 \(version)
        每天固定时间自动打开你指定的 App。

        Copyright © 2026 banqiu.
        Released under the MIT License.
        """
        alert.runModal()
    }
}
