import Foundation
import Combine

/// 应用内定时器调度器：每 5 秒检查启用规则，在本次运行会话「跨过目标时刻」时打开目标 App。
///
/// 关键修复（重开全触发 bug）：
///   - 之前用「今天时间已过就补触发」+ 内存去重，导致 App 重启后 lastFired 清空，
///     所有今天已过的规则在启动时一次性全打开。
///   - 现在记录 lastTick（上次检查时刻），启动时设为「当前时刻」，只在 prev < target <= now
///     的窗口内触发——即「本次运行期间真正跨过目标时刻」才开，重开不会补触发。
///   - 每天模式额外用持久化的 lastFiredDate 防止同一天重复触发。
final class Scheduler: ObservableObject {
    static let shared = Scheduler()

    @Published var running = false
    private var timer: Timer?
    /// 上次 tick 时刻。start() 时设为启动时刻，使「今天已过的规则」不会在重开时补触发。
    private var lastTick = Date()

    func start() {
        guard !running else { return }
        running = true
        lastTick = Date()   // 关键：重开不补触发
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        running = false
    }

    private func tick() {
        let store = ScheduleStore.shared
        let now = Date()
        let prev = lastTick
        lastTick = now
        let today = dayString(now)
        for rule in store.rules where rule.enabled {
            var fired = false
            if rule.mode == "countdown" {
                if Scheduler.countdownShouldFire(prev: prev, now: now, fireAt: rule.countdownFireAt) {
                    store.openNow(rule)
                    fired = true
                }
            } else {
                if let t = store.todayTarget(rule, now: now),
                   Scheduler.dailyShouldFire(prev: prev, now: now, target: t,
                                            lastFiredDate: rule.lastFiredDate, today: today) {
                    store.openNow(rule)
                    fired = true
                }
            }
            if fired {
                if let idx = store.rules.firstIndex(where: { $0.id == rule.id }) {
                    // 关键修复：用「重新赋值整个数组」替代原地改元素。
                    // @Published 数组原地改元素不会触发 objectWillChange，仅靠手动 send() 在
                    // App 后台/视图非活跃时偶尔不重绘，导致「开始」按钮卡在「停止」。重新赋值
                    // 走属性 setter，SwiftUI 可靠重绘列表与按钮状态（按钮读 rule.countdownFireAt）。
                    var updated = store.rules
                    if rule.mode == "countdown" {
                        updated[idx].countdownFireAt = 0
                        ImmersiveWindowManager.dismiss()   // 倒计时到点：自动关闭沉浸式全屏
                    } else {
                        updated[idx].lastFiredDate = today
                    }
                    store.rules = updated
                    store.save()
                }
            }
        }
    }

    // MARK: - 纯函数（便于单测，不依赖单例状态）
    /// 每天模式是否触发：本次运行会话跨过目标时刻(prev < target <= now) 且今天未触发过
    static func dailyShouldFire(prev: Date, now: Date, target: Date, lastFiredDate: String, today: String) -> Bool {
        return prev < target && now >= target && lastFiredDate != today
    }

    /// 倒计时是否触发：已启动(fireAt>0) 且本次会话跨过 fireAt(prev < fireAt <= now)
    static func countdownShouldFire(prev: Date, now: Date, fireAt: TimeInterval) -> Bool {
        return fireAt > 0 && prev.timeIntervalSince1970 < fireAt && now.timeIntervalSince1970 >= fireAt
    }

    private func dayString(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }
}
