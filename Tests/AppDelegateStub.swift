import Foundation
import AppKit

/// 测试桩：替代 AppSchedulerApp.swift 里的 AppDelegate（@main 与 Tests/main.swift 顶层语句冲突，故测试编译时排除）
final class AppDelegate {
    static func showAbout() {}
}
