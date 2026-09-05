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
        // 启动应用内定时器调度器：到点自动打开目标 App
        Scheduler.shared.start()
        // 恢复静默模式（菜单栏常驻 + 登录启动默认隐藏窗口）
        MenuBarManager.shared.restoreOnLaunch()
    }

    static func showAbout() {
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
